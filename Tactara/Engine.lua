-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the one-button engine.
--
-- How it works:
--   * Hidden secure buttons hold the compiled steps as attributes:
--     step1, step2, ... Each step is a small macro.
--   * Every press runs a tiny secure snippet that loads the next step into
--     the button's macro text and advances the counter. One press = one step.
--   * The sequence is rebuilt (out of combat only) whenever your spells,
--     talents or rotation change, and restarts from the opener after combat.
-- Nothing here reads hidden combat data or presses anything for you.
--
-- The buttons always fire on key down (pressAndHoldAction), which is what
-- real keypresses need. They're driven by key bindings: either /tac bind
-- (override binding, see Keys.lua) or Esc > Keybindings > AddOns > Tactara.
-- Action-bar macros can't drive them: WoW doesn't let a macro /click a
-- button that runs another macro.

local ADDON, ns = ...

-- Accept one half of each press, load the step, advance.
--
-- Outside a fight the key stays at the start: with no living enemy targeted
-- it doesn't move at all, and on an enemy it waits on the first step that
-- starts a fight ("holdStep": step 1, except that Hunter's Mark before it is
-- cast once, not over and over). The fight then goes on with the next step
-- (or with the same one after a pull that fills that press:
-- ns.StepAfterPull). So extra presses after a kill, or while you run up to
-- the next enemy, don't use up the opener. "firstStep" is where a new target
-- starts: past the Mark if it's on already (ns.AimKey). [combat] and [harm] are macro conditions: the game doesn't let
-- this snippet see cooldowns, the time or whether a cast worked (checked in
-- Blizzard's RestrictedEnvironment.lua for WoW Forever, December 2026).
--
-- Skills to keep up have two versions of their step (UpkeepLines in
-- Parser.lua): "phase"..i presses with one, then as many with the other.
-- One you cast before the fight sits out its first "wait"..i presses. The
-- main and AoE keys share the count, so you can switch between them.
local PRE_CLICK = [=[
  local want = self:GetAttribute("useKeyDown")
  if want ~= nil then
    local isDown = down and true or false
    if isDown ~= want then return false end
  end
  local n = self:GetAttribute("numSteps") or 0
  if n < 1 then return false end
  local idx = self:GetAttribute("idx") or 1
  local fighting = SecureCmdOptionParse("[combat] 1; 0") == "1"
  local enemy = SecureCmdOptionParse("[harm,nodead] 1; 0") == "1"
  if idx < 1 or idx > n then idx = 1 end
  if not fighting then
    local hold = self:GetAttribute("holdStep") or 1
    local first = self:GetAttribute("firstStep") or 1
    if not enemy then idx = 1 elseif idx > hold then idx = hold elseif idx < first then idx = first end
  end
  local count = 0
  if fighting then count = (self:GetAttribute("count") or 0) + 1 end
  self:SetAttribute("count", count)
  local other = self:GetFrameRef("other")
  if other then other:SetAttribute("count", count) end
  local text = self:GetAttribute("step" .. idx)
  local phase = self:GetAttribute("phase" .. idx)
  if phase then
    local wait = fighting and self:GetAttribute("wait" .. idx) or 0
    if count <= wait and wait > 0 then text = self:GetAttribute("bare" .. idx) or text
    elseif (count - wait) % (2 * phase) >= phase then text = self:GetAttribute("alt" .. idx) or text end
  end
  self:SetAttribute("macrotext", text)
  self:SetAttribute("lastIdx", idx)
  local nxt = idx + 1
  if nxt > n then nxt = self:GetAttribute("loopStart") or 1 end
  if not fighting then
    if not enemy then nxt = 1 elseif self:GetAttribute("afterPull") == 1 then nxt = idx end
  end
  self:SetAttribute("idx", nxt)
]=]

local function CreateSequenceButton(name)
  local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate,SecureHandlerBaseTemplate")
  b:SetSize(1, 1)
  b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
  b:EnableMouse(false)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b:SetAttribute("type", "macro")
  b:SetAttribute("macrotext", "")
  b:SetAttribute("numSteps", 0)
  b:SetAttribute("idx", 1)
  b:SetAttribute("loopStart", 1)
  SecureHandlerWrapScript(b, "OnClick", b, PRE_CLICK)
  -- Fallback lines make failed casts normal, so hide the red error text
  -- just for the duration of a Tactara press.
  b:HookScript("PreClick", function(self, button, down)
    ns.HideErrorsForPress(self, down)
  end)
  b:HookScript("OnClick", function(self, button, down)
    ns.RestoreErrors()
    ns.OnSequenceClick(self, down)
  end)
  return b
end

local errorsHidden = false

function ns.HideErrorsForPress(button, down)
  if not (TactaraDB and TactaraDB.hideErrors) or not UIErrorsFrame then return end
  if (down and true or false) ~= (ns.useKeyDown and true or false) then return end
  if UIErrorsFrame:IsShown() then
    UIErrorsFrame:Hide()
    errorsHidden = true
  end
end

function ns.RestoreErrors()
  if errorsHidden and UIErrorsFrame then
    errorsHidden = false
    UIErrorsFrame:Clear()
    UIErrorsFrame:Show()
  end
end

ns.mainButton = CreateSequenceButton("TactaraMainButton")
ns.aoeButton = CreateSequenceButton("TactaraAoEButton")
if SecureHandlerSetFrameRef then
  SecureHandlerSetFrameRef(ns.mainButton, "other", ns.aoeButton)
  SecureHandlerSetFrameRef(ns.aoeButton, "other", ns.mainButton)
end
-- Tactara Interrupt key: one "step" holding every known interrupt as fallbacks.
ns.interruptButton = CreateSequenceButton("TactaraInterruptButton")
ns.interruptButton.isUtility = true
ns.allButtons = { ns.mainButton, ns.aoeButton, ns.interruptButton }
ns.lastClicked = ns.mainButton

function ns.IsAoEButton(button)
  return button == ns.aoeButton
end

function ns.CompiledFor(button)
  if ns.IsAoEButton(button) then return ns.compiled.aoe end
  return ns.compiled.main
end

function ns.OnSequenceClick(button, down)
  local isDown = down and true or false
  local accepted = isDown == (ns.useKeyDown and true or false)
  if button.isUtility then
    if accepted then ns.Debug("Interrupt key pressed: " .. (button:GetAttribute("step1") or "no interrupt known"):gsub("\n", " / ")) end
    return
  end
  if TactaraDB and TactaraDB.debug then
    local comp = ns.CompiledFor(button)
    local idx = button:GetAttribute("lastIdx") or "?"
    local step = accepted and comp and comp.steps[idx]
    ns.Debug(("%s %s: %s"):format(
      ns.IsAoEButton(button) and "AoE" or "Main",
      isDown and "key down" or "key up",
      accepted and ("step " .. tostring(idx) .. " -> " .. (step and step.label or "?")) or "ignored (other half of the press)"))
    if accepted then ns.debugPressTime = GetTime() end
  end
  if not accepted then return end
  ns.NotePress()
  ns.lastClicked = button
  ns.HelperSync(button)
  ns.HelperRefresh()
end

---------------------------------------------------------------------------
-- Key-down / key-up handling
--
-- Blizzard's secure button only runs its action on ONE half of a press:
-- key down if the ActionButtonUseKeyDown setting is on, key up if it's off.
-- Setting the "pressAndHoldAction" attribute makes it always use key down,
-- whatever that setting is. We then accept only key down ourselves, and the
-- macros send a key-down click. Result: one press = one step = one cast,
-- with no dependence on the player's settings.
--
-- /tac keydown off switches to the old key-up behaviour, for troubleshooting.
---------------------------------------------------------------------------

function ns.SyncKeyDown()
  local mode = TactaraCharDB and TactaraCharDB.keyDown
  ns.useKeyDown = (mode ~= false)
  ns.cvarKeyDown = (GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")) and true or false
  if InCombatLockdown() then
    ns.syncAfterCombat = true
    return
  end
  for _, b in ipairs(ns.allButtons) do
    b:SetAttribute("useKeyDown", ns.useKeyDown)
    b:SetAttribute("pressAndHoldAction", ns.useKeyDown and true or nil)
  end
end

---------------------------------------------------------------------------
-- How fast you press, from your last fights: the key can count presses but
-- not time, so that's how it knows when a Seal is about to run out.
---------------------------------------------------------------------------

local DEFAULT_PRESS = 0.35
local lastPressAt, gaps = nil, {}

function ns.NotePress()
  local now = GetTime()
  local gap = lastPressAt and now - lastPressAt
  lastPressAt = now
  if gap and gap >= 0.05 and gap <= 1.5 and InCombatLockdown() then
    gaps[#gaps + 1] = gap
    if #gaps > 200 then table.remove(gaps, 1) end
  end
end

-- After a fight: the middle of the gaps between presses.
local function LearnPressSpeed()
  if #gaps < 15 or not TactaraCharDB then return end
  local sorted = {}
  for i, g in ipairs(gaps) do sorted[i] = g end
  table.sort(sorted)
  TactaraCharDB.pressEvery = math.floor(sorted[math.ceil(#sorted / 2)] * 100 + 0.5) / 100
end

function ns.PressEvery()
  local p = TactaraCharDB and tonumber(TactaraCharDB.pressEvery)
  return p and math.min(1.5, math.max(0.05, p)) or DEFAULT_PRESS
end

-- How many presses a skill to keep up lasts, less one time around the loop:
-- that's how long it can take the key to get back to it.
function ns.PhasePresses(comp, seconds)
  local around = math.max(1, comp.loopCount or 0)
  return math.max(around, math.floor(seconds * 0.95 / ns.PressEvery() + 0.5) - around)
end

-- PLAYER_REGEN_DISABLED: the last moment buttons can be set before a fight
-- locks them. A Seal you cast on the way in is good for a while, so its step
-- does without it until then.
function ns.FightStarts()
  ns.setAtFightStart = not InCombatLockdown()
  if not ns.setAtFightStart then return end
  for _, b in ipairs({ ns.mainButton, ns.aoeButton }) do
    local comp = ns.CompiledFor(b)
    for i, st in ipairs(comp and comp.steps or {}) do
      if st.bareText then
        local left = ns.TrackedRemaining("player", st.upkeep.spell) or 0
        local around = math.max(1, comp.loopCount or 0)
        b:SetAttribute("wait" .. i, math.max(0, math.floor(left * 0.95 / ns.PressEvery() + 0.5) - around))
      end
    end
  end
end

---------------------------------------------------------------------------
-- Loading compiled steps onto the buttons
---------------------------------------------------------------------------

-- Would these put the same presses on the key?
local function SameKey(a, b)
  if not a or not b or #a.steps ~= #b.steps or a.loopStart ~= b.loopStart then return false end
  for i, st in ipairs(a.steps) do
    if st.text ~= b.steps[i].text or st.altText ~= b.steps[i].altText then return false end
  end
  return true
end

local function ApplyToButton(b, comp)
  if InCombatLockdown() then
    ns.rebuildAfterCombat = true
    return false
  end
  local old = b:GetAttribute("numSteps") or 0
  local n = comp and #comp.steps or 0
  for i = 1, n do
    local st = comp.steps[i]
    b:SetAttribute("step" .. i, st.text)
    b:SetAttribute("alt" .. i, st.altText)
    b:SetAttribute("phase" .. i, st.altText and st.upkeep and ns.PhasePresses(comp, st.upkeep.seconds) or nil)
    b:SetAttribute("bare" .. i, st.bareText)
    b:SetAttribute("wait" .. i, nil)
  end
  if n == 0 and ns.PullOnly(comp) then
    -- no steps yet, only the pull: every press sends the [keypress] lines
    n = 1
    b:SetAttribute("step1", table.concat(comp.prefix, "\n"))
  end
  for i = n + 1, old do
    b:SetAttribute("step" .. i, nil)
    b:SetAttribute("alt" .. i, nil)
    b:SetAttribute("phase" .. i, nil)
    b:SetAttribute("bare" .. i, nil)
    b:SetAttribute("wait" .. i, nil)
  end
  b:SetAttribute("count", 0)
  b:SetAttribute("numSteps", n)
  b:SetAttribute("loopStart", comp and comp.loopStart or 1)
  b:SetAttribute("afterPull", ns.StepAfterPull(comp))
  b:SetAttribute("holdStep", ns.StepThatPulls(comp))
  b:SetAttribute("firstStep", 1)
  b:SetAttribute("idx", 1)
  b:SetAttribute("macrotext", "")
  return true
end

-- Outside a fight: where the key starts on this target. A Hunter's Mark
-- that's on it already is skipped. newTarget: start over for it.
function ns.AimKey(newTarget)
  if InCombatLockdown() then return end
  for _, b in ipairs({ ns.mainButton, ns.aoeButton }) do
    local comp = ns.CompiledFor(b)
    if newTarget and comp then b:SetAttribute("holdStep", ns.StepThatPulls(comp)) end
    local hold, first = b:GetAttribute("holdStep") or 1, 1
    while comp and first < ns.StepThatPulls(comp) do
      local spell = comp.steps[first] and (comp.steps[first].spells or {})[1]
      if not spell or ns.CheckLive({ kind = "nodebuff", arg = spell }) ~= false then break end
      first = first + 1
    end
    if hold > 1 or newTarget then
      b:SetAttribute("firstStep", first)
      local idx = b:GetAttribute("idx") or 1
      if newTarget or idx < first then
        b:SetAttribute("idx", first)
        if b == ns.lastClicked then ns.HelperReset(first) end
      end
    end
  end
end

-- Outside a fight: you've started casting the skill that opens it. The key
-- goes on to the next step, so a press before it lands doesn't cast a second
-- Pyroblast. Interrupted, or no fight after all: it's back.
function ns.OpenerCast(name, state)
  if InCombatLockdown() or not name then return end
  for _, b in ipairs({ ns.mainButton, ns.aoeButton }) do
    local comp = ns.CompiledFor(b)
    local hold = comp and #comp.steps > 1 and ns.StepThatPulls(comp)
    local step = hold and comp.steps[hold]
    if step and (step.spells or {})[1] == name and b:GetAttribute("afterPull") ~= 1 then
      if state == "stopped" then
        b:SetAttribute("holdStep", hold)
        b:SetAttribute("idx", hold)
      elseif b:GetAttribute("holdStep") == hold then
        local after = ns.NextStepIdx(comp, hold)
        b:SetAttribute("holdStep", after)
        b:SetAttribute("idx", after)
      end
      if b == ns.lastClicked then ns.HelperReset(b:GetAttribute("idx")) end
      if state == "done" and C_Timer and C_Timer.After then
        b.openerCast = (b.openerCast or 0) + 1
        local mine = b.openerCast
        C_Timer.After(4, function() if b.openerCast == mine and not ns.InFight() then ns.AimKey(true) end end)
      end
    end
  end
end

ns.LoadButton = ApplyToButton

-- Which rotation should be active? Manual choice wins. Otherwise auto-pick,
-- in this order:
--   1. the talent tree you've put the most points in (rotation "tree:")
--   2. a signature spell you know (rotation "detect:")
--   3. your weapons: two-hand / dual / shield (rotation "weapon:")
--   4. the rotation marked "default: yes"
-- Returns name, wasAuto, reason.
function ns.ResolveActive()
  local class = ns.GetClassToken()
  local chosen = TactaraCharDB and TactaraCharDB.active
  if chosen and chosen ~= "auto" and ns.GetRotationText(chosen) then
    return chosen, false, "your choice"
  end
  local list = ns.ListRotations(class)
  local build = ns.ReadBuild()
  local function weaponFits(r)
    return not r.weapon or r.weapon == "any" or not build.weapon or r.weapon == build.weapon
  end
  if build.top then
    local top = build.top:lower()
    local points = 0
    for _, t in ipairs(build.talents.trees or {}) do if t.name == build.top then points = t.points end end
    local reason = ("%d talent points in %s"):format(points, build.top)
    -- Several rotations can share a tree (Druid cat and bear): prefer the one
    -- that fits your weapon, then the one whose "prefer:" talents you took.
    local best, bestScore
    for _, r in ipairs(list) do
      if r.tree and r.tree:lower() == top then
        local score = weaponFits(r) and 1000 or 0
        for t in (r.prefer or ""):gmatch("[^,]+") do
          score = score + ((build.talents.talents or {})[ns.Locale.Spell(ns.trim(t))] or 0)
        end
        if not bestScore or score > bestScore then best, bestScore = r, score end
      end
    end
    if best then return best.name, true, reason end
  end
  for _, r in ipairs(list) do
    if r.detect and ns.IsKnown(ns.Locale.Spell(r.detect)) then return r.name, true, "you know " .. r.detect end
  end
  if build.weapon then
    for _, r in ipairs(list) do
      if r.weapon == build.weapon then
        local what = ({ ["two-hand"] = "two-hander", dual = "dual wield", shield = "shield" })[build.weapon] or build.weapon
        return r.name, true, "your " .. what
      end
    end
  end
  for _, r in ipairs(list) do
    if r.default then return r.name, true, "default" end
  end
  if list[1] then return list[1].name, true, "first available" end
  return nil, true, nil
end

-- Your level. Right after a level-up the game can still report the old one,
-- so the level from PLAYER_LEVEL_UP counts too.
function ns.PlayerLevel()
  local ok, lv = pcall(UnitLevel, "player")
  lv = (ok and type(lv) == "number") and lv or nil
  if ns.levelUpTo and (not lv or ns.levelUpTo > lv) then lv = ns.levelUpTo end
  return lv
end

function ns.MakeEnv()
  return { isKnown = ns.IsKnown, hasBuff = ns.HasBuff, level = ns.PlayerLevel() }
end

function ns.Rebuild(reason)
  if InCombatLockdown() then
    ns.rebuildAfterCombat = true
    return
  end
  ns.ClearKnownCache()
  ns.InvalidateBuild()

  local name, auto, why = ns.ResolveActive()
  local rot = name and ns.Parse(ns.GetRotationText(name))
  ns.SetTrackedSpells(rot)
  local env = ns.MakeEnv()
  local main = ns.Compile(rot, "main", env)
  local aoe = ns.Compile(rot, "aoe", env)

  -- some buff came or went and it changes nothing: the key stays where it is
  local asBefore = reason == "aura" and name == ns.activeName
    and SameKey(main, ns.compiled.main) and SameKey(aoe, ns.compiled.aoe)
  if not asBefore then
    ApplyToButton(ns.mainButton, main)
    ApplyToButton(ns.aoeButton, aoe)
  end
  local im = main.interruptMacro or ""
  ApplyToButton(ns.interruptButton, { steps = (im ~= "") and { { text = im } } or {}, loopStart = 1 })
  ns.compiled.main, ns.compiled.aoe = main, aoe
  ns.usesBuffChecks = rot and rot.usesBuffChecks or false

  -- Tell the player what changed.
  if name ~= ns.activeName then
    if name then
      ns.Print(("Using |cffffd100%s|r%s. %d opener + %d loop steps, %d helper priorities at your level.")
        :format(name, auto and (" (auto: " .. tostring(why) .. ")") or "", main.openerCount, main.loopCount, #main.priority))
    elseif ns.loggedIn then
      ns.Print("No rotation for your class yet. Open /tac and click New to write one.")
    end
  elseif ns.lastSpells then
    local added = {}
    for _, s in ipairs(main.spells) do
      if not ns.lastSpells[s] then added[#added + 1] = s end
    end
    for _, s in ipairs(aoe.spells) do
      if not ns.lastSpells[s] and not tContains(added, s) then added[#added + 1] = s end
    end
    if #added > 0 then ns.Print("Added to your rotation: |cff00ff00" .. table.concat(added, ", ") .. "|r") end
  end
  ns.lastSpells = {}
  for _, s in ipairs(main.spells) do ns.lastSpells[s] = true end
  for _, s in ipairs(aoe.spells) do ns.lastSpells[s] = true end

  for _, w in ipairs(main.warnings) do ns.Debug(w) end
  if rot then for _, w in ipairs(rot.warnings) do ns.Debug(w) end end

  ns.activeName, ns.activeAuto, ns.activeWhy = name, auto, why
  ns.Debug("rebuilt (" .. tostring(reason) .. ")")
  if not asBefore then
    ns.HelperReset()
    ns.AimKey(true)
  end
  ns.HelperRefresh()
  if ns.Editor and ns.Editor.OnRebuilt then ns.Editor.OnRebuilt() end
end

function ns.OnCombatEnd()
  if ns.syncAfterCombat then
    ns.syncAfterCombat = false
    ns.SyncKeyDown()
  end
  if ns.bindAfterCombat then ns.ApplyBindings() end
  if ns.migrateBindsAfterCombat then ns.MigrateOldKeybinds() end
  ns.rebuildAfterCombat = false
  LearnPressSpeed()
  ns.Rebuild("combat ended")   -- also restarts both sequences at the opener
end

function ns.ResetSequence()
  if InCombatLockdown() then
    ns.Print("The sequence resets by itself when combat ends.")
    return
  end
  for _, b in ipairs(ns.allButtons) do b:SetAttribute("idx", 1) end
  ns.HelperReset()
  ns.HelperRefresh()
  ns.Print("Sequence restarted from the opener.")
end

function ns.PrintSequence(comp, title, isAoE)
  if ns.PullOnly(comp) then
    ns.Print(("%s - %s: nothing to cast yet but the pull."):format(title, ns.activeName or "?"))
    ns.Print(("  0. |cffff8800pull|r %s (first press while out of combat)"):format(comp.pull))
    ns.Print("  every press: " .. table.concat(comp.prefix, " ; "))
    return
  end
  if not comp or #comp.steps == 0 then
    ns.Print(title .. ": no steps (no rotation, or no known spells yet).")
    return
  end
  local note = (isAoE and comp.aoeFallback) and " (no [aoe] section, using [loop])" or ""
  ns.Print(("%s - %s%s"):format(title, ns.activeName or "?", note))
  if comp.pull then
    local pulls = ns.PullQueue(comp)
    ns.Print(("  0. |cffff8800pull|r %s (first press while out of combat)"):format(#pulls > 0 and table.concat(pulls, ", then ") or comp.pull))
  end
  if comp.prefix and #comp.prefix > 0 then
    ns.Print("  every press: " .. table.concat(comp.prefix, " ; "))
  end
  for i, st in ipairs(comp.steps) do
    local tag = (i == comp.loopStart and comp.loopCount > 0) and "|cff00ff00loop>|r " or ""
    if st.kind == "opener" then tag = "|cffffd100open|r " end
    ns.Print(("  %d. %s%s"):format(i, tag, st.label))
  end
end

---------------------------------------------------------------------------
-- /tac test: everything needed to diagnose "it cycles but doesn't cast"
---------------------------------------------------------------------------

function ns.Diagnose()
  local P = ns.Print
  local build = GetBuildInfo and select(4, GetBuildInfo())
  P(("diagnostics - Tactara %s, game interface %s"):format(ns.VersionText(), tostring(build)))
  P(("  key-down setting (ActionButtonUseKeyDown): %s"):format(ns.cvarKeyDown and "ON" or "OFF"))
  P(("  Tactara fires on: %s%s"):format(ns.useKeyDown and "key down (always)" or "key up",
    (not ns.useKeyDown and ns.cvarKeyDown) and " |cffff5555- won't cast while the game setting is ON; use /tac keydown auto|r" or ""))
  for _, b in ipairs({ ns.mainButton, ns.aoeButton }) do
    local label = ns.IsAoEButton(b) and "AoE" or "Main"
    local key1, key2
    if GetBindingKey then key1, key2 = GetBindingKey("CLICK " .. b:GetName() .. ":LeftButton") end
    local keys = key1 and (key1 .. (key2 and (", " .. key2) or "")) or "none"
    P(("  %s key binding: %s | %d steps | next step %s | pressAndHold=%s")
      :format(label, keys, b:GetAttribute("numSteps") or 0, tostring(b:GetAttribute("idx")),
        tostring(b:GetAttribute("pressAndHoldAction"))))
  end
  P(("  Tactara keys (/tac bind): main %s, AoE %s, interrupt %s"):format(ns.KeyLabel("main"), ns.KeyLabel("aoe"), ns.KeyLabel("interrupt")))
  local u = ns.UtilityPicks()
  P(("  interrupts %s (target: %s) | defensives %s | your health: %s")
    :format(TactaraCharDB.interrupts and "ON" or "OFF", tostring(u.castState or "-"),
      TactaraCharDB.defensives and "ON" or "OFF", ns.PlayerHealthPct() and (math.floor(ns.PlayerHealthPct()) .. "%")
        or (ns.HealthCurvesWork() and "hidden (the game shows health-based icons)" or "hidden")))
  P("  " .. ns.HelperDiagnose())
  local known, missing = ns.RotationSpells()
  P(("  rotation spells you know: %d of %d (/tac spells for the list)"):format(#known, #known + #missing))
  P("  build: " .. ns.BuildSummary())
  P(("  rotation: %s (%s) | red error text while pressing: %s | debug: %s")
    :format(tostring(ns.activeName), tostring(ns.activeWhy), TactaraDB.hideErrors and "hidden" or "shown", TactaraDB.debug and "on" or "off"))
  P("  Tip: /tac debug, then press the button on a mob. Chat shows each press, each cast sent, and each error.")
end

---------------------------------------------------------------------------
-- /tac spells: which rotation spells Tactara sees as learned
---------------------------------------------------------------------------

function ns.RotationSpells()
  local rot = ns.activeName and ns.Parse(ns.GetRotationText(ns.activeName))
  local known, missing, seen = {}, {}, {}
  if not rot then return known, missing end
  if not InCombatLockdown() then ns.ClearKnownCache() end
  local function addLine(line)
    if not line.spells then return end
    for _, s in ipairs(line.spells) do
      if not seen[s] then
        seen[s] = true
        if ns.IsKnown(s) then known[#known + 1] = s else missing[#missing + 1] = s end
      end
    end
  end
  for _, line in ipairs(rot.sections.keypress) do addLine(line) end
  for _, key in ipairs({ "opener", "loop", "aoeopener", "aoe" }) do
    for _, step in ipairs(rot.sections[key]) do
      for _, line in ipairs(step.lines) do addLine(line) end
    end
  end
  -- the helper's lists too (buffs, interrupts, defensives)
  for _, key in ipairs({ "priority", "interrupt", "defensive" }) do
    for _, line in ipairs(rot.sections[key]) do addLine(line) end
  end
  return known, missing
end

function ns.ReportSpells()
  if not ns.activeName then
    ns.Print("No active rotation.")
    return
  end
  local known, missing = ns.RotationSpells()
  ns.Print(("%s - spells in use (%d): |cff00ff00%s|r"):format(ns.activeName, #known,
    #known > 0 and table.concat(known, ", ") or "none"))
  if #missing > 0 then
    ns.Print(("Not learned yet (%d): |cffaaaaaa%s|r"):format(#missing, table.concat(missing, ", ")))
    ns.Print("New spells are bought from your class trainer (some come from talents or class quests). "
      .. "Tactara adds each one as soon as you learn it.")
  end
end
