-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: rotation helper (bar highlight).
--
-- Two ways to play with the same rotation:
--   * One-button: press your Tactara key. The highlight shows what it's
--     about to cast.
--   * Visual helper: press your own spells. Tactara follows what you cast
--     and puts a pulsing blue border (like retail's Assisted Highlight) on
--     the next spell on your action bars.
--
-- If the rotation has a [priority] list, the helper picks the best spell: at
-- every moment it shows the highest line that's ready (off cooldown, usable,
-- live checks passed). While you're pressing the Tactara key it shows the
-- key's sequence instead, so the glow matches what the key will cast.
-- Without a [priority] list it follows the sequence, skipping fallbacks
-- that are on cooldown or unusable.
--
-- When WoW hides something from addons (rage, target health, and in
-- restricted fights cooldowns/auras), the checks that need it are skipped.
-- Purely visual: nothing here presses, casts or changes your buttons.

local ADDON, ns = ...

local H = { idx = 1, button = nil, lastPress = 0 }
ns.Helper = H

local TICK = 0.2            -- refresh rate while there's something to show
local PRESS_GRACE = 0.6     -- ignore cast events this soon after a Tactara press
local LOOKAHEAD = 3         -- manual cast may skip up to this many steps
local SEQUENCE_HOLD = 3     -- seconds after a Tactara press that the helper shows the key's sequence
local GLOW_COLORS = {
  next = ns.Style.BRAND,              -- Tactara's cyan: next spell (like retail's Assisted Highlight)
  interrupt = { 1.00, 0.20, 0.20 },   -- red: interrupt now
  defensive = { 1.00, 0.60, 0.10 },   -- orange: defensive cooldown
}
ns.GLOW_COLORS = GLOW_COLORS

---------------------------------------------------------------------------
-- Sequence position (shared with the Tactara buttons)
---------------------------------------------------------------------------

function ns.HelperComp()
  local b = H.button or ns.mainButton
  return ns.CompiledFor(b), b
end

function ns.NextStepIdx(comp, i)
  i = i + 1
  if i > #comp.steps then i = comp.loopStart or 1 end
  return i
end

local function ClampIdx(comp)
  if H.idx < 1 or H.idx > math.max(1, #comp.steps) then H.idx = 1 end
  return H.idx
end

function ns.HelperReset(idx)
  H.idx = idx or 1
end

-- A Tactara key press: jump to wherever the button is now.
function ns.HelperSync(button)
  H.button = button
  H.idx = button:GetAttribute("idx") or 1
  H.lastPress = GetTime()
end

---------------------------------------------------------------------------
-- Can this spell be cast right now? true / false. Unknown counts as yes,
-- so hidden values make the helper fall back to the rotation order.
---------------------------------------------------------------------------

local function OnCooldown(name)
  if not (C_Spell and C_Spell.GetSpellCooldown) then return false end
  local ok, result = pcall(function()
    local cd = C_Spell.GetSpellCooldown(name)
    if type(cd) ~= "table" then return false end
    if cd.isOnGCD then return false end              -- the global cooldown doesn't count
    if cd.isActive ~= nil then return cd.isActive and true or false end
    if cd.duration and cd.duration > 1.5 and cd.startTime and cd.startTime > 0 then
      return (cd.startTime + cd.duration - GetTime()) > 0.1
    end
    return false
  end)
  return ok and result == true
end

-- "yes" / "power" (only short on Rage) / "no" (no proc, wrong stance,
-- target too healthy) / "unknown" (hidden from addons)
local function UsableState(name)
  if not (C_Spell and C_Spell.IsSpellUsable) then return "unknown" end
  local ok, state = pcall(function()
    local usable, noPower = C_Spell.IsSpellUsable(name)
    if usable then return "yes" end
    if noPower then return "power" end
    return "no"
  end)
  return ok and state or "unknown"
end
ns.UsableState = UsableState
ns.OnCooldown = OnCooldown

function ns.SpellReady(name)
  return not OnCooldown(name) and UsableState(name) ~= "no"
end

-- A step for a skill to keep up, and it's still up: the press casts the
-- step's fallback, or nothing.
local STILL_UP = 3
local function UpkeepUp(step)
  local u = step.upkeep
  if not u then return false end
  local left = ns.TrackedRemaining(u.unit, u.spell)
  return left ~= nil and left > STILL_UP
end

-- What a step shows on the key bar; nil for one that has nothing to do now.
function ns.StepIcon(step)
  if UpkeepUp(step) then return step.spells[2] end
  return step.icon or (step.spells and step.spells[1])
end

-- Best spell for one step: the first of its fallbacks that's ready.
function ns.PickForStep(comp, i)
  local step = comp and comp.steps[i]
  if not step then return nil end
  local up = UpkeepUp(step)
  for n, s in ipairs(step.spells or {}) do
    if not (up and n == 1) and ns.SpellReady(s) then return s end
  end
  return step.icon
end

---------------------------------------------------------------------------
-- Live checks for [priority] lines. true / false / nil (can't tell -> skip line)
---------------------------------------------------------------------------

-- Is this buff (on you) / your debuff (on the target) missing or about to run out?
-- A spell on your stance bar (Paladin auras, stances, forms) asks the stance
-- bar. Otherwise the game's answer wins when it gives one (including "not
-- there", out of combat, when it's showing your buffs: ns.AuraReadable), and
-- Tactara's own timer from your cast decides when it doesn't. true = missing,
-- false = up, nil = can't tell.
local REFRESH = 3
local function AuraMissing(unit, name, filter)
  if unit == "player" then
    local form = ns.FormActive(name)      -- a Paladin aura or a stance: the stance bar knows
    if form ~= nil then return not form end
  end
  local mine = ns.TrackedRemaining(unit, name)
  local aura
  local okAPI = false
  if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    okAPI, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name, filter)
  end
  if okAPI and aura ~= nil then
    if unit == "player" then ns.NoteAuraSeen(aura); ns.NoteAuraUp(name, aura) end
    pcall(function() ns.LearnDuration(name, aura.duration) end)
    local okT, expiring = pcall(function()
      local exp = aura.expirationTime
      return exp ~= nil and exp > 0 and (exp - GetTime()) < REFRESH
    end)
    return okT and expiring or false
  end
  if okAPI and unit == "player" and ns.AuraGone(name) then
    ns.ForgetTracked("player", name)         -- clicked off, dispelled or died: it's gone
    return true
  end
  if mine then                               -- our timer says it's up
    return mine < REFRESH and not (unit == "player" and ns.BuffDuration(name) == math.huge)
  end
  if unit == "player" and ns.BuffUnknown(name) then return nil end      -- hidden, and it may well be up
  if okAPI then return true end              -- game says no, and we didn't cast it
  return nil                                 -- game hides it and we have no timer
end

-- How long a buff on you has left, in seconds (math.huge: until you change
-- it, 0: not there), and its full length. nil when Tactara can't tell.
-- Out of combat the game usually says; otherwise Tactara's timer from your cast.
function ns.BuffTimeLeft(name)
  local form = ns.FormActive(name)
  if form ~= nil then return form and math.huge or 0, math.huge end
  local okAPI, aura = false, nil
  if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    okAPI, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
  end
  if okAPI and aura ~= nil then
    ns.NoteAuraSeen(aura)
    ns.NoteAuraUp(name, aura)
    local ok, left, full = pcall(function()
      local exp, dur = aura.expirationTime, aura.duration
      if not exp or exp == 0 then return math.huge, math.huge end
      local d = (dur and dur > 0) and dur or nil
      return math.max(0, exp - GetTime()), d
    end)
    if ok then return left, full or ns.BuffDuration(name) end
  end
  if okAPI and ns.AuraGone(name) then
    ns.ForgetTracked("player", name)
    return 0, ns.BuffDuration(name)
  end
  local mine = ns.TrackedRemaining("player", name)
  if mine then return math.max(0, mine), ns.BuffDuration(name) end
  if ns.BuffUnknown(name) then return nil end
  if okAPI then return 0, ns.BuffDuration(name) end
  return nil
end

-- When a buff counts as running low, by its full length: an hour-long
-- Blessing under 5 minutes, a 30-minute buff under 2, a 5-10 minute one
-- under 1, a 1-2 minute one (Battle Shout) under 30 seconds. Shorter ones
-- (Seals) only when they're about to drop. Never for auras and forms.
-- The "Buffs running low" setting moves these: early = twice as long,
-- late = half, off = only when they're missing.
ns.BUFF_LOW_FACTOR = { early = 2, normal = 1, late = 0.5, off = 0 }

function ns.BuffLowAt(full)
  if not full or full == math.huge then return 0 end
  local base
  if full >= 3000 then base = 300
  elseif full >= 1200 then base = 120
  elseif full >= 300 then base = 60
  elseif full >= 60 then base = 30
  else return REFRESH end
  local factor = ns.BUFF_LOW_FACTOR[TactaraCharDB and TactaraCharDB.buffLow or "normal"] or 1
  return base * factor
end

-- "@health 35" (below 35%) or "@health above 60" / "> 60" (60% or more)
local function HealthArg(c)
  local n = tonumber(c.arg:match("%d+")) or 35
  local arg = c.arg:lower()
  return n, (arg:find("above", 1, true) or arg:find(">", 1, true)) and true or false
end

---------------------------------------------------------------------------
-- How close your target is, for a Hunter. Shots need about 8 yards; from 5
-- yards in it's melee. Auto Shot decides: the game says whether it reaches
-- (Blizzard's own bars ask the same), and when it does you aren't in melee.
-- When it doesn't, the target is too close or too far, and a melee spell
-- tells which. Those aren't all to be believed (reported: Raptor Strike
-- suggested before the shots, at range), so one only counts once it has said
-- "out of range" while Auto Shot reached. The game's own "Target too close"
-- error counts too.
---------------------------------------------------------------------------

local MELEE_SPELLS = { "Raptor Strike", "Wing Clip", "Mongoose Bite", "Strider Kick", "Counterattack" }
local AT_YOUR_FEET = { ["Immolation Trap"] = true, ["Explosive Trap"] = true }     -- no range, but only good up close
local AUTO_SHOT = 75
local tellsNear = {}        -- [melee spell] = true: it can tell near from far, false: it can't
local saidTooClose = false  -- the game said so, and nothing has changed since
ns.MELEE_SPELLS = MELEE_SPELLS

local function IsHunter()
  local ok, _, class = pcall(UnitClass, "player")
  return ok and class == "HUNTER"
end
ns.IsHunter = IsHunter

-- true / false, or nil when there's no target, the game won't say or it
-- can't be told
function ns.TargetClose()
  if not IsHunter() then return nil end
  local shoots = ns.IconInRange(AUTO_SHOT)
  if shoots == nil then return nil end
  for _, name in ipairs(MELEE_SPELLS) do
    local r = ns.IconInRange(ns.Locale and ns.Locale.Spell(name) or name)
    if shoots then
      if r == false then tellsNear[name] = tellsNear[name] == nil and true or tellsNear[name]
      elseif r == true then tellsNear[name] = false end
    elseif r ~= nil and tellsNear[name] then
      return r
    end
  end
  if shoots then saidTooClose = false return false end
  if saidTooClose then return true end
  return nil
end

-- The game's red error text, and a new target.
function ns.NoteTooClose(message)
  if message == nil then saidTooClose = false return end
  if ns.IsSecret(message) or not SPELL_FAILED_TOO_CLOSE then return end
  if message == SPELL_FAILED_TOO_CLOSE then saidTooClose = true end
end

-- For a Hunter, who has spells for both: can this one reach the target from
-- here? "ok" (or can't tell), "far" (out of range), "close" (too close for it).
local IsMeleeSpell
local function Reach(spell)
  if not IsHunter() then return "ok" end
  local english = ns.Locale and ns.Locale.English(spell) or spell
  local close = ns.TargetClose()
  if AT_YOUR_FEET[english] or IsMeleeSpell(spell) then return close == false and "far" or "ok" end
  if ns.IconInRange(spell) ~= false then return "ok" end
  return close and "close" or "far"
end

function IsMeleeSpell(spell)
  local english = ns.Locale and ns.Locale.English(spell) or spell
  for _, name in ipairs(MELEE_SPELLS) do if name == english then return true end end
  return false
end

function ns.CheckLive(c)
  if c.kind == "melee" then
    return ns.TargetClose()
  elseif c.kind == "enemies" then
    local need = tonumber(c.arg:match("%d+")) or 2
    return ns.CountEnemies() >= need
  elseif c.kind == "missing" then
    return AuraMissing("player", c.arg, "HELPFUL")
  elseif c.kind == "nodebuff" then
    local okE, exists = pcall(UnitExists, "target")
    if not (okE and exists) then return false end
    return AuraMissing("target", c.arg, "HARMFUL|PLAYER")
  elseif c.kind == "health" then
    local pct = ns.PlayerHealthPct()
    if not pct then return nil end
    local n, above = HealthArg(c)
    if above then return pct >= n end
    return pct < n
  elseif c.kind == "targethealth" then
    -- your target's health; the game hides it, so usually nil (see LiveGate)
    local okE, exists = pcall(function() return UnitExists("target") and not UnitIsDead("target") end)
    if not (okE and exists) then return false end
    local pct = ns.UnitHealthPct("target")
    if not pct then return nil end
    local n, above = HealthArg(c)
    if above then return pct >= n end
    return pct < n
  elseif c.kind == "creature" then
    local ok, kind = pcall(function()
      if not UnitExists("target") then return false end
      local t = UnitCreatureType("target")
      if ns.IsSecret(t) then return nil end
      return t and tostring(t) or false
    end)
    if not ok or kind == nil or ns.IsSecret(kind) then return nil end   -- the game hides it
    if not kind then return false end
    for want in c.arg:gmatch("[^,/]+") do
      if ns.trim(want):lower() == kind:lower() then return true end
    end
    return false
  elseif c.kind == "combo" then
    return (ns.ComboPoints() or 0) >= (tonumber(c.arg:match("%d+")) or 5)
  elseif c.kind == "nopet" then
    local ok, missing = pcall(function()
      return not UnitExists("pet") or UnitIsDead("pet") == true
    end)
    if not ok then return nil end
    return missing and true or false
  end
  return true
end

-- A unit's health in percent, or nil if the game hides it.
function ns.UnitHealthPct(unit)
  local ok, pct = pcall(function()
    local h, m = UnitHealth(unit), UnitHealthMax(unit)
    if ns.IsSecret(h) or ns.IsSecret(m) then return nil end
    if m and m > 0 then return h / m * 100 end
    return nil
  end)
  if ok and not ns.IsSecret(pct) then return pct end
  return nil
end

-- Your own health in percent, or nil if the game hides it.
function ns.PlayerHealthPct()
  return ns.UnitHealthPct("player")
end

---------------------------------------------------------------------------
-- Health the game hides. WoW Forever doesn't let addons read your current
-- health (/tac probe health, 0.19.4), but the game can show or hide an icon
-- by it: Tactara hands it a "curve" (1 below 20%, 0 from there up) and the
-- game sets the icon's alpha from your health. Tactara never sees the number.
-- A line whose health check the game hides comes back with a gate for the
-- display to hand over.
---------------------------------------------------------------------------

local curves, curvesFor, curvesWork = {}, nil, false

-- Can the game show icons by your health? (Checked again if the game's
-- curve functions change, which in practice is only in tests.)
function ns.HealthCurvesWork()
  local util = C_CurveUtil
  if curvesFor ~= util or util == nil then
    curvesFor, curves = util, {}
    curvesWork = false
    if util and util.CreateCurve and UnitHealthPercent then
      curvesWork = pcall(function() util.CreateCurve():AddPoint(0, 1) end) and true or false
    end
  end
  return curvesWork and UnitHealthPercent ~= nil
end

local function HealthCurve(pct, above)
  local key = (above and "above" or "below") .. pct
  if curves[key] then return curves[key] end
  local c = C_CurveUtil.CreateCurve()
  if c.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then c:SetType(Enum.LuaCurveType.Step) end
  local at = pct / 100                      -- the game gives health as 0-1
  if above then
    c:AddPoint(0, 0); c:AddPoint(at, 1)
  else
    c:AddPoint(0, 1); c:AddPoint(at, 0)
  end
  curves[key] = c
  return c
end

-- Let the game show `frame` only while your health (or, for a gate with
-- unit = "target", your target's) passes `gate`; no gate: fully shown. If the
-- game refuses, the frame stays hidden (no guessing).
function ns.ApplyHealthGate(frame, gate)
  if not gate then frame:SetAlpha(1) return true end
  local ok = pcall(function()
    local unit = gate.unit or "player"
    if unit ~= "player" and not UnitExists(unit) then frame:SetAlpha(0) return end
    frame:SetAlpha(UnitHealthPercent(unit, true, HealthCurve(gate.pct, gate.above)))
  end)
  if not ok then frame:SetAlpha(0) end
  return ok
end

-- Like LiveOK, but a health check the game hides doesn't fail the line if
-- the game can show it by health: true plus a gate { pct, above, unit } then
-- (unit "target" for @targethealth, tested with /tac probe target).
function ns.LiveGate(entry)
  local gate
  for _, c in ipairs(entry.live) do
    local r = ns.CheckLive(c)
    if r ~= true then
      if r == nil and (c.kind == "health" or c.kind == "targethealth") and not gate and ns.HealthCurvesWork() then
        local n, above = HealthArg(c)
        gate = { pct = n, above = above, unit = c.kind == "targethealth" and "target" or nil }
      else
        return false
      end
    end
  end
  return true, gate
end

local function LiveOK(entry)
  for _, c in ipairs(entry.live) do
    if ns.CheckLive(c) ~= true then return false end
  end
  return true
end
ns.LiveOK = LiveOK

-- Up to n spells from the [priority] list, best first: ready ones, then
-- ones only waiting on Rage, then (Hunter) ones your target is too far away
-- for. A shot it's too close for isn't listed. Second result: ready lines above the first pick
-- whose health check only the game can make (Reckless Swings above 60%),
-- for the game to show over it.
function ns.PriorityCandidates(comp, n)
  local ready, waiting, seen, gated, readyE, waitingE = {}, {}, {}, {}, {}, {}
  local far, farE = {}, {}
  for _, e in ipairs(comp.priority or {}) do
    local ok, gate = false, nil
    if not seen[e.spell] then ok, gate = ns.LiveGate(e) end
    if ok and gate then
      if #ready == 0 and #gated < 2 and not OnCooldown(e.spell) then
        local u = UsableState(e.spell)
        if u == "yes" or u == "unknown" then gated[#gated + 1] = { spell = e.spell, gate = gate } end
      end
    elseif ok and not OnCooldown(e.spell) then
      local u, reach = UsableState(e.spell), Reach(e.spell)
      if reach == "close" then
        seen[e.spell] = true
      elseif reach == "far" then
        if u ~= "no" then
          far[#far + 1], seen[e.spell] = e.spell, true
          farE[#far] = { spell = e.spell, live = e.live, far = true }
        end
      elseif u == "yes" or u == "unknown" then
        ready[#ready + 1] = e.spell
        readyE[#ready] = e
        seen[e.spell] = true
      elseif u == "power" then
        waiting[#waiting + 1] = e.spell
        waitingE[#waiting] = e
        seen[e.spell] = true
      end
    end
    if #ready >= n then break end
  end
  -- third result: the [priority] line behind each pick (for the reason line)
  local out, outE = {}, {}
  for i, s in ipairs(ready) do if #out < n then out[#out + 1] = s; outE[#out] = readyE[i] end end
  for i, s in ipairs(waiting) do if #out < n then out[#out + 1] = s; outE[#out] = waitingE[i] end end
  for i, s in ipairs(far) do if #out < n then out[#out + 1] = s; outE[#out] = farE[i] end end
  return out, gated, outE
end

function ns.HelperUsesPriority(comp)
  if not comp or not comp.priority or #comp.priority == 0 then return false end
  local mode = TactaraCharDB and TactaraCharDB.helperMode or "auto"
  if mode == "sequence" then return false end
  if mode == "priority" then return true end
  return (GetTime() - H.lastPress) > SEQUENCE_HOLD or #comp.steps == 0
end

local function HasHostileTarget()
  local ok, result = pcall(function()
    return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
  end)
  return ok and result and true or false
end

local function InCombat()
  return InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player")) or false
end

-- No checks on this line, or only how close the target is.
local function OnlyRange(e)
  for _, c in ipairs(e.live) do if c.kind ~= "melee" then return false end end
  return true
end

-- A buff or pet line (@missing, @nopet).
local function IsPrep(e)
  for _, c in ipairs(e.live) do if c.kind == "missing" or c.kind == "nopet" then return true end end
  return false
end

-- What the helper suggests next: a list of up to n spells, whether the first
-- one is the out-of-combat pull (Charge), lines for the game to show over
-- the first one by your health (see ns.PriorityCandidates), and the
-- [priority] line behind the first one, if it came from that list.
function ns.HelperQueue(n, forDisplay, forceMode, all)
  local comp = ns.HelperComp()
  local q, pull, gated = {}, false, nil
  if not comp then return q, pull end
  if #comp.steps == 0 and #(comp.priority or {}) == 0 then
    -- only a pull so far (see ns.PullOnly): show it out of combat
    if ns.PullOnly(comp) and not InCombat() and (forDisplay or ns.SpellReady(comp.pull)) then
      return { comp.pull }, true
    end
    return q, pull
  end
  if not InCombat() then
    for _, s in ipairs(ns.PullQueue(comp)) do
      if #q < n and (forDisplay or ns.SpellReady(s)) then q[#q + 1] = s end
    end
    pull = #q > 0
  end
  local opener = q[2]   -- after Stealth: Garrote or Cheap Shot, not to be listed twice
  local usePriority
  if forceMode == "priority" then
    usePriority = comp.priority and #comp.priority > 0
  else
    usePriority = ns.HelperUsesPriority(comp)
  end
  local topEntry
  if usePriority then
    local cands, candE
    cands, gated, candE = ns.PriorityCandidates(comp, n)
    if pull then gated = nil end
    for i, s in ipairs(cands) do
      if #q < n and s ~= q[1] and s ~= opener then
        q[#q + 1] = s
        if #q == 1 then topEntry = candE and candE[i] end
      end
    end
    if #q == 0 then
      -- nothing ready: show the first line that applies right now (the next
      -- one off cooldown), not a buff or pet line that isn't needed
      for _, e in ipairs(comp.priority) do
        if LiveOK(e) and OnlyRange(e) and Reach(e.spell) ~= "close" then q[1] = e.spell break end
      end
      topEntry = { spell = q[1], live = {}, notReady = true }
      if not q[1] then
        -- nothing to press at all: your buffs are up and your debuffs are on
        -- (a new character with two spells). The next attack, dimmed; never a
        -- buff you have as if you needed it (a level 4 Hunter was told to
        -- cast Aspect of the Monkey until Arcane Shot at level 6)
        local pick, melee
        for _, e in ipairs(comp.priority) do
          if not IsPrep(e) then
            if not (IsHunter() and IsMeleeSpell(e.spell)) then pick = e break end
            melee = melee or e                -- a Hunter's shots first: that's where you stand
          end
        end
        pick = pick or melee or comp.priority[1]
        q[1] = pick.spell
        topEntry = { spell = pick.spell, live = pick.live, idle = true }
      end
    end
  elseif #comp.steps > 0 then
    local i = ClampIdx(comp)
    local pick = ns.PickForStep(comp, i)
    -- a Hunter's step that can't reach (melee at range, a shot up close) is a
    -- press that does nothing: show the next one that does something
    for _ = 2, #comp.steps do
      if not pick or Reach(pick) == "ok" then break end
      local after = ns.NextStepIdx(comp, i)
      local p = ns.PickForStep(comp, after)
      if not p then break end
      i, pick = after, p
    end
    if pick and Reach(pick) ~= "ok" then i = ClampIdx(comp); pick = ns.PickForStep(comp, i) end
    q[#q + 1] = pick
    local seen = { [i] = true }
    for _ = 1, n + #comp.steps do
      if #q >= n then break end
      i = ns.NextStepIdx(comp, i)
      local step = comp.steps[i]
      if not step or (all and seen[i]) then break end
      seen[i] = true
      q[#q + 1] = step.icon or (step.spells and step.spells[1])
    end
  end
  return q, pull, gated, topEntry
end

---------------------------------------------------------------------------
-- Combo points on the helper (Rogue, Druid in Cat Form): the count on its
-- icon, and why it picked a finisher, in a line under it.
---------------------------------------------------------------------------

-- Does this rotation's [priority] list spend combo points (any @combo line)?
function ns.UsesCombo(comp)
  if not comp then return false end
  if comp.usesCombo == nil then
    comp.usesCombo = false
    for _, e in ipairs(comp.priority or {}) do
      for _, c in ipairs(e.live or {}) do
        if c.kind == "combo" then comp.usesCombo = true end
      end
    end
  end
  return comp.usesCombo
end

-- "4/5", "~4/5" when it's Tactara's own count; nil if nothing to show.
function ns.ComboText()
  local n, estimated = ns.ComboPoints()
  if type(n) ~= "number" then return nil end
  return ("%s%d/%d"):format(estimated and "~" or "", n, ns.ComboMax()), n >= ns.ComboMax()
end

-- Why the helper picked this [priority] line, for a line with @combo:
-- "Slice and Dice: it's down, 2 combo points", "Eviscerate: 5 combo points".
function ns.ComboReason(entry)
  if not entry or not entry.live then return nil end
  local need
  for _, c in ipairs(entry.live) do
    if c.kind == "combo" then need = tonumber(c.arg:match("%d+")) or 5 end
  end
  if not need then return nil end
  local parts = {}
  for _, c in ipairs(entry.live) do
    if c.kind == "missing" then
      parts[#parts + 1] = (c.arg == entry.spell) and "it's down" or (c.arg .. " is down")
    elseif c.kind == "nodebuff" then
      parts[#parts + 1] = (c.arg == entry.spell) and "not on the target" or (c.arg .. " isn't on the target")
    elseif c.kind == "targethealth" then
      local pct, above = HealthArg(c)
      parts[#parts + 1] = ("target %s %d%%"):format(above and "above" or "below", pct)
    end
  end
  local n, estimated = ns.ComboPoints()
  n = type(n) == "number" and n or need
  parts[#parts + 1] = ("%s%d combo point%s"):format(estimated and "~" or "", n, n == 1 and "" or "s")
  if not ns.IsFinisher(entry.spell) then parts[#parts + 1] = "finisher next" end
  return ("%s: %s"):format(entry.spell, table.concat(parts, ", "))
end

-- Why the helper shows any [priority] line: "Rend: missing or running out on
-- the target", "Mortal Strike: off cooldown". Only says what Tactara knows:
-- when the game hides a cooldown or whether a spell is usable, it falls back
-- to "nothing better is ready", which is how the line was picked.
local REACTIVE = {        -- spells the game only lets you use after something
  ["Overpower"] = "lit up by a dodge or a proc", ["Execute"] = "the target is low on health",
  ["Hammer of Wrath"] = "the target is low on health", ["Victory Rush"] = "you just got a kill",
  ["Revenge"] = "after a block, dodge or parry", ["Riposte"] = "after a parry", ["Counterattack"] = "after a parry",
}
local POWER_NAMES = { RAGE = "Rage", ENERGY = "Energy", MANA = "Mana", FOCUS = "Focus" }

local function PowerName()
  local ok, name = pcall(function()
    local _, token = UnitPowerType("player")
    if ns.IsSecret(token) then return nil end
    return POWER_NAMES[token]
  end)
  return ok and name or "resources"
end

-- Has a real cooldown, and the game says it isn't running.
local function OffCooldown(name)
  local ok, yes = pcall(function()
    local info = C_Spell.GetSpellInfo(name)
    local base = GetSpellBaseCooldown(info.spellID)
    if ns.IsSecret(base) or not (base and base > 1500) then return false end
    local cd = C_Spell.GetSpellCooldown(name)
    if ns.IsSecret(cd.isActive) or ns.IsSecret(cd.duration) then return false end
    if cd.isActive == nil and cd.duration == nil then return false end
    return not OnCooldown(name)
  end)
  return ok and yes or false
end

function ns.PickReason(entry)
  if not entry or not entry.live then return nil end
  if entry.idle then                       -- nothing to press: what this one is waiting for
    local why = "nothing to press yet"
    for _, c in ipairs(entry.live) do
      if c.kind == "melee" then why = "once your target is close" break
      elseif c.kind == "nodebuff" then why = "it's on the target, nothing else to press yet" break
      elseif c.kind == "missing" then why = "it's up, nothing else to press yet" break end
    end
    return entry.spell .. ": " .. why
  end
  if entry.far then return entry.spell .. (IsMeleeSpell(entry.spell) and ": once your target is close" or ": out of range") end
  if entry.notReady then return entry.spell .. ": not ready yet" end
  local combo = ns.ComboReason(entry)
  if combo then return combo end
  local parts = {}
  for _, c in ipairs(entry.live) do
    local own = c.arg == entry.spell
    if c.kind == "missing" then
      parts[#parts + 1] = own and "missing or running out" or (c.arg .. " isn't up")
    elseif c.kind == "nodebuff" then
      parts[#parts + 1] = own and "missing or running out on the target" or (c.arg .. " isn't on the target")
    elseif c.kind == "enemies" then
      local n = tonumber(c.arg:match("%d+")) or 2
      if n > 1 then parts[#parts + 1] = ("%d or more enemies"):format(n) end
    elseif c.kind == "creature" then
      parts[#parts + 1] = "for this kind of target (" .. c.arg .. ")"
    elseif c.kind == "nopet" then
      parts[#parts + 1] = "your pet isn't out"
    elseif c.kind == "melee" then
      parts[#parts + 1] = "your target is close"
    elseif c.kind == "health" or c.kind == "targethealth" then
      local pct, above = HealthArg(c)
      parts[#parts + 1] = ("%s health %s %d%%"):format(c.kind == "health" and "your" or "target", above and "above" or "below", pct)
    end
  end
  local state = UsableState(entry.spell)
  if state == "power" then
    parts[#parts + 1] = "waiting for " .. PowerName()
  elseif #parts == 0 then
    local reactive = state == "yes" and REACTIVE[ns.Locale.English(entry.spell)]
    parts[1] = reactive or (OffCooldown(entry.spell) and "off cooldown") or "nothing better is ready"
  end
  return ("%s: %s"):format(entry.spell, table.concat(parts, ", "))
end

-- Worth saying why: you're fighting or have an enemy targeted.
function ns.WantsReason()
  return InCombat() or HasHostileTarget()
end

-- What the bar highlight should point at right now (spell name or nil).
function ns.HelperPick()
  if not InCombat() and not HasHostileTarget() then return nil end
  local q, _, _, top = ns.HelperQueue(1)
  if top and top.idle then return nil end      -- nothing to press, so nothing glows
  return q[1]
end

---------------------------------------------------------------------------
-- Following manual casts
---------------------------------------------------------------------------

local function SpellName(spellID)
  local ok, name = pcall(function()
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellID) end
    if GetSpellInfo then return (GetSpellInfo(spellID)) end
  end)
  if ok then return name end
  return nil
end

local function StepHas(step, name)
  local ok, found = pcall(function()
    for _, s in ipairs(step.spells or {}) do
      if s == name then return true end
    end
    return false
  end)
  if not ok then return nil end   -- name is hidden from addons
  return found
end

function ns.OnPlayerCast(spellID)
  -- buff/debuff timers (Tracker.lua); if that ever fails, still move the helper on
  local okT, errT = pcall(ns.TrackCast, SpellName(spellID))
  if not okT then ns.Debug("timer tracking failed: " .. tostring(errT)) end
  if GetTime() - H.lastPress < PRESS_GRACE then
    ns.HelperRefresh()
    return                                                   -- the Tactara key already moved us
  end
  local comp = ns.HelperComp()
  if not comp or #comp.steps == 0 then ns.HelperRefresh() return end
  local name = SpellName(spellID)
  local i = ClampIdx(comp)
  for _ = 0, LOOKAHEAD do
    local has = StepHas(comp.steps[i], name)
    if has == nil then
      H.idx = ns.NextStepIdx(comp, ClampIdx(comp))   -- can't read the spell: assume it was the step
      ns.HelperRefresh()
      return
    end
    if has then
      H.idx = ns.NextStepIdx(comp, i)
      ns.Debug(("helper: you cast %s, next is step %d"):format(tostring(name), H.idx))
      ns.HelperRefresh()
      return
    end
    i = ns.NextStepIdx(comp, i)
  end
  ns.HelperRefresh()
end

---------------------------------------------------------------------------
-- Finding your action buttons (Blizzard bars, Bartender4, ElvUI, Dominos)
---------------------------------------------------------------------------

local BLIZZARD_BARS = {
  "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
  "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button", "BonusActionButton",
}

local buttonList = {}
local spellButtons = {}     -- [spell name] = { button, ... }
local mapDirty = true

local function CollectButtons()
  local list = {}
  local function add(name)
    local b = _G[name]
    if type(b) == "table" and b.GetObjectType then list[#list + 1] = b end
  end
  for _, prefix in ipairs(BLIZZARD_BARS) do
    for i = 1, 12 do add(prefix .. i) end
  end
  for i = 1, 180 do add("BT4Button" .. i) end
  for i = 1, 180 do add("DominosActionButton" .. i) end
  for bar = 1, 15 do
    for i = 1, 12 do add("ElvUI_Bar" .. bar .. "Button" .. i) end
  end
  buttonList = list
end

local function ButtonSlot(btn)
  if btn._state_type == "action" and type(btn._state_action) == "number" then
    return btn._state_action                       -- LibActionButton (Bartender4, ElvUI)
  end
  if type(btn.action) == "number" then return btn.action end
  local ok, a = pcall(btn.GetAttribute, btn, "action")
  if ok and type(a) == "number" then return a end
  return nil
end

local function SlotSpellName(slot)
  local ok, name = pcall(function()
    local kind, id = GetActionInfo(slot)
    if kind == "macro" and GetMacroSpell then
      id = GetMacroSpell(id)
      kind = id and "spell" or nil
    end
    if kind == "spell" and id then return SpellName(id) end
    return nil
  end)
  if ok and type(name) == "string" then return name end
  return nil
end

local function RebuildMap()
  CollectButtons()
  for k in pairs(spellButtons) do spellButtons[k] = nil end
  for _, btn in ipairs(buttonList) do
    local slot = ButtonSlot(btn)
    local name = slot and SlotSpellName(slot)
    if name then
      spellButtons[name] = spellButtons[name] or {}
      table.insert(spellButtons[name], btn)
    end
  end
  mapDirty = false
end

function ns.ButtonsForSpell(name)
  if mapDirty then RebuildMap() end
  return spellButtons[name] or {}, #buttonList
end

---------------------------------------------------------------------------
-- The glow (our own frames on top of your buttons; never edits the buttons)
---------------------------------------------------------------------------

local glows = {}
local lit = {}
H.lit, H.glows = lit, glows   -- for /tac test and the test suite

-- Glow strength (/tac glow strong | normal | subtle). Strong is the default.
--   edge  = solid border just outside the button
--   halo  = soft glow ring around that border
--   inner = tint over the icon itself
--   low   = how far the pulse fades (1 = never fades)
local GLOW_STYLES = {
  subtle = { edge = 3, halo = 0,  haloAlpha = 0,    inner = 0.15, low = 0.35, speed = 0.6 },
  normal = { edge = 4, halo = 5,  haloAlpha = 0.40, inner = 0.22, low = 0.50, speed = 0.5 },
  strong = { edge = 5, halo = 9,  haloAlpha = 0.55, inner = 0.30, low = 0.65, speed = 0.4 },
}
ns.GLOW_STYLES = GLOW_STYLES

local function GlowStyle()
  local name = TactaraDB and TactaraDB.glowStyle
  return GLOW_STYLES[name] or GLOW_STYLES.strong, GLOW_STYLES[name] and name or "strong"
end

-- A rectangular ring `thickness` wide, `inset` in from the frame's edges.
local function Ring(g, inset, thickness, alpha)
  if thickness <= 0 or alpha <= 0 then return end
  local function rect(a1, x1, y1, a2, x2, y2, w, h)
    local t = g:CreateTexture(nil, "OVERLAY")
    t:SetBlendMode("ADD")
    t:SetPoint(a1, g, a1, x1, y1)
    t:SetPoint(a2, g, a2, x2, y2)
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
    g.parts[#g.parts + 1] = { tex = t, alpha = alpha }
  end
  rect("TOPLEFT", inset, -inset, "TOPRIGHT", -inset, -inset, nil, thickness)
  rect("BOTTOMLEFT", inset, inset, "BOTTOMRIGHT", -inset, inset, nil, thickness)
  rect("TOPLEFT", inset, -(inset + thickness), "BOTTOMLEFT", inset, inset + thickness, thickness, nil)
  rect("TOPRIGHT", -inset, -(inset + thickness), "BOTTOMRIGHT", -inset, inset + thickness, thickness, nil)
end

local function MakeGlow(btn)
  local st, styleName = GlowStyle()
  local out = st.edge + st.halo
  local g = CreateFrame("Frame", nil, btn)
  g:SetPoint("TOPLEFT", btn, "TOPLEFT", -out, out)
  g:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", out, -out)
  g:SetFrameLevel((btn:GetFrameLevel() or 1) + 10)
  g.parts = {}
  g.style = styleName
  -- soft halo: two rings fading outwards
  local half = math.floor(st.halo / 2)
  Ring(g, 0, half, st.haloAlpha * 0.45)
  Ring(g, half, st.halo - half, st.haloAlpha)
  -- solid border hugging the button
  Ring(g, st.halo, st.edge, 1)
  -- tint over the icon
  local inner = g:CreateTexture(nil, "OVERLAY")
  inner:SetPoint("TOPLEFT", g, "TOPLEFT", out, -out)
  inner:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", -out, out)
  inner:SetBlendMode("ADD")
  g.parts[#g.parts + 1] = { tex = inner, alpha = st.inner }
  -- pulse
  local ag = g:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(1)
  a:SetToAlpha(st.low)
  a:SetDuration(st.speed)
  g.anim = ag
  g:Hide()
  return g
end

local function ColorGlow(g, kind)
  local c = GLOW_COLORS[kind] or GLOW_COLORS.next
  for _, p in ipairs(g.parts) do p.tex:SetColorTexture(c[1], c[2], c[3], p.alpha) end
  g.kind = kind
end

local function ShowGlow(btn, kind)
  local g = glows[btn]
  if g and g.style ~= select(2, GlowStyle()) then    -- style changed: rebuild this glow
    if g.anim then g.anim:Stop() end
    g:Hide()
    g = nil
  end
  if not g then
    g = MakeGlow(btn)
    glows[btn] = g
  end
  if g.kind ~= kind then ColorGlow(g, kind) end
  g:Show()
  if g.anim then g.anim:Play() end
end

local function HideGlow(btn)
  local g = glows[btn]
  if not g then return end
  if g.anim then g.anim:Stop() end
  g:Hide()
end

-- The same glow on other buttons (the talent planner uses it in the talent window).
ns.ShowButtonGlow = ShowGlow
ns.HideButtonGlow = HideGlow

ns.lastHighlight = nil

function ns.UpdateHighlight()
  if ns.previewing then return end
  local want = {}
  local spell
  local util = ns.UtilityPicks()          -- also feeds the helper popup's red/orange slots
  if TactaraCharDB and TactaraCharDB.highlight then
    spell = ns.HelperPick()
    local function mark(name, kind)
      if not name then return end
      for _, btn in ipairs((ns.ButtonsForSpell(name))) do
        if btn:IsVisible() then want[btn] = kind end
      end
    end
    mark(spell, "next")
    mark(util.defensive, "defensive")
    mark(util.interrupt, "interrupt")     -- interrupt wins if it's the same button
  end
  for btn in pairs(lit) do
    if not want[btn] then HideGlow(btn); lit[btn] = nil end
  end
  for btn, kind in pairs(want) do
    if lit[btn] ~= kind then ShowGlow(btn, kind); lit[btn] = kind end
  end
  ns.lastHighlight = spell
  ns.lastUtility = util
  if ns.UtilitySounds then ns.UtilitySounds(util) end
end

-- /tac glow <style>: switch style and show a 3-second preview of all three
-- colors on your bars (blue next, red interrupt, orange defensive).
function ns.SetGlowStyle(name)
  if name and GLOW_STYLES[name] then TactaraDB.glowStyle = name end
  for btn in pairs(lit) do
    HideGlow(btn)
    lit[btn] = nil
  end
  ns.PreviewGlow()
end

function ns.PreviewGlow()
  if mapDirty then RebuildMap() end
  local kinds = { "next", "interrupt", "defensive" }
  local shown = 0
  ns.previewing = true
  for _, btn in ipairs(buttonList) do
    if shown >= 3 then break end
    local slot = ButtonSlot(btn)
    if slot and SlotSpellName(slot) and btn:IsVisible() then
      shown = shown + 1
      ShowGlow(btn, kinds[shown])
      lit[btn] = kinds[shown]
    end
  end
  C_Timer.After(3, function()
    ns.previewing = false
    for btn in pairs(lit) do
      HideGlow(btn)
      lit[btn] = nil
    end
    ns.UpdateHighlight()
  end)
  return shown
end

function ns.HelperRefresh()
  ns.UpdateHighlight()
  ns.UpdateDisplay()
  if ns.UpdateHelperPopup then ns.UpdateHelperPopup() end
end

---------------------------------------------------------------------------
-- Events + a light refresh tick (cooldowns finishing, procs appearing)
---------------------------------------------------------------------------

local f = CreateFrame("Frame")
ns.helperFrame = f

local function Reg(event, unit)
  if unit and f.RegisterUnitEvent then
    pcall(f.RegisterUnitEvent, f, event, unit)
  else
    pcall(f.RegisterEvent, f, event)
  end
end

for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
  "UPDATE_SHAPESHIFT_FORM", "PLAYER_ENTERING_WORLD", "ACTIONBAR_HIDEGRID" }) do
  Reg(e)
end
Reg("UPDATE_STEALTH")   -- the key bar shows Stealth, then the opener
-- mounting, and taking or leaving a flight path (for "hide while mounted")
for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE",
  "PLAYER_REGEN_DISABLED", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED" }) do
  Reg(e)
end
Reg("UNIT_SPELLCAST_SUCCEEDED", "player")
Reg("UNIT_SPELLCAST_START", "player")
Reg("UNIT_SPELLCAST_INTERRUPTED", "player")
Reg("UI_ERROR_MESSAGE")      -- "Target too close"

f:SetScript("OnEvent", function(self, event, ...)
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    local _, _, spellID = ...
    ns.OnPlayerCast(spellID)
    if ns.loggedIn then
      ns.AimKey()                            -- you marked it yourself: the key goes on
      ns.OpenerCast(SpellName(spellID), "done")
    end
    return
  end
  if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_INTERRUPTED" then
    local _, _, spellID = ...
    if ns.loggedIn then ns.OpenerCast(SpellName(spellID), event == "UNIT_SPELLCAST_START" and "started" or "stopped") end
    return
  end
  if event == "UI_ERROR_MESSAGE" then
    local _, message = ...
    ns.NoteTooClose(message or "")
    return
  end
  if event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_PAGE_CHANGED" or event == "UPDATE_BONUS_ACTIONBAR"
    or event == "UPDATE_SHAPESHIFT_FORM" or event == "PLAYER_ENTERING_WORLD" or event == "ACTIONBAR_HIDEGRID" then
    mapDirty = true    -- stance changes swap the warrior's main bar page
  end
  if event == "PLAYER_TARGET_CHANGED" then
    ns.NoteTooClose(nil)
    if ns.loggedIn then ns.AimKey(true) end
  end
  if ns.loggedIn then ns.HelperRefresh() end
end)

local elapsedTotal, sinceMap = 0, 0
f:SetScript("OnUpdate", function(self, elapsed)
  elapsedTotal = elapsedTotal + elapsed
  if elapsedTotal < TICK then return end
  sinceMap = sinceMap + elapsedTotal
  elapsedTotal = 0
  if not ns.loggedIn then return end
  if sinceMap > 2 then          -- bar addons can page without events we see
    mapDirty = true
    sinceMap = 0
  end
  if InCombat() or HasHostileTarget() or next(lit) then
    ns.HelperRefresh()
  end
end)

function ns.HelperDiagnose()
  local spell = ns.HelperPick()
  local btns, total = ns.ButtonsForSpell(spell or "")
  local comp = ns.HelperComp()
  local mode = ns.HelperUsesPriority(comp) and "priority list" or "sequence"
  return ("bar highlight %s (%s) | timers: %s | %d action buttons found | now pointing at: %s%s"):format(
    TactaraCharDB.highlight and "ON" or "OFF", mode, ns.TrackerSummary(), total, tostring(spell or "nothing (no enemy targeted)"),
    spell and (" (on " .. #btns .. " button" .. (#btns == 1 and "" or "s") .. ")") or "")
end
