-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: buff/debuff timers from your own casts.
--
-- WoW Forever often won't tell addons which buffs and debuffs are up
-- (the lookup just comes back empty, in combat or even out of it). So when
-- you cast a spell the rotation checks with @missing / @nodebuff / @ifmissing
-- (Battle Shout, Rend, Thunder Clap, ...), Tactara starts its own countdown.
-- If the game does answer, its answer wins and teaches Tactara the real
-- duration for next time. Out of a fight it's also how Tactara knows about
-- buffs you didn't cast this session (an aspect from before you logged in):
-- they get a countdown too, for when the fight starts and they're hidden.

local ADDON, ns = ...

-- Durations by level, from the Classic ranks. Learned from the game when it shows them.
local function ByLevel(steps)
  return function(level)
    local d = steps[1][2]
    for _, s in ipairs(steps) do
      if level >= s[1] then d = s[2] end
    end
    return d
  end
end

local DEFAULT_DURATIONS = {
  ["Battle Shout"] = 120,
  ["Commanding Shout"] = 120,
  ["Demoralizing Shout"] = 30,
  ["Sunder Armor"] = 30,
  ["Rend"] = ByLevel({ { 1, 9 }, { 10, 12 }, { 20, 15 }, { 30, 18 }, { 40, 21 } }),
  ["Thunder Clap"] = ByLevel({ { 1, 10 }, { 18, 14 }, { 28, 18 }, { 38, 22 }, { 48, 26 }, { 58, 30 } }),
  ["Hamstring"] = 15,
  -- Paladin (Seals last 30 sec; Judgement no longer ends them in Forever)
  ["Seal of Righteousness"] = 30, ["Seal of Command"] = 30, ["Seal of Fury"] = 30,
  ["Seal of the Crusader"] = 30, ["Seal of Light"] = 30, ["Seal of Wisdom"] = 30, ["Seal of Justice"] = 30,
  ["Blessing of Kings"] = 3600, ["Blessing of Might"] = 3600, ["Blessing of Wisdom"] = 3600,
  ["Blessing of Light"] = 3600, ["Blessing of Sanctuary"] = 3600,
  ["Righteous Fury"] = 1800,
  ["Devotion Aura"] = 7200, ["Retribution Aura"] = 7200, ["Concentration Aura"] = 7200,
  -- Hunter (aspects and Trueshot Aura stay until you change them)
  ["Aspect of the Hawk"] = 7200, ["Aspect of the Monkey"] = 7200, ["Aspect of the Beast"] = 7200,
  ["Aspect of the Wild"] = 7200, ["Trueshot Aura"] = 7200,
  ["Hunter's Mark"] = 120, ["Wing Clip"] = 10, ["Serpent Sting"] = 15, ["Scorpid Sting"] = 20, ["Viper Sting"] = 8,
  -- Rogue (Slice and Dice and Rupture: only if the points spent aren't known, see BY_POINTS)
  ["Slice and Dice"] = 15, ["Rupture"] = 12, ["Expose Armor"] = 30,
  -- Priest
  ["Power Word: Fortitude"] = 1800, ["Inner Fire"] = 600, ["Divine Spirit"] = 1800, ["Shadowform"] = 7200,
  ["Shadow Word: Pain"] = 18, ["Devouring Plague"] = 24, ["Holy Fire"] = 10, ["Vampiric Embrace"] = 30,
  -- Shaman (shields lose charges as you're hit, so these are rough; totems
  -- are timed from when you drop them)
  ["Lightning Shield"] = 90, ["Water Shield"] = 90, ["Flame Shock"] = 12, ["Lightning Mastery"] = 15,
  ["Searing Totem"] = 30, ["Magma Totem"] = 20, ["Strength of Earth Totem"] = 300, ["Stoneskin Totem"] = 300,
  ["Windfury Totem"] = 300, ["Grace of Air Totem"] = 300, ["Mana Spring Totem"] = 300, ["Healing Stream Totem"] = 300,
  -- Mage
  ["Arcane Intellect"] = 1800, ["Frost Armor"] = 1800, ["Ice Armor"] = 1800, ["Mage Armor"] = 1800,
  ["Ice Barrier"] = 60, ["Mana Shield"] = 60,
  -- Warlock
  ["Demon Armor"] = 1800, ["Demon Skin"] = 1800, ["Corruption"] = 18, ["Bane of Agony"] = 24,
  ["Immolate"] = 15, ["Siphon Life"] = 30, ["Searing Pain"] = 8,
  -- Druid
  ["Mark of the Wild"] = 1800, ["Thorns"] = 600, ["Omen of Clarity"] = 600, ["Moonkin Form"] = 7200,
  ["Moonfire"] = 12, ["Insect Swarm"] = 12, ["Faerie Fire"] = 40,
  ["Rake"] = 9, ["Rip"] = 12, ["Demoralizing Roar"] = 30,
}
local FALLBACK = { player = 60, target = 15 }

local tracked = { player = {}, target = {} }   -- [key][spell] = expires (GetTime)
local learned = {}                              -- [spell] = seconds
local watch = {}                                -- [spell] = "player" / "target"
local gone = {}                                 -- [spell] = true: the game said this buff isn't on you
local castAt = {}                               -- [spell] = when you last cast it (GetTime)
local JUST_CAST = 1.5                           -- a new buff can take a moment to show up

-- Which spells to time: anything the rotation checks as a buff or debuff.
function ns.SetTrackedSpells(rot)
  for k in pairs(watch) do watch[k] = nil end
  if not rot then return end
  for _, list in pairs(rot.sections) do
    for _, item in ipairs(list) do
      local lines = item.lines or { item }
      for _, line in ipairs(lines) do
        for _, c in ipairs(line.conds or {}) do
          if c.kind == "missing" or c.kind == "ifmissing" then watch[c.arg] = "player" end
          if c.kind == "nodebuff" then watch[c.arg] = "target" end
        end
      end
    end
  end
  ns.ScanBuffs()
end

local function TargetKey()
  local ok, key = pcall(function()
    local guid = UnitGUID("target")
    if ns.IsSecret(guid) or guid == nil then return nil end   -- hidden in some fights
    local key = tostring(guid)
    if ns.IsSecret(key) then return nil end
    return key
  end)
  if ok and key then return key end
  return "current target"
end

local function Duration(spell, unitKind)
  if learned[spell] then return learned[spell] end
  local d = DEFAULT_DURATIONS[spell] or DEFAULT_DURATIONS[ns.Locale.English(spell)]
  if type(d) == "function" then
    local okL, level = pcall(UnitLevel, "player")
    d = d(okL and tonumber(level) or 60)
  end
  return d or FALLBACK[unitKind] or 15
end

-- Finishers that last longer the more combo points you spend: 9 to 21
-- seconds and 8 to 16 (rankedboost.com's WoW Forever pages, December 2026).
local BY_POINTS = {
  ["Slice and Dice"] = { base = 6, each = 3, talent = "Improved Slice and Dice", percent = 15 },
  ["Rupture"] = { base = 6, each = 2, talent = "Blood Splatter", seconds = 6 },
}

local function TalentRank(name)
  local ok, rank = pcall(function()
    local t = ns.ReadBuild().talents.talents
    return t[name] or t[ns.Locale.Spell(name) or name]
  end)
  return ok and tonumber(rank) or 0
end

-- How long this finisher lasts for that many points; nil for other spells.
function ns.FinisherDuration(spell, points)
  local f = BY_POINTS[spell] or BY_POINTS[ns.Locale and ns.Locale.English(spell) or spell]
  if not f or not points or points < 1 then return nil end
  local d = f.base + f.each * math.min(5, points)
  local rank = TalentRank(f.talent)
  return d * (1 + rank * (f.percent or 0) / 100) + rank * (f.seconds or 0)
end

-- How long this spell lasts on you ("player") or your target ("target").
function ns.SpellDuration(spell, unitKind)
  return Duration(spell, unitKind)
end

-- A buff's full length in seconds (math.huge for auras, aspects and forms,
-- which stay until you change them).
function ns.BuffDuration(spell)
  local d = Duration(spell, "player")
  if d >= 7200 then return math.huge end
  return d
end

function ns.LearnDuration(spell, seconds)
  if ns.IsSecret(seconds) then return end
  if ns.FinisherDuration(spell, 1) then return end        -- another length each time
  local ok, valid = pcall(function() return type(seconds) == "number" and seconds > 1 and seconds < 3600 end)
  if ok and valid then learned[spell] = seconds end
end

---------------------------------------------------------------------------
-- Combo points (Rogue, Druid in Cat Form). If the game shows them, that
-- number is used; otherwise Tactara counts your builders since the last
-- finisher (an estimate: extra points from crits and procs aren't seen).
---------------------------------------------------------------------------

local BUILDERS = {
  ["Sinister Strike"] = 1, ["Backstab"] = 1, ["Hemorrhage"] = 1, ["Ghostly Strike"] = 1, ["Gouge"] = 1,
  ["Garrote"] = 1, ["Ambush"] = 1, ["Shank"] = 1, ["Mutilate"] = 2, ["Cheap Shot"] = 2,
  ["Claw"] = 1, ["Shred"] = 1, ["Rake"] = 1, ["Pounce"] = 1, ["Ravage"] = 1, ["Mangle"] = 1,
}
local FINISHERS = {
  ["Eviscerate"] = true, ["Slice and Dice"] = true, ["Rupture"] = true, ["Kidney Shot"] = true,
  ["Expose Armor"] = true, ["Death Mark"] = true, ["Ferocious Bite"] = true, ["Rip"] = true,
}
local counted = 0

-- Your combo points on your target, and true as a second value when that's
-- Tactara's own count because the game hides the number.
function ns.ComboPoints()
  local ok, n = pcall(function()
    local v
    if GetComboPoints then v = GetComboPoints("player", "target") end
    if not ns.IsSecret(v) and v == nil and UnitPower then v = UnitPower("player", 4) end   -- Enum.PowerType.ComboPoints
    if ns.IsSecret(v) or v == nil then return nil end   -- hidden: count from your casts
    return tonumber(v)
  end)
  if ok and n then return n, false end
  return counted, true
end

-- The most combo points you can have (5 unless the game says otherwise).
function ns.ComboMax()
  local ok, m = pcall(function()
    local v = UnitPowerMax and UnitPowerMax("player", 4)
    if ns.IsSecret(v) or type(v) ~= "number" or v <= 0 then return nil end
    return v
  end)
  return (ok and m) or 5
end

-- Does this spell spend your combo points?
function ns.IsFinisher(spellName)
  if not spellName then return false end
  if FINISHERS[spellName] then return true end
  local english = ns.Locale and ns.Locale.English(spellName)
  return english ~= nil and FINISHERS[english] == true
end

-- The points a finisher spent. The cast and the new point count reach
-- addons separately, in either order, so a drop just now is what it was.
local seen, dropped, droppedAt = 0, nil, -math.huge
local JUST_SPENT = 0.6
function ns.NotePoints(newTarget)
  local n = ns.ComboPoints()
  if n < seen and not newTarget then dropped, droppedAt = seen, GetTime() end
  seen = n
end

function ns.PointsSpent()
  if dropped and GetTime() - droppedAt <= JUST_SPENT then return dropped end
  local n = ns.ComboPoints()
  return n > 0 and n or seen > 0 and seen or nil
end

local function CountCombo(spellName)
  if not (BUILDERS[spellName] or FINISHERS[spellName]) then spellName = ns.Locale.English(spellName) end
  if BUILDERS[spellName] then
    counted = math.min(5, counted + BUILDERS[spellName])
  elseif FINISHERS[spellName] then
    counted = 0
  end
end

-- Buffs that replace each other: casting one ends the others, so their
-- timers go too (otherwise Tactara would think your old aspect is still up).
local EXCLUSIVE = {
  { "Devotion Aura", "Retribution Aura", "Concentration Aura", "Sanctity Aura", "Crusader Aura",
    "Shadow Resistance Aura", "Frost Resistance Aura", "Fire Resistance Aura" },
  { "Seal of Righteousness", "Seal of Command", "Seal of Fury", "Seal of the Crusader", "Seal of Light",
    "Seal of Wisdom", "Seal of Justice" },
  { "Blessing of Kings", "Blessing of Might", "Blessing of Wisdom", "Blessing of Light", "Blessing of Sanctuary",
    "Blessing of Salvation" },
  { "Aspect of the Hawk", "Aspect of the Monkey", "Aspect of the Cheetah", "Aspect of the Pack",
    "Aspect of the Beast", "Aspect of the Wild" },
  { "Frost Armor", "Ice Armor", "Mage Armor" },
  { "Demon Skin", "Demon Armor" },
  { "Lightning Shield", "Water Shield" },
}
local groupOf = {}
for _, g in ipairs(EXCLUSIVE) do
  for _, name in ipairs(g) do groupOf[name] = g end
end
ns.EXCLUSIVE_BUFFS = EXCLUSIVE

local function EndOthers(spellName)
  local english = ns.Locale and ns.Locale.English(spellName) or spellName
  local g = groupOf[english]
  if not g then return end
  tracked.player.me = tracked.player.me or {}
  local bucket = tracked.player.me
  for _, name in ipairs(g) do
    if name ~= english then
      bucket[name], gone[name] = nil, true
      if ns.Locale then
        local here = ns.Locale.Spell(name)
        if here then bucket[here], gone[here] = nil, true end
      end
    end
  end
end

-- Called for every successful cast of yours.
function ns.TrackCast(spellName)
  if not spellName then return end
  local lasts
  if ns.IsFinisher(spellName) then
    pcall(function()
      local points = ns.PointsSpent()
      lasts = ns.FinisherDuration(spellName, points)
      ns.lastFinisher = { spell = spellName, points = points, lasts = lasts, at = GetTime() }   -- for /tac probe key
    end)
    dropped = nil                                 -- used: the next finisher has its own
  end
  CountCombo(spellName)
  pcall(ns.NotePoints)
  if ns.IsFinisher(spellName) then dropped = nil end
  pcall(EndOthers, spellName)
  local ok, kind = pcall(function() return watch[spellName] end)
  if not ok or not kind then return end
  local bucket
  if kind == "player" then
    tracked.player.me = tracked.player.me or {}
    bucket = tracked.player.me
    gone[spellName], castAt[spellName] = nil, GetTime()
  else
    local key = TargetKey()
    if ns.IsSecret(key) then key = "current target" end
    tracked.target[key] = tracked.target[key] or {}
    bucket = tracked.target[key]
  end
  local d = lasts or Duration(spellName, kind)
  bucket[spellName] = GetTime() + d
  ns.Debug(("tracking %s for %.0fs"):format(spellName, d))
end

-- Seconds left on our own timer, or nil if we haven't seen it cast.
function ns.TrackedRemaining(unit, spell)
  local bucket
  if unit == "player" then
    bucket = tracked.player.me
  else
    bucket = tracked.target[TargetKey()]
  end
  local exp = bucket and bucket[spell]
  if not exp then return nil end
  local left = exp - GetTime()
  if left <= 0 then
    bucket[spell] = nil
    return nil
  end
  return left
end

-- The game says it's gone (you clicked it off, it was dispelled): drop our timer.
function ns.ForgetTracked(unit, spell)
  local bucket
  if unit == "player" then
    bucket = tracked.player.me
    gone[spell] = true
  else
    bucket = tracked.target[TargetKey()]
  end
  if bucket then bucket[spell] = nil end
end

-- The game shows this buff on you: count down from what it says, so Tactara
-- still knows in a fight, when the game hides it. No end = until you change it.
function ns.NoteAuraUp(spell, aura)
  if watch[spell] ~= "player" or aura == nil then return end
  local ok, exp = pcall(function()
    local e = aura.expirationTime
    if ns.IsSecret(e) then return nil end
    return tonumber(e) or 0
  end)
  if not ok then return end
  gone[spell] = nil
  if exp == nil or exp == 0 then
    if exp == nil and ns.BuffDuration(spell) ~= math.huge then return end     -- no telling how long
    exp = GetTime() + 7200
  end
  tracked.player.me = tracked.player.me or {}
  tracked.player.me[spell] = exp
end

-- Is "not there" from the game the truth about this buff on you? It has to be
-- showing buffs (ns.AuraReadable), and you can't have cast it just now.
function ns.AuraGone(spell)
  if castAt[spell] and GetTime() - castAt[spell] < JUST_CAST then return false end
  return ns.AuraReadable(spell) and true or false
end

-- A buff that stays until you change it (an aspect, an aura), in a fight, that
-- Tactara knows nothing about: you may well have it. Asking for it would never
-- end, so the answer is "can't tell". Others get asked for: one cast settles it.
function ns.BuffUnknown(spell)
  return ns.InFight() and not gone[spell] and ns.BuffDuration(spell) == math.huge
end

-- Out of a fight: look at every buff the rotation checks, while the game shows them.
function ns.ScanBuffs()
  if ns.InFight() or not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return end
  for spell, kind in pairs(watch) do
    if kind == "player" then
      local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", spell, "HELPFUL")
      if ok and aura ~= nil then
        ns.NoteAuraSeen(aura)
        ns.NoteAuraUp(spell, aura)
      elseif ok and ns.AuraGone(spell) then
        ns.ForgetTracked("player", spell)
      end
    end
  end
end

-- If we can't tell targets apart, a new target means unknown debuffs.
local f = CreateFrame("Frame")
ns.trackerFrame = f
pcall(f.RegisterEvent, f, "PLAYER_TARGET_CHANGED")
pcall(f.RegisterEvent, f, "PLAYER_REGEN_ENABLED")
pcall(f.RegisterUnitEvent, f, "UNIT_POWER_UPDATE", "player")
pcall(f.RegisterUnitEvent, f, "UNIT_POWER_FREQUENT", "player")
f:SetScript("OnEvent", function(_, event)
  if event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" then ns.NotePoints() return end
  pcall(ns.NotePoints, true)                      -- another target: its points aren't spent
  if event == "PLAYER_REGEN_ENABLED" then counted = 0 return end   -- points fade after the fight
  tracked.target["current target"] = nil
end)

function ns.TrackerSummary()
  local parts = {}
  for spell, exp in pairs(tracked.player.me or {}) do
    local left = exp - GetTime()
    if left > 0 then parts[#parts + 1] = ("%s %ds"):format(spell, math.floor(left)) end
  end
  for spell in pairs(watch) do
    local left = ns.TrackedRemaining("target", spell)
    if left and watch[spell] == "target" then parts[#parts + 1] = ("%s on target %ds"):format(spell, math.floor(left)) end
  end
  table.sort(parts)
  return #parts > 0 and table.concat(parts, ", ") or "none"
end
