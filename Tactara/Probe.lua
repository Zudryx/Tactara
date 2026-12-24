-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: /tac probe
-- Reports which game information WoW Forever lets addons read, so the
-- build-aware "best next skill" feature can use whatever is available.
-- Run it once out of combat and once in combat (on a mob in the open world).

local ADDON, ns = ...
local unpack = unpack or table.unpack

local function IsHidden(v)
  if issecretvalue then
    local ok, secret = pcall(issecretvalue, v)
    if ok and secret then return true end
  end
  if v == nil then return false end
  local ok = pcall(function() local _ = (v == v) and tostring(v) end)
  return not ok
end

local function Fmt(...)
  local n = select("#", ...)
  if n == 0 then return "nil" end
  local parts = {}
  for i = 1, math.min(n, 8) do
    local v = select(i, ...)
    if IsHidden(v) then
      parts[#parts + 1] = "|cffff5555HIDDEN|r"
    elseif type(v) == "table" then
      local keys = {}
      for k, val in pairs(v) do
        if #keys < 6 then
          keys[#keys + 1] = tostring(k) .. "=" .. (IsHidden(val) and "HIDDEN" or tostring(val))
        end
      end
      parts[#parts + 1] = "{" .. table.concat(keys, " ") .. "}"
    else
      parts[#parts + 1] = tostring(v)
    end
  end
  return table.concat(parts, ", ")
end

local function Check(label, fn)
  local results = { pcall(fn) }
  local ok = table.remove(results, 1)
  local text
  if not ok then
    local err = tostring(results[1] or "?")
    if err:find("MISSING") then
      text = "|cffaaaaaano such API|r"
    else
      text = "|cffff5555error|r " .. err:gsub("^.-:%d+: ", ""):sub(1, 80)
    end
  else
    text = Fmt(unpack(results, 1, math.max(1, #results)))
  end
  ns.Print(("  %s: %s"):format(label, text))
end

local function need(f, name)
  if not f then error("MISSING " .. name) end
  return f
end

function ns.Probe()
  local inCombat = InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player"))
  -- in dungeon fights the game hides your target's name from addons
  local target = UnitName and UnitName("target")
  target = IsHidden(target) and "HIDDEN" or tostring(target or "none")
  local where = "open world"
  if GetInstanceInfo then
    local ok, name, kind = pcall(GetInstanceInfo)
    if ok and kind and kind ~= "none" and not IsHidden(name) and not IsHidden(kind) then
      where = ("in %s (%s)"):format(tostring(name), tostring(kind))
    end
  end
  ns.Print(("probe - %s, %s, target: %s. Please screenshot this and send it over.")
    :format(inCombat and "|cffff5555IN COMBAT|r" or "|cff00ff00out of combat|r", where, target))

  Check("game (Tactara reads it as)", function()
    local specID, specName, role = ns.RetailSpec()
    return ("%s, Interface %s%s"):format(ns.GAME, tostring(ns.INTERFACE),
      specID and (", specialization %s %s (%s)"):format(tostring(specName), tostring(specID), tostring(role)) or "")
  end)

  -- the name your settings are saved under (the game has given an empty realm)
  Check("you (name, realm, Tactara saves as)", function()
    local function q(v) if ns.IsSecret(v) or type(v) ~= "string" then return v end return '"' .. v .. '"' end
    return q(UnitName("player")), q(GetRealmName and GetRealmName()), q(ns.Profiles.CharKey())
  end)

  -- talents / build
  Check("talents (Tactara reader)", function()
    local t = ns.ReadTalents(ns.GetClassToken())
    local parts = {}
    for _, tr in ipairs(t.trees) do parts[#parts + 1] = tr.name .. " " .. tr.points end
    return t.info, table.concat(parts, " / ")
  end)
  Check("talent layout", function()
    local configID = need(C_ClassTalents and C_ClassTalents.GetActiveConfigID, "GetActiveConfigID")()
    local cfg = C_Traits.GetConfigInfo(configID)
    local trees, nodes, subs, minX, maxX, named = 0, 0, {}, nil, nil, 0
    for _, treeID in ipairs(cfg.treeIDs or {}) do
      trees = trees + 1
      for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
        local n = C_Traits.GetNodeInfo(configID, nodeID)
        if n and n.ID and n.ID ~= 0 then
          nodes = nodes + 1
          if n.subTreeID and n.subTreeID ~= 0 then subs[n.subTreeID] = true end
          if n.posX then
            minX = minX and math.min(minX, n.posX) or n.posX
            maxX = maxX and math.max(maxX, n.posX) or n.posX
          end
        end
      end
    end
    local subCount = 0
    for _ in pairs(subs) do subCount = subCount + 1 end
    return ("config %s, %d trees, %d nodes, %d sub-trees, x %s-%s"):format(
      tostring(configID), trees, nodes, subCount, tostring(minX), tostring(maxX))
  end)
  Check("weapon (Tactara reader)", function() return ns.ReadWeapon() end)
  Check("main hand / off hand", function()
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local function loc(slot)
      local id = GetInventoryItemID("player", slot)
      if not id then return "empty" end
      local _, _, _, l = f(id)
      return l
    end
    return loc(16), loc(17)
  end)
  Check("dual wielding", function() return need(IsDualWielding, "IsDualWielding")() end)
  Check("enemies near (Tactara)", function() return ns.CountEnemies() end)

  -- what can be read during a fight
  Check("your power (rage, energy or mana)", function() return need(UnitPower, "UnitPower")("player") end)
  Check("combo points (game / Tactara count)", function()
    local game = GetComboPoints and GetComboPoints("player", "target")
    return game, (ns.ComboPoints())
  end)
  Check("pet", function()
    if not UnitExists("pet") then return "none" end
    return UnitName("pet"), UnitIsDead("pet") and "dead" or "alive"
  end)
  Check("target creature type", function() return UnitCreatureType("target") end)
  Check("target health / max", function() return UnitHealth("target"), UnitHealthMax("target") end)
  Check("YOUR health / max", function() return UnitHealth("player"), UnitHealthMax("player") end)
  -- Your current health is hidden even out of combat (seen with 0.19.3; the
  -- max isn't). Which other ways of reading it does the game have, and do
  -- they give a number?
  local healthFns = {}
  for k, v in pairs(_G) do
    if type(k) == "string" and type(v) == "function" and (k:find("^UnitHealth") or k:find("^GetUnitHealth")) then
      healthFns[#healthFns + 1] = k
    end
  end
  table.sort(healthFns)
  Check("health functions the game has", function()
    return #healthFns > 0 and table.concat(healthFns, " ") or "none"
  end)
  for _, fname in ipairs(healthFns) do
    if fname ~= "UnitHealth" and fname ~= "UnitHealthMax" then
      Check(fname .. "(player)", function() return _G[fname]("player") end)
    end
  end
  if type(C_Secrets) == "table" then
    local names = {}
    for k, v in pairs(C_Secrets) do if type(v) == "function" then names[#names + 1] = k end end
    table.sort(names)
    Check("what the game hides (C_Secrets)", function() return table.concat(names, " ") end)
    for _, k in ipairs(names) do
      if k:find("^ShouldUnit") then
        -- some of these need more than a unit (an aura index, a second
        -- unit...): say so instead of a red error
        Check(k .. "(player)", function()
          local ok, r = pcall(C_Secrets[k], "player")
          if ok then return r end
          if tostring(r):find("Usage", 1, true) or tostring(r):find("bad argument", 1, true) then
            return "needs more than a unit"
          end
          error(r, 0)
        end)
      end
    end
  end
  Check("health bar on your player frame", function()
    local bar = PlayerFrame and PlayerFrame.healthbar
    if not bar and PlayerFrame_GetHealthBar then bar = PlayerFrame_GetHealthBar() end
    if not bar and PlayerFrame and PlayerFrame.PlayerFrameContent then
      local main = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
      bar = main and main.HealthBarsContainer and main.HealthBarsContainer.HealthBar
    end
    if not (bar and bar.GetValue and bar.GetMinMaxValues) then return "not found" end
    local _, max = bar:GetMinMaxValues()
    return bar:GetValue(), max
  end)
  Check("target casting (name, interruptible?)", function()
    local name, _, _, _, _, _, _, notInt = UnitCastingInfo("target")
    if not name then
      local cname, _, _, _, _, _, cnot = UnitChannelInfo("target")
      if not cname then return "not casting" end
      return cname, cnot
    end
    return name, notInt
  end)
  Check("Tactara reads target cast as", function() return ns.TargetCastState() end)
  -- a buff and a debuff your rotation checks, and two of its spells
  local comp = ns.compiled and ns.compiled.main
  local buff, debuff
  for _, e in ipairs(comp and comp.priority or {}) do
    for _, c in ipairs(e.live or {}) do
      if c.kind == "missing" and not buff then buff = c.arg end
      if c.kind == "nodebuff" and not debuff then debuff = c.arg end
    end
  end
  if buff then
    Check(buff .. " on you", function()
      local a = need(C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName, "GetAuraDataBySpellName")("player", buff, "HELPFUL")
      if a == nil then return "not up" end
      return a.expirationTime, a.duration
    end)
  end
  if debuff then
    Check(debuff .. " on target", function()
      local a = need(C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName, "GetAuraDataBySpellName")("target", debuff, "HARMFUL")
      if a == nil then return "not up" end
      return a.expirationTime, a.duration
    end)
  end
  local knownSpells = {}
  for _, s in ipairs(comp and comp.spells or {}) do
    if ns.IsKnown(s) and #knownSpells < 2 then knownSpells[#knownSpells + 1] = s end
  end
  for _, sp in ipairs(knownSpells) do
    Check(sp .. " cooldown", function() return need(C_Spell and C_Spell.GetSpellCooldown, "GetSpellCooldown")(sp) end)
    Check(sp .. " usable / no power", function() return need(C_Spell and C_Spell.IsSpellUsable, "IsSpellUsable")(sp) end)
  end
end

---------------------------------------------------------------------------
-- /tac probe health: WoW Forever hides your current health from addons (seen
-- with 0.19.3). Newer game versions let an addon hand a hidden value to the
-- game through a "curve" and have it set an icon's alpha, without the addon
-- ever reading the value. This finds out whether Forever allows that: it
-- lists the curve functions, tests a curve, and shows two test squares for
-- 30 seconds whose alpha comes straight from your health. One square assumes
-- health is given as 0-1, the other as 0-100; each should show while you're
-- below 90% health and vanish above it.
---------------------------------------------------------------------------

local HEALTH_TEST_SECONDS = 30

local function MethodNames(obj)
  local names, seen = {}, {}
  local function add(t)
    if type(t) ~= "table" then return end
    for k, v in pairs(t) do
      if type(k) == "string" and type(v) == "function" and not seen[k] then
        seen[k] = true
        names[#names + 1] = k
      end
    end
  end
  if type(obj) == "table" then add(obj) end
  local okM, mt = pcall(getmetatable, obj)
  if okM and type(mt) == "table" then add(mt.__index) end
  table.sort(names)
  return #names > 0 and table.concat(names, " ") or "none found"
end

-- a step curve: 1 below `at`, 0 from `at` up
local function StepCurve(at)
  local curve = C_CurveUtil.CreateCurve()
  if curve.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then
    curve:SetType(Enum.LuaCurveType.Step)
  end
  curve:AddPoint(0, 1)
  curve:AddPoint(at, 0)
  return curve
end

local healthTest

local function ShowHealthTest(curves)
  if not healthTest then
    local f = CreateFrame("Frame", "TactaraHealthTest", UIParent)
    f:SetSize(220, 90)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
    f:SetFrameStrata("DIALOG")
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", f, "TOP", 0, 0)
    f.title:SetText("Tactara health test")
    f.squares, f.labels = {}, {}
    for i, label in ipairs({ "0-1", "0-100" }) do
      local sq = f:CreateTexture(nil, "ARTWORK")
      sq:SetSize(40, 40)
      sq:SetPoint("TOP", f, "TOP", (i == 1) and -50 or 50, -20)
      sq:SetColorTexture(1, 0.15, 0.15, 1)
      f.squares[i] = sq
      local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      fs:SetPoint("TOP", sq, "BOTTOM", 0, -2)
      fs:SetText(label)
      f.labels[i] = fs
    end
    f:SetScript("OnUpdate", function(self, elapsed)
      self.wait = (self.wait or 0) - (elapsed or 0)
      if GetTime() >= (self.endsAt or 0) then
        self:Hide()
        ns.Print("health test finished.")
        return
      end
      if self.wait > 0 then return end
      self.wait = 0.1
      for i, sq in ipairs(self.squares) do
        local curve = self.curves and self.curves[i]
        if curve then
          local ok, err = pcall(function()
            sq:SetAlpha(UnitHealthPercent("player", true, curve))
          end)
          if not ok and not self.reported[i] then
            self.reported[i] = true
            ns.Print(("health test, %s square: the game refused (%s)"):format(self.labels[i]:GetText(),
              tostring(err):gsub("^.-:%d+: ", ""):sub(1, 80)))
          end
        end
      end
    end)
    healthTest = f
  end
  healthTest.curves = curves
  healthTest.reported = {}
  healthTest.wait = 0
  healthTest.endsAt = GetTime() + HEALTH_TEST_SECONDS
  healthTest:Show()
end

function ns.ProbeHealth()
  ns.Print("probe health - can the game show an icon by your health without Tactara reading it?"
    .. " Please screenshot this and send it over.")
  Check("health percent function", function() return need(UnitHealthPercent, "UnitHealthPercent") and "yes" end)
  Check("curve functions (C_CurveUtil)", function() return MethodNames(need(C_CurveUtil, "C_CurveUtil")) end)
  Check("CurveConstants", function()
    local keys = {}
    for k in pairs(need(CurveConstants, "CurveConstants")) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    return table.concat(keys, " ")
  end)
  Check("curve types (Enum.LuaCurveType)", function()
    local keys = {}
    for k in pairs(need(Enum and Enum.LuaCurveType, "Enum.LuaCurveType")) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    return table.concat(keys, " ")
  end)
  if not (C_CurveUtil and C_CurveUtil.CreateCurve and UnitHealthPercent) then
    ns.Print("  no curves here, so no test squares.")
    return
  end
  local okC, curve01 = pcall(StepCurve, 0.9)
  local okH, curve100 = pcall(StepCurve, 90)
  Check("curve methods", function()
    if not okC then error(curve01) end
    return MethodNames(curve01)
  end)
  Check("test curve, 0-1 scale, at 50% / 95%", function()
    if not okC then error(curve01) end
    return curve01:Evaluate(0.5), curve01:Evaluate(0.95)
  end)
  Check("test curve, 0-100 scale, at 50 / 95", function()
    if not okH then error(curve100) end
    return curve100:Evaluate(50), curve100:Evaluate(95)
  end)
  Check("your health through the curve", function()
    if not okC then error(curve01) end
    return UnitHealthPercent("player", true, curve01)
  end)
  if okC or okH then
    ShowHealthTest({ okC and curve01 or nil, okH and curve100 or nil })
    ns.Print(("  Two red squares are on screen for %d seconds. Each should show while you're below 90%% health"
      .. " and disappear above it. Tell me which one (0-1 or 0-100) does that, if either."):format(HEALTH_TEST_SECONDS))
  end
end

---------------------------------------------------------------------------
-- /tac probe target: can the game show an icon by your TARGET's health?
-- Tactara can't read it (the game hides it), but it might let the game show
-- or hide a square by it, as it does for your own health. If this works,
-- the helper can tell a Rogue to use Eviscerate on a target that's nearly
-- dead (Icy Veins) instead of Slice and Dice or Rupture.
---------------------------------------------------------------------------

local TARGET_TEST_SECONDS, TARGET_TEST_PCT = 90, 50
local targetTest

function ns.ProbeTargetHealth()
  ns.Print("probe target - can the game show an icon by your target's health without Tactara reading it?"
    .. " Please screenshot this and send it over.")
  Check("you have a target", function()
    return UnitExists("target") and (UnitCanAttack("player", "target") and "an enemy" or "not an enemy") or "none"
  end)
  Check("target health percent (plain)", function() return need(UnitHealthPercent, "UnitHealthPercent")("target") end)
  if not (C_CurveUtil and C_CurveUtil.CreateCurve and UnitHealthPercent) then
    ns.Print("  no curves here, so no test square.")
    return
  end
  local ok, curve = pcall(StepCurve, TARGET_TEST_PCT / 100)
  Check("target health through the curve", function()
    if not ok then error(curve) end
    return UnitHealthPercent("target", true, curve)
  end)
  if not ok then return end
  if not targetTest then
    local f = CreateFrame("Frame", "TactaraTargetHealthTest", UIParent)
    f:SetSize(220, 80)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
    f:SetFrameStrata("DIALOG")
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", f, "TOP", 0, 0)
    f.title:SetText("Tactara target health test")
    f.square = f:CreateTexture(nil, "ARTWORK")
    f.square:SetSize(40, 40)
    f.square:SetPoint("TOP", f, "TOP", 0, -20)
    f.square:SetColorTexture(1, 0.15, 0.15, 1)
    f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.label:SetPoint("TOP", f.square, "BOTTOM", 0, -2)
    f.label:SetText(("target below %d%%"):format(TARGET_TEST_PCT))
    f:SetScript("OnUpdate", function(self, elapsed)
      self.wait = (self.wait or 0) - (elapsed or 0)
      if GetTime() >= (self.endsAt or 0) then
        self:Hide()
        ns.Print("target health test finished.")
        return
      end
      if self.wait > 0 then return end
      self.wait = 0.1
      local okA, err = pcall(function()
        if not UnitExists("target") then self.square:SetAlpha(0) return end
        self.square:SetAlpha(UnitHealthPercent("target", true, self.curve))
      end)
      if not okA and not self.reported then
        self.reported = true
        self.square:SetAlpha(0)
        ns.Print(("target health test: the game refused (%s)"):format(tostring(err):gsub("^.-:%d+: ", ""):sub(1, 80)))
      end
    end)
    targetTest = f
  end
  targetTest.curve = curve
  targetTest.reported = false
  targetTest.wait = 0
  targetTest.endsAt = GetTime() + TARGET_TEST_SECONDS
  targetTest:Show()
  ns.Print(("  A red square is on screen for %d seconds. Fight an enemy: the square should stay hidden while"
    .. " your target is above %d%% health and show once it drops below. Try it once in the open world and once"
    .. " in a dungeon."):format(TARGET_TEST_SECONDS, TARGET_TEST_PCT))
end

---------------------------------------------------------------------------
-- A window with text you can copy (Ctrl+C), for reports that are too long
-- for a screenshot.
---------------------------------------------------------------------------

local copyFrame

-- opts (optional): { editable = true, button = "Import", hint = "...",
-- onAccept = function(text) return true to close end }
function ns.ShowCopyText(title, text, opts)
  opts = opts or {}
  if not copyFrame then
    local ok, f = pcall(CreateFrame, "Frame", "TactaraCopyFrame", UIParent, "BasicFrameTemplateWithInset")
    if not ok or not f then f = CreateFrame("Frame", "TactaraCopyFrame", UIParent) end
    f:SetSize(640, 440)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if UISpecialFrames then table.insert(UISpecialFrames, "TactaraCopyFrame") end
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.title:SetPoint("TOP", f, "TOP", 0, -6)
    f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
    local okS, scroll = pcall(CreateFrame, "ScrollFrame", "TactaraCopyScroll", f, "UIPanelScrollFrameTemplate")
    if not okS or not scroll then scroll = CreateFrame("ScrollFrame", "TactaraCopyScroll", f) end
    scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -30)
    scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -32, 32)
    local eb = CreateFrame("EditBox", "TactaraCopyText", scroll)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:SetFontObject(ChatFontNormal)
    eb:SetWidth(580)
    eb:SetMaxLetters(0)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    -- read only unless it's for pasting: typing puts the text back
    eb:SetScript("OnTextChanged", function(self, userInput)
      if userInput and not f.editable then self:SetText(f.text or ""); self:HighlightText() end
    end)
    scroll:SetScrollChild(eb)
    f.edit = eb
    f.accept = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.accept:SetSize(100, 22)
    f.accept:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 8)
    f.accept:SetScript("OnClick", function()
      if f.onAccept and f.onAccept(f.edit:GetText()) ~= false then f:Hide() end
    end)
    copyFrame = f
  end
  local f = copyFrame
  f.text, f.editable, f.onAccept = text, opts.editable, opts.onAccept
  f.title:SetText(title)
  ns.Style.TitleIcon(f, f.title)
  f.hint:SetText(opts.hint or "It's all selected: press Ctrl+C to copy it, then paste it anywhere.")
  if opts.button then f.accept:SetText(opts.button); f.accept:Show() else f.accept:Hide() end
  f.edit:SetText(text)
  f:Show()
  f.edit:SetFocus()
  if not opts.editable then f.edit:HighlightText() end
  return f
end

---------------------------------------------------------------------------
-- /tac probe talents
-- Read only: reports how WoW Forever's talents look to an addon (trees,
-- talents, ranks, requirements, which talent functions exist, and how the
-- talent window is built), for the talent planner. It never learns, stages
-- or changes a talent. Best run with the talent window open.
---------------------------------------------------------------------------

local TALENT_FUNCTIONS = {
  "C_ClassTalents.GetActiveConfigID", "C_ClassTalents.CanChangeTalents", "C_ClassTalents.CommitConfig",
  "C_ClassTalents.LoadConfig", "C_ClassTalents.SaveConfig", "C_ClassTalents.GetConfigIDsBySpecID",
  "C_ClassTalents.ImportLoadout", "C_ClassTalents.GetLastSelectedSavedConfigID",
  "C_Traits.GetConfigInfo", "C_Traits.GetTreeInfo", "C_Traits.GetTreeNodes", "C_Traits.GetNodeInfo",
  "C_Traits.GetEntryInfo", "C_Traits.GetDefinitionInfo", "C_Traits.GetConditionInfo",
  "C_Traits.GetTreeCurrencyInfo", "C_Traits.CanPurchaseRank", "C_Traits.PurchaseRank", "C_Traits.RefundRank",
  "C_Traits.SetSelection", "C_Traits.CommitConfig", "C_Traits.ConfigHasStagedChanges",
  "C_Traits.RollbackConfig", "C_Traits.ResetTree", "C_Traits.GetLoadoutSerializationVersion",
  "C_SpecializationInfo.GetActiveSpecGroup", "C_SpecializationInfo.GetNumSpecGroups",
  "C_SpecializationInfo.CanPlayerUseTalentUI", "C_SpecializationInfo.CanPlayerUseTalentSpecUI",
  "GetTalentInfo", "LearnTalent", "GetNumTalentTabs", "GetUnspentTalentPoints", "UnitCharacterPoints",
  "GetActiveTalentGroup", "GetNumTalentGroups",
}

local function Has(path)
  local t = _G
  for part in path:gmatch("[^%.]+") do
    if type(t) ~= "table" then return false end
    t = t[part]
  end
  return t ~= nil
end

local function Str(v)
  if IsHidden(v) then return "HIDDEN" end
  if type(v) == "table" then return Fmt(v) end
  return tostring(v)
end

local function TalentName(configID, node)
  local entryID = (node.activeEntry and node.activeEntry.entryID) or (node.entryIDs and node.entryIDs[1])
  if not entryID then return "?", nil, 0 end
  local entry = C_Traits.GetEntryInfo(configID, entryID) or {}
  local def = entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID) or {}
  local spellID = def.spellID or def.overriddenSpellID
  local name = (def.overrideName and def.overrideName ~= "" and def.overrideName)
    or (spellID and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or "?"
  return name, spellID, entry.maxRanks or 0
end

function ns.ProbeTalents()
  local L = {}
  local function add(text) L[#L + 1] = text end
  local function try(label, fn)
    local r = { pcall(fn) }
    if not r[1] then add(label .. ": error " .. tostring(r[2]):gsub("^.-:%d+: ", ""):sub(1, 100)) end
    return r[1]
  end

  local version, build, _, iface = GetBuildInfo()
  local _, class = UnitClass("player")
  add(("Tactara %s talent probe. Read only: nothing was learned or changed."):format(ns.VersionText()))
  add(("game %s (%s), interface %s, %s level %s"):format(tostring(version), tostring(build), tostring(iface), tostring(class),
    tostring(UnitLevel and UnitLevel("player"))))

  local yes, no = {}, {}
  for _, f in ipairs(TALENT_FUNCTIONS) do
    if Has(f) then yes[#yes + 1] = f else no[#no + 1] = f end
  end
  add("functions there: " .. (#yes > 0 and table.concat(yes, ", ") or "none"))
  add("functions missing: " .. (#no > 0 and table.concat(no, ", ") or "none"))

  try("can change talents", function()
    if C_ClassTalents and C_ClassTalents.CanChangeTalents then
      local canChange, canAdd, err = C_ClassTalents.CanChangeTalents()
      add(("can change talents: %s, can add: %s, reason: %s"):format(Str(canChange), Str(canAdd), Str(err)))
    end
    if UnitCharacterPoints then add("UnitCharacterPoints: " .. Str(UnitCharacterPoints("player"))) end
    if GetUnspentTalentPoints then add("GetUnspentTalentPoints: " .. Str(GetUnspentTalentPoints())) end
    if C_SpecializationInfo and C_SpecializationInfo.GetNumSpecGroups then
      add(("spec groups: %s, active: %s"):format(Str(C_SpecializationInfo.GetNumSpecGroups()),
        Str(C_SpecializationInfo.GetActiveSpecGroup and C_SpecializationInfo.GetActiveSpecGroup())))
    end
  end)

  local configID
  local nodes = {}
  local okTree = try("talent config", function()
    configID = C_ClassTalents.GetActiveConfigID()
    local cfg = C_Traits.GetConfigInfo(configID) or {}
    add(("config %s, type %s, name %s, trees %s"):format(Str(configID), Str(cfg.type), Str(cfg.name),
      table.concat(cfg.treeIDs or {}, " ")))
    for _, treeID in ipairs(cfg.treeIDs or {}) do
      if C_Traits.GetTreeInfo then
        local ti = C_Traits.GetTreeInfo(configID, treeID) or {}
        local gates = {}
        for _, g in ipairs(ti.gates or {}) do
          gates[#gates + 1] = ("node %s cond %s"):format(Str(g.topLeftNodeID), Str(g.conditionID))
        end
        add(("tree %s gates: %s"):format(treeID, #gates > 0 and table.concat(gates, "; ") or "none"))
      end
      if C_Traits.GetTreeCurrencyInfo then
        for _, c in ipairs(C_Traits.GetTreeCurrencyInfo(configID, treeID, false) or {}) do
          add(("tree %s points: currency %s, unspent %s, max %s, spent %s"):format(treeID, Str(c.traitCurrencyID),
            Str(c.quantity), Str(c.maxQuantity), Str(c.spent)))
        end
      end
      for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
        local n = C_Traits.GetNodeInfo(configID, nodeID)
        if n and n.ID and n.ID ~= 0 then nodes[#nodes + 1] = n end
      end
    end
  end)

  if okTree and #nodes > 0 then
    table.sort(nodes, function(a, b)
      local sa, sb = a.subTreeID or 0, b.subTreeID or 0
      if sa ~= sb then return sa < sb end
      if (a.posY or 0) ~= (b.posY or 0) then return (a.posY or 0) < (b.posY or 0) end
      return (a.posX or 0) < (b.posX or 0)
    end)
    add(("%d talents (sub-tree, x, y, ranks, flags, name, spell id, requirements, arrows to):"):format(#nodes))
    local condSeen, firstBuyable = {}, nil
    for _, n in ipairs(nodes) do
      try("talent " .. tostring(n.ID), function()
        local name, spellID, entryMax = TalentName(configID, n)
        local flags = {}
        if n.isAvailable then flags[#flags + 1] = "available" end
        if n.canPurchaseRank then flags[#flags + 1] = "can-learn"; firstBuyable = firstBuyable or n end
        if n.meetsEdgeRequirements == false then flags[#flags + 1] = "needs-arrow" end
        if n.isVisible == false then flags[#flags + 1] = "hidden" end
        if n.entryIDs and #n.entryIDs > 1 then flags[#flags + 1] = "choice-of-" .. #n.entryIDs end
        local conds = {}
        for _, cid in ipairs(n.conditionIDs or {}) do
          conds[#conds + 1] = tostring(cid)
          condSeen[cid] = true
        end
        local edges = {}
        for _, e in ipairs(n.visibleEdges or {}) do edges[#edges + 1] = tostring(e.targetNode) end
        add(("n%s sub%s x%s y%s %s/%s type%s [%s] %s spell%s cond[%s] ->[%s]%s"):format(
          Str(n.ID), Str(n.subTreeID or 0), Str(n.posX), Str(n.posY), Str(n.ranksPurchased or n.currentRank or 0),
          Str(n.maxRanks or entryMax), Str(n.type), table.concat(flags, ","), name, Str(spellID),
          table.concat(conds, ","), table.concat(edges, ","),
          (n.groupIDs and #n.groupIDs > 0) and (" groups[" .. table.concat(n.groupIDs, ",") .. "]") or ""))
      end)
    end
    if C_Traits.GetConditionInfo then
      local ids = {}
      for cid in pairs(condSeen) do ids[#ids + 1] = cid end
      table.sort(ids)
      for _, cid in ipairs(ids) do
        try("requirement " .. cid, function()
          local c = C_Traits.GetConditionInfo(configID, cid) or {}
          add(("requirement %s: points spent %s, level %s, met %s, gate %s, always %s"):format(cid,
            Str(c.spentAmountRequired), Str(c.playerLevel), Str(c.isMet), Str(c.isGate), Str(c.isAlwaysMet)))
        end)
      end
    end
    if firstBuyable and C_Traits.CanPurchaseRank then
      try("can learn check", function()
        local entryID = firstBuyable.nextEntry and firstBuyable.nextEntry.entryID
          or (firstBuyable.entryIDs and firstBuyable.entryIDs[1])
        add(("check only, not learned: CanPurchaseRank(n%s) = %s"):format(Str(firstBuyable.ID),
          Str(C_Traits.CanPurchaseRank(configID, firstBuyable.ID, entryID))))
      end)
    end
  end

  -- how the talent window is built (for putting a glow on the next talent)
  try("talent window", function()
    local loaded = {}
    local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    for _, a in ipairs({ "Blizzard_PlayerSpells", "Blizzard_ClassTalentUI", "Blizzard_TalentUI" }) do
      local ok, l = pcall(isLoaded or function() return nil end, a)
      loaded[#loaded + 1] = a .. "=" .. Str(ok and l)
    end
    add("talent UI addons loaded: " .. table.concat(loaded, ", "))
    local candidates = {
      { "PlayerSpellsFrame", PlayerSpellsFrame }, { "PlayerSpellsFrame.TalentsFrame", PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame },
      { "ClassTalentFrame", ClassTalentFrame }, { "ClassTalentFrame.TalentsTab", ClassTalentFrame and ClassTalentFrame.TalentsTab },
      { "PlayerTalentFrame", PlayerTalentFrame }, { "TalentFrame", TalentFrame },
      { "PlayerTalentFrameTalent1", _G.PlayerTalentFrameTalent1 }, { "TalentFrameTalent1", _G.TalentFrameTalent1 },
    }
    for _, c in ipairs(candidates) do
      local f = c[2]
      if f then
        local shown = f.IsShown and f:IsShown()
        local methods = {}
        for _, m in ipairs({ "GetTalentButtonByNodeID", "EnumerateAllTalentButtons", "GetConfigID", "GetTalentTreeID" }) do
          if f[m] then methods[#methods + 1] = m end
        end
        add(("%s: there, %s%s"):format(c[1], shown and "shown" or "not shown",
          #methods > 0 and (", has " .. table.concat(methods, ", ")) or ""))
        if f.GetTalentButtonByNodeID and nodes[1] then
          local okB, btn = pcall(f.GetTalentButtonByNodeID, f, nodes[1].ID)
          if okB and btn then
            add(("  button for n%s: %s, %sx%s"):format(Str(nodes[1].ID), Str(btn.GetName and btn:GetName() or "unnamed"),
              Str(btn.GetWidth and math.floor(btn:GetWidth())), Str(btn.GetHeight and math.floor(btn:GetHeight()))))
          end
        end
      else
        add(c[1] .. ": not there")
      end
    end
  end)

  local text = table.concat(L, "\n")
  ns.ShowCopyText("Tactara talent probe", text)
  local windowOpen = (PlayerSpellsFrame and PlayerSpellsFrame:IsShown()) or (ClassTalentFrame and ClassTalentFrame:IsShown())
    or (PlayerTalentFrame and PlayerTalentFrame:IsShown()) or (TalentFrame and TalentFrame:IsShown())
  ns.Print("Talent probe done. Copy the text in the window (Ctrl+C) and paste it to whoever asked for it. Nothing was changed.")
  if not windowOpen then
    ns.Print("Tip: open your talent window (N) and run |cffffd100/tac probe talents|r again, so the report covers the window too.")
  end
  return text
end

---------------------------------------------------------------------------
-- /tac probe spells
-- Read only: every spell in your spellbook with its exact name and ID,
-- line by line (class, specialization, others), marked passive, other
-- specialization or not learned yet. Rotations are written from these
-- names, not from memory. Saved per character and specialization, so it
-- survives a /reload and can be sent as the SavedVariables file.
---------------------------------------------------------------------------

local SPELL_DUMPS_KEPT = 40

-- Retail: every talent in your specialization's trees (class, spec and
-- hero), taken or not, so a rotation can name talents you haven't taken.
-- Talents that belong to your other specializations are listed last.
local function TalentEntries(configID, node)
  local out = {}
  for _, entryID in ipairs(node.entryIDs or {}) do
    local okE, entry = pcall(C_Traits.GetEntryInfo, configID, entryID)
    local okD, def = false, nil
    if okE and type(entry) == "table" and entry.definitionID then
      okD, def = pcall(C_Traits.GetDefinitionInfo, entry.definitionID)
    elseif okE and type(entry) == "table" and entry.subTreeID and C_Traits.GetSubTreeInfo then
      -- the node where you pick your hero tree
      local okS, st = pcall(C_Traits.GetSubTreeInfo, configID, entry.subTreeID)
      okD, def = true, { overrideName = "hero tree " .. Str(okS and type(st) == "table" and st.name or entry.subTreeID) }
    end
    def = okD and type(def) == "table" and def or {}
    local id = def.spellID
    local name = (def.overrideName and def.overrideName ~= "" and def.overrideName)
      or (id and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or "?"
    local text = id and ("%s (%s)"):format(Str(name), Str(id)) or Str(name)
    local passive = id and C_Spell and C_Spell.IsSpellPassive and select(2, pcall(C_Spell.IsSpellPassive, id))
    if passive == true then text = text .. " passive" end
    if def.overriddenSpellID then
      local old = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(def.overriddenSpellID)
      text = text .. (" replaces %s (%s)"):format(Str(old or "?"), Str(def.overriddenSpellID))
    end
    out[#out + 1] = { id = entryID, name = Str(name), text = text, spellID = id }
  end
  return out
end

local function ListRetailTalents(add)
  if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo
      and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then
    add("this game has no C_ClassTalents / C_Traits, so no talents listed")
    return 0
  end
  local configID = C_ClassTalents.GetActiveConfigID()
  if not configID then add("no talent loadout to read (no specialization yet?)") return 0 end
  local cfg = C_Traits.GetConfigInfo(configID) or {}
  add(("loadout %s, trees %s"):format(Str(cfg.name), table.concat(cfg.treeIDs or {}, " ")))
  local heroActive
  if C_ClassTalents.GetActiveHeroTalentSpec then
    local okH, h = pcall(C_ClassTalents.GetActiveHeroTalentSpec)
    if okH then heroActive = h end
  end
  local groups, order = {}, {}
  local function group(name)
    if not groups[name] then groups[name] = {}; order[#order + 1] = name end
    return groups[name]
  end
  local count = 0
  for _, treeID in ipairs(cfg.treeIDs or {}) do
    -- the points a talent costs tell class talents (1st) from spec talents (2nd)
    local currency = {}
    if C_Traits.GetTreeCurrencyInfo then
      local okC, list = pcall(C_Traits.GetTreeCurrencyInfo, configID, treeID, false)
      for i, c in ipairs(okC and type(list) == "table" and list or {}) do
        if c.traitCurrencyID then currency[c.traitCurrencyID] = i end
      end
    end
    local nodes = {}
    for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
      local okN, n = pcall(C_Traits.GetNodeInfo, configID, nodeID)
      if okN and type(n) == "table" and n.ID and n.ID ~= 0 and n.entryIDs and #n.entryIDs > 0 then nodes[#nodes + 1] = n end
    end
    table.sort(nodes, function(a, b)
      if (a.posY or 0) ~= (b.posY or 0) then return (a.posY or 0) < (b.posY or 0) end
      return (a.posX or 0) < (b.posX or 0)
    end)
    for _, n in ipairs(nodes) do
      local where
      if n.isVisible == false then
        where = "Not in this specialization (another specialization's, or not available)"
      elseif n.subTreeID and n.subTreeID ~= 0 then
        local name = "hero tree " .. tostring(n.subTreeID)
        if C_Traits.GetSubTreeInfo then
          local okS, st = pcall(C_Traits.GetSubTreeInfo, configID, n.subTreeID)
          if okS and type(st) == "table" and st.name then name = st.name end
        end
        where = ("Hero talents: %s%s"):format(name, n.subTreeID == heroActive and " (yours)" or "")
      else
        local kind
        if C_Traits.GetNodeCost then
          local okK, cost = pcall(C_Traits.GetNodeCost, configID, n.ID)
          local c = okK and type(cost) == "table" and cost[1]
          kind = c and currency[c.ID]
        end
        where = kind == 1 and "Class talents" or kind == 2 and "Specialization talents" or "Talents"
      end
      local entries = TalentEntries(configID, n)
      local rank = n.activeRank or n.currentRank or n.ranksPurchased or 0
      local took = n.activeEntry and n.activeEntry.entryID
      local line
      if #entries > 1 then
        local names, chosen, seen, dup = {}, nil, {}, false
        for _, e in ipairs(entries) do
          if seen[e.name] then dup = true end
          seen[e.name] = true
        end
        for _, e in ipairs(entries) do
          names[#names + 1] = e.text
          if e.id == took and rank > 0 then
            -- both choices can share a name (Earthquake on the ground or on
            -- your target): then say which one by its ID
            chosen = (dup and e.spellID) and ("%s (%s)"):format(e.name, Str(e.spellID)) or e.name
          end
        end
        line = "choice: " .. table.concat(names, " OR ") .. (chosen and (" - took " .. chosen) or " - not taken")
      else
        line = entries[1].text .. (rank > 0 and (" - taken %s/%s"):format(Str(rank), Str(n.maxRanks or 1)) or " - not taken")
      end
      local g = group(where)
      g[#g + 1] = line
      count = count + 1
    end
  end
  table.sort(order, function(a, b)
    local function rank(x)
      if x:find("^Class") then return 1 elseif x:find("^Specialization") then return 2
      elseif x:find("^Talents") then return 3 elseif x:find("^Hero") then return 4 else return 5 end
    end
    if rank(a) ~= rank(b) then return rank(a) < rank(b) end
    return a < b
  end)
  for _, name in ipairs(order) do
    add("")
    add(("== %s (%d) =="):format(name, #groups[name]))
    for _, line in ipairs(groups[name]) do add(line) end
  end
  return count
end

function ns.ProbeSpells()
  local L = {}
  local function add(text) L[#L + 1] = text end
  local version, build = GetBuildInfo()
  local _, class = UnitClass("player")
  local specID, specName, role = ns.RetailSpec()
  add(("Tactara %s spellbook. Read only: nothing was cast or changed."):format(ns.VersionText()))
  add(("game %s (%s), %s, Interface %s, %s level %s%s"):format(tostring(version), tostring(build), ns.GAME,
    tostring(ns.INTERFACE), tostring(class), tostring(ns.PlayerLevel()),
    specID and (", specialization %s %s (%s)"):format(tostring(specName), tostring(specID), tostring(role)) or ""))
  local count = 0
  local okAll, err = pcall(function()
    if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemInfo) then
      add("this game has no C_SpellBook, so nothing to list")
      return
    end
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local T = Enum and Enum.SpellBookItemType or {}
    for li = 1, C_SpellBook.GetNumSpellBookSkillLines() or 0 do
      local line = C_SpellBook.GetSpellBookSkillLineInfo(li) or {}
      add("")
      add(("== %s%s%s =="):format(Str(line.name), line.specID and (" (spec " .. Str(line.specID) .. ")") or "",
        line.offSpecID and line.offSpecID ~= 0 and (" (other spec " .. Str(line.offSpecID) .. ")") or ""))
      local first = (line.itemIndexOffset or 0) + 1
      for i = first, first + (line.numSpellBookItems or 0) - 1 do
        local okI, info = pcall(C_SpellBook.GetSpellBookItemInfo, i, bank)
        if okI and type(info) == "table" then
          local marks = {}
          if info.isPassive then marks[#marks + 1] = "passive" end
          if info.isOffSpec then marks[#marks + 1] = "other spec" end
          if T.FutureSpell and info.itemType == T.FutureSpell then marks[#marks + 1] = "not learned yet" end
          if T.Flyout and info.itemType == T.Flyout then marks[#marks + 1] = "flyout" end
          add(("%s (%s)%s"):format(Str(info.name), Str(info.spellID or info.actionID),
            #marks > 0 and (" - " .. table.concat(marks, ", ")) or ""))
          count = count + 1
        end
      end
    end
  end)
  if not okAll then add("stopped by an error: " .. tostring(err)) end
  local talents = 0
  if ns.IS_RETAIL then
    add("")
    add("==== Talents: every one in your specialization's trees, taken or not ====")
    local okT, errT = pcall(function() talents = ListRetailTalents(add) end)
    if not okT then add("talents stopped by an error: " .. tostring(errT)) end
  end
  add("")
  add(("%d spells listed"):format(count) .. (ns.IS_RETAIL and (", %d talents"):format(talents) or ""))
  local text = table.concat(L, "\n")
  TactaraDB.spellDumps = TactaraDB.spellDumps or {}
  local key = ("%s | %s"):format(ns.Profiles.CharKey(), tostring(specName or class))
  TactaraDB.spellDumps[key] = { at = date and date("%Y-%m-%d %H:%M") or "?", text = text }
  local keys = {}
  for k in pairs(TactaraDB.spellDumps) do keys[#keys + 1] = k end
  if #keys > SPELL_DUMPS_KEPT then
    table.sort(keys, function(a, b) return (TactaraDB.spellDumps[a].at or "") < (TactaraDB.spellDumps[b].at or "") end)
    for i = 1, #keys - SPELL_DUMPS_KEPT do TactaraDB.spellDumps[keys[i]] = nil end
  end
  ns.ShowCopyText("Tactara spellbook", text)
  ns.Print(("spellbook: %d spells%s listed for %s. Copy the window (Ctrl+C), or send your SavedVariables file:"
    .. " it's saved there too."):format(count, ns.IS_RETAIL and (" and %d talents"):format(talents) or "",
    tostring(specName or class)))
end

---------------------------------------------------------------------------
-- /tac probe combat [seconds]
-- Read only: what the game lets an addon see during a fight, for writing
-- rotations: your power (Runic Power, Holy Power...), runes, and for every
-- spell of your class and specialization its cooldown, charges, whether
-- it's usable, whether it's lit up by a proc, and its count; then your
-- buffs and your debuffs on the target. "/tac probe combat 10" runs it 10
-- seconds later, so it can be typed before attacking a training dummy.
-- Saved per character and specialization (TactaraDB.combatDumps).
---------------------------------------------------------------------------

local COMBAT_DUMPS_KEPT = 40

local function Fields(t, keys)
  if IsHidden(t) then return "HIDDEN" end
  if type(t) ~= "table" then return Str(t) end
  local out = {}
  for _, k in ipairs(keys) do out[#out + 1] = k .. "=" .. Str(t[k]) end
  return table.concat(out, " ")
end

-- the learned, active spells of your class and specialization tabs
local function CombatSpells()
  local list = {}
  if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemInfo) then return list end
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
  local T = Enum and Enum.SpellBookItemType or {}
  for li = 2, C_SpellBook.GetNumSpellBookSkillLines() or 0 do   -- 1 is General
    local line = C_SpellBook.GetSpellBookSkillLineInfo(li) or {}
    if not (line.offSpecID and line.offSpecID ~= 0) then
      local first = (line.itemIndexOffset or 0) + 1
      for i = first, first + (line.numSpellBookItems or 0) - 1 do
        local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, i, bank)
        if ok and type(info) == "table" and not info.isPassive and not info.isOffSpec and info.spellID
            and not (T.FutureSpell and info.itemType == T.FutureSpell) and not (T.Flyout and info.itemType == T.Flyout) then
          list[#list + 1] = { name = info.name, id = info.spellID }
        end
      end
    end
  end
  return list
end

local function RunCombatProbe()
  local L = {}
  local function add(text) L[#L + 1] = text end
  local function try(label, fn)
    local ok, err = pcall(fn)
    if not ok then add(label .. ": error " .. tostring(err):gsub("^.-:%d+: ", ""):sub(1, 100)) end
  end
  local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
  local _, class = UnitClass("player")
  local specID, specName = ns.RetailSpec()
  local target = UnitName and UnitName("target")
  add(("Tactara %s combat probe. Read only: nothing was cast or changed."):format(ns.VersionText()))
  add(("%s, %s, %s level %s%s, target: %s"):format(inCombat and "IN COMBAT" or "out of combat", ns.GAME,
    tostring(class), tostring(ns.PlayerLevel()), specID and (", " .. tostring(specName) .. " " .. tostring(specID)) or "",
    IsHidden(target) and "HIDDEN" or tostring(target or "none")))
  if not inCombat then add("NOTE: out of combat, so everything may show. Run it during a fight (/tac probe combat 10, then attack).") end

  add("")
  add("== Power ==")
  try("power", function()
    local main = UnitPowerType and UnitPowerType("player")
    add("main power type: " .. Str(main))
    for name, idx in pairs(Enum and Enum.PowerType or {}) do
      if type(idx) == "number" and idx >= 0 then
        local okM, max = pcall(UnitPowerMax, "player", idx)
        local has = okM and (IsHidden(max) or (type(max) == "number" and max > 0))
        if has then
          local okV, v = pcall(UnitPower, "player", idx)
          add(("%s (%d): %s of %s"):format(name, idx, okV and Str(v) or "error", Str(max)))
        end
      end
    end
  end)
  if GetRuneCooldown then
    try("runes", function()
      local parts = {}
      for i = 1, 6 do
        local okR, start, duration, ready = pcall(GetRuneCooldown, i)
        parts[#parts + 1] = okR and ("%d:%s/%s/%s"):format(i, Str(ready), Str(start), Str(duration)) or (i .. ":error")
      end
      add("runes (ready/start/duration): " .. table.concat(parts, " "))
    end)
  end

  add("")
  add("== Spells: cooldown | charges | usable, no power | lit up | count ==")
  local spells = CombatSpells()
  local overlay = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
  for _, sp in ipairs(spells) do
    try(sp.name, function()
      local cd, ch, use, lit, count = "-", "-", "-", "-", "-"
      if C_Spell and C_Spell.GetSpellCooldown then
        local ok, v = pcall(C_Spell.GetSpellCooldown, sp.id)
        cd = ok and Fields(v, { "isActive", "isOnGCD", "startTime", "duration" }) or "error"
      end
      if C_Spell and C_Spell.GetSpellCharges then
        local ok, v = pcall(C_Spell.GetSpellCharges, sp.id)
        ch = ok and (v == nil and "none" or Fields(v, { "currentCharges", "maxCharges" })) or "error"
      end
      if C_Spell and C_Spell.IsSpellUsable then
        local ok, u, np = pcall(C_Spell.IsSpellUsable, sp.id)
        use = ok and (Str(u) .. ", " .. Str(np)) or "error"
      end
      if overlay then
        local ok, v = pcall(overlay, sp.id)
        lit = ok and Str(v) or "error"
      end
      if C_Spell and C_Spell.GetSpellCastCount then
        local ok, v = pcall(C_Spell.GetSpellCastCount, sp.id)
        count = ok and Str(v) or "error"
      end
      add(("%s (%s): %s | %s | %s | %s | %s"):format(Str(sp.name), Str(sp.id), cd, ch, use, lit, count))
    end)
  end
  if #spells == 0 then add("no spells found in the spellbook") end

  local function auras(unit, filter, title)
    add("")
    add(("== %s =="):format(title))
    try(title, function()
      if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then add("no C_UnitAuras.GetAuraDataByIndex") return end
      local n = 0
      for i = 1, 40 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
        if not ok then add(("aura %d: error %s"):format(i, tostring(a):gsub("^.-:%d+: ", ""):sub(1, 80))) break end
        if a == nil then break end
        if IsHidden(a) then add(("aura %d: HIDDEN"):format(i)) n = n + 1
        else
          n = n + 1
          add(("%s (%s) x%s, ends %s, lasts %s"):format(Str(a.name), Str(a.spellId), Str(a.applications),
            Str(a.expirationTime), Str(a.duration)))
        end
      end
      if n == 0 then add("none returned") end
    end)
  end
  auras("player", "HELPFUL", "Your buffs")
  if UnitExists and UnitExists("target") then auras("target", "HARMFUL|PLAYER", "Your debuffs on the target") end

  local text = table.concat(L, "\n")
  TactaraDB.combatDumps = TactaraDB.combatDumps or {}
  local key = ("%s | %s"):format(ns.Profiles.CharKey(), tostring(specName or class))
  TactaraDB.combatDumps[key] = { at = date and date("%Y-%m-%d %H:%M") or "?", text = text }
  local keys = {}
  for k in pairs(TactaraDB.combatDumps) do keys[#keys + 1] = k end
  if #keys > COMBAT_DUMPS_KEPT then
    table.sort(keys, function(a, b) return (TactaraDB.combatDumps[a].at or "") < (TactaraDB.combatDumps[b].at or "") end)
    for i = 1, #keys - COMBAT_DUMPS_KEPT do TactaraDB.combatDumps[keys[i]] = nil end
  end
  ns.ShowCopyText("Tactara combat probe", text)
  ns.Print(("combat probe: %d spells checked%s. Saved for %s; send your SavedVariables file or copy the window.")
    :format(#spells, inCombat and "" or " (out of combat: run it during a fight)", tostring(specName or class)))
end

function ns.ProbeCombat(arg)
  local delay = tonumber(arg and arg:match("(%d+)"))
  if delay and delay > 0 and C_Timer and C_Timer.After then
    delay = math.min(delay, 60)
    ns.Print(("combat probe in %d seconds: start the fight now."):format(delay))
    C_Timer.After(delay, RunCombatProbe)
  else
    RunCombatProbe()
  end
end

---------------------------------------------------------------------------
-- /tac probe auras [seconds]
-- Read only. The game hides buffs and debuffs from addons during a fight,
-- and your diseases keep you in combat until they're gone, so a probe after
-- the fight finds nothing left. This one watches instead: for 90 seconds
-- (or the number given) it tries to read your buffs and your debuffs on the
-- target every time they change, when combat starts and the moment it ends,
-- and keeps every one it manages to read (name, ID, stacks, length, and
-- whether that was in combat). Then it shows the list. Type it again to
-- stop early. Saved per character and specialization (TactaraDB.auraDumps).
---------------------------------------------------------------------------

local AURA_DUMPS_KEPT = 40
local auraWatch, auraFrame

local function AuraInCombat()
  return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player")) or false
end

local function ReadAuras(unit, why)
  local w = auraWatch
  if not (w and w.on and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
  local now = GetTime()
  if why == "UNIT_AURA" and (w.last[unit] or 0) > now - 0.2 then return end   -- a few reads a second at most
  w.last[unit] = now
  if unit == "target" and not (UnitExists and UnitExists("target")) then return end
  local filter = unit == "player" and "HELPFUL" or "HARMFUL|PLAYER"
  local combat = AuraInCombat()
  w.reads = w.reads + 1
  local got, refused = {}, 0
  for i = 1, 40 do
    local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
    if not ok then
      refused = refused + 1
      w.errorText = w.errorText or tostring(a):gsub("^.-:%d+: ", ""):gsub("%s+", " "):sub(1, 120)
    elseif a == nil then
      break
    elseif IsHidden(a) or IsHidden(a.name) then
      w.hidden = w.hidden + 1
    else
      got[#got + 1] = a
    end
  end
  w.errors = w.errors + refused
  for _, a in ipairs(got) do
    local name = tostring(a.name)
    local key = unit .. "|" .. name
    local e = w.seen[key]
    if not e then
      e = { unit = unit, name = name, id = Str(a.spellId), stacks = 0, combat = false, calm = false, first = why }
      w.seen[key] = e
      w.order[#w.order + 1] = key
    end
    local okS, n = pcall(function() return (not IsHidden(a.applications)) and (tonumber(a.applications) or 0) or nil end)
    if okS and n and n > e.stacks then e.stacks = n end
    local okD, d = pcall(function() return (not IsHidden(a.duration)) and tonumber(a.duration) or nil end)
    if okD and d then e.duration = d end
    if combat then e.combat = true else e.calm = true end
    -- read while the game refused the others: it shows this one mid-fight
    if refused > 0 then
      e.midFight = true
      if IsHidden(a.applications) then e.midStacksHidden = true end
      local okM, m = pcall(function() return (not IsHidden(a.applications)) and tonumber(a.applications) or nil end)
      if okM and m then e.midStacks = math.max(e.midStacks or 0, m) end
      if IsHidden(a.expirationTime) then e.midTimeHidden = true else e.midTime = true end
    end
  end
end

local function FinishAuraWatch()
  local w = auraWatch
  if not (w and w.on) then return end
  w.on = false
  if auraFrame then auraFrame:UnregisterAllEvents() end
  local _, class = UnitClass("player")
  local specID, specName = ns.RetailSpec()
  local L = {}
  local function add(text) L[#L + 1] = text end
  add(("Tactara %s aura probe. Read only: nothing was cast or changed."):format(ns.VersionText()))
  add(("%s, %s level %s%s, watched %d seconds"):format(ns.GAME, tostring(class), tostring(ns.PlayerLevel()),
    specID and (", " .. tostring(specName) .. " " .. tostring(specID)) or "", math.floor(GetTime() - w.started + 0.5)))
  add(("%d reads, %d auras hidden, %d refused%s"):format(w.reads, w.hidden, w.errors,
    w.errorText and (" (" .. w.errorText .. ")") or ""))
  for _, unit in ipairs({ "player", "target" }) do
    add("")
    add(unit == "player" and "== On you ==" or "== Yours on the target ==")
    local n = 0
    for _, key in ipairs(w.order) do
      local e = w.seen[key]
      if e.unit == unit then
        n = n + 1
        local when = (e.combat and e.calm) and "in and out of combat" or e.combat and "in combat" or "out of combat"
        local mid = ""
        if e.midFight then
          mid = ("; SHOWN MID-FIGHT (stacks %s, time left %s)"):format(
            e.midStacksHidden and "hidden" or (e.midStacks and tostring(e.midStacks) or "?"),
            e.midTimeHidden and (e.midTime and "sometimes hidden" or "hidden") or "shown")
        end
        add(("%s (%s)%s, lasts %s, read %s%s"):format(e.name, e.id, e.stacks > 0 and (" up to " .. e.stacks .. " stacks") or "",
          e.duration and (e.duration > 0 and (("%.1fs"):format(e.duration)) or "until cancelled") or "?", when, mid))
        w.ids = w.ids or {}
        w.ids[#w.ids + 1] = { unit = unit, name = e.name, id = tonumber(e.id), midFight = e.midFight or false }
      end
    end
    if n == 0 then add("none could be read") end
  end
  local text = table.concat(L, "\n")
  TactaraDB.auraDumps = TactaraDB.auraDumps or {}
  local key = ("%s | %s"):format(ns.Profiles.CharKey(), tostring(specName or class))
  TactaraDB.auraDumps[key] = { at = date and date("%Y-%m-%d %H:%M") or "?", text = text, auras = w.ids }
  local keys = {}
  for k in pairs(TactaraDB.auraDumps) do keys[#keys + 1] = k end
  if #keys > AURA_DUMPS_KEPT then
    table.sort(keys, function(a, b) return (TactaraDB.auraDumps[a].at or "") < (TactaraDB.auraDumps[b].at or "") end)
    for i = 1, #keys - AURA_DUMPS_KEPT do TactaraDB.auraDumps[keys[i]] = nil end
  end
  ns.ShowCopyText("Tactara aura probe", text)
  ns.Print(("aura probe done: %d buffs and debuffs read. Saved for %s."):format(#w.order, tostring(specName or class)))
end

function ns.ProbeAuras(arg)
  if auraWatch and auraWatch.on then FinishAuraWatch() return end
  local secs = math.min(math.max(tonumber(arg and arg:match("(%d+)")) or 90, 10), 600)
  auraWatch = { on = true, seen = {}, order = {}, last = {}, reads = 0, hidden = 0, errors = 0, started = GetTime() }
  if not auraFrame then
    auraFrame = CreateFrame("Frame")
    auraFrame:SetScript("OnEvent", function(_, event, unit)
      if event == "UNIT_AURA" then
        if unit == "player" or unit == "target" then ReadAuras(unit, event) end
      else
        ReadAuras("player", event)
        ReadAuras("target", event)
      end
    end)
  end
  for _, e in ipairs({ "UNIT_AURA", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED" }) do
    pcall(auraFrame.RegisterEvent, auraFrame, e)
  end
  ReadAuras("player", "start")
  ReadAuras("target", "start")
  local token = auraWatch
  if C_Timer and C_Timer.After then
    C_Timer.After(secs, function() if auraWatch == token then FinishAuraWatch() end end)
  end
  ns.Print(("aura probe: watching your buffs and debuffs for %d seconds. Fight the dummy, then stop and wait for"
    .. " combat to drop. Type /tac probe auras again to stop early."):format(secs))
end

---------------------------------------------------------------------------
-- /tac probe hotkeys [seconds]
-- Read only. Why a helper icon shows a key or not: for each spell the
-- helper shows right now, the action buttons Tactara matched to it, what
-- each button holds (spell, the spell it replaces or is replaced by), the
-- key text on the button, and the key bound to it. Then every button whose
-- spell is that one under another name (a proc's replacement). Run it
-- while an icon is missing its key; "/tac probe hotkeys 10" waits 10 seconds.
---------------------------------------------------------------------------

local function ProbeSpellName(id)
  if not id or IsHidden(id) then return Str(id) end
  local ok, n = pcall(function() return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) end)
  return ok and n and Str(n) or "?"
end

local function SlotInfo(slot)
  local parts = {}
  local ok, kind, id = pcall(GetActionInfo, slot)
  if not ok then return "GetActionInfo error" end
  parts[#parts + 1] = ("%s %s"):format(Str(kind), Str(id))
  if kind == "macro" and GetMacroSpell then
    local okM, mid = pcall(GetMacroSpell, id)
    parts[#parts + 1] = "macro spell " .. (okM and (Str(mid) .. " " .. ProbeSpellName(mid)) or "error")
    if okM then id = mid end
  end
  if type(id) == "number" and not IsHidden(id) then
    parts[#parts + 1] = "= " .. ProbeSpellName(id)
    if FindBaseSpellByID then
      local okB, base = pcall(FindBaseSpellByID, id)
      if okB and base and base ~= id then parts[#parts + 1] = ("base %s %s"):format(Str(base), ProbeSpellName(base)) end
    end
    if C_Spell and C_Spell.GetOverrideSpell then
      local okO, over = pcall(C_Spell.GetOverrideSpell, id)
      if okO and over and over ~= id then parts[#parts + 1] = ("now %s %s"):format(Str(over), ProbeSpellName(over)) end
    end
  end
  return table.concat(parts, ", ")
end

local function ButtonKeys(btn)
  local hk = btn.HotKey or (btn.GetName and btn:GetName() and _G[btn:GetName() .. "HotKey"])
  local text = "no HotKey"
  if hk and hk.GetText then
    local ok, t = pcall(hk.GetText, hk)
    text = ok and (IsHidden(t) and "HIDDEN" or ('"' .. tostring(t) .. '"')) or ("error " .. tostring(t))
    local okS, shown = pcall(hk.IsShown, hk)
    text = text .. (okS and (shown and " shown" or " not shown") or "")
  end
  local cmd = btn.commandName or (btn.config and btn.config.keyBoundTarget)
  local bound = "-"
  if cmd and GetBindingKey then
    local ok, k1, k2 = pcall(GetBindingKey, cmd)
    bound = ok and (Str(k1) .. (k2 and (" / " .. Str(k2)) or "")) or "error"
  end
  return ("key text %s, binding %s = %s"):format(text, Str(cmd), bound)
end

-- One helper icon: the buttons matched by name, the same after building
-- the spell-to-button map again, and buttons holding the spell under
-- another name (an override like Annihilation for Chaos Strike).
local function KeyIconSection(add, s)
  local buttons, slotOf = ns.AllActionButtons()
  do
    local okK, key = pcall(ns.HelperHotkey, s.spell)
    add(("== %s: %s, key on the icon %s (looked up now: %s) =="):format(s.where, Str(s.spell),
      s.key and ('"' .. Str(s.key) .. '"') or "none", okK and ('"' .. Str(key) .. '"') or "error"))
    if ns.ButtonMapState and GetTime then
      local builtAt, by, dirty = ns.ButtonMapState()
      add(("button map built %s ago, last marked out of date by %s%s"):format(
        builtAt and ("%.1fs"):format(GetTime() - builtAt) or "never", Str(by), dirty and " (out of date now)" or ""))
    end
    local cached = {}
    for _, b in ipairs((ns.ButtonsForSpell(s.spell))) do cached[#cached + 1] = b end
    if ns.RebuildButtonMap then
      pcall(ns.RebuildButtonMap)
      local fresh = ns.ButtonsForSpell(s.spell)
      local okF, keyF = pcall(ns.HelperHotkey, s.spell)
      add(("after building the map again: %d button(s) matched (before: %d), key %s"):format(#fresh, #cached,
        okF and ('"' .. Str(keyF) .. '"') or "error"))
    end
  end
  do
    local matched = ns.ButtonsForSpell(s.spell)
    if #matched == 0 then add("no button matched by name") end
    for _, btn in ipairs(matched) do
      local name = btn.GetName and btn:GetName() or "?"
      local okV, vis = pcall(btn.IsVisible, btn)
      add(("matched %s%s, slot %s: %s; %s"):format(name, (okV and vis) and "" or " (hidden)", Str(slotOf(btn)),
        SlotInfo(slotOf(btn)), ButtonKeys(btn)))
    end
    -- buttons holding this spell under another name
    local id = ns.Locale and ns.Locale.IdFor and ns.Locale.IdFor(ns.Locale.English(s.spell))
    if C_Spell and C_Spell.GetSpellInfo then
      local okI, info = pcall(C_Spell.GetSpellInfo, s.spell)
      if okI and type(info) == "table" and not IsHidden(info.spellID) then id = info.spellID end
    end
    add(("%s is spell %s"):format(Str(s.spell), Str(id)))
    for _, btn in ipairs(buttons) do
      local slot = slotOf(btn)
      if slot then
        local okA, kind, aid = pcall(GetActionInfo, slot)
        if okA and kind == "spell" and type(aid) == "number" and not IsHidden(aid) and id then
          local related = aid == id
          if not related and FindBaseSpellByID then
            local okB, base = pcall(FindBaseSpellByID, aid)
            related = okB and base == id
            local okB2, base2 = pcall(FindBaseSpellByID, id)
            related = related or (okB2 and base2 == aid)
          end
          if not related and C_Spell and C_Spell.GetOverrideSpell then
            local okO, over = pcall(C_Spell.GetOverrideSpell, aid)
            related = okO and over == id
          end
          if related then
            local isMatched = false
            for _, m in ipairs(matched) do if m == btn then isMatched = true end end
            if not isMatched then
              add(("NOT matched but related: %s, slot %s: %s; %s"):format(btn:GetName() or "?", Str(slot), SlotInfo(slot), ButtonKeys(btn)))
            end
          end
        end
      end
    end
  end
end

local function RunKeyProbe()
  local L = {}
  local function add(text) L[#L + 1] = text end
  local inCombat = (InCombatLockdown and InCombatLockdown()) or false
  add(("Tactara %s hotkey probe. Read only: nothing was cast or changed."):format(ns.VersionText()))
  add(("%s, %s"):format(inCombat and "IN COMBAT" or "out of combat", ns.GAME))
  local shown = ns.HelperShownSpells and ns.HelperShownSpells() or {}
  if #shown == 0 then add("the helper isn't showing any icons right now") end
  local buttons = ns.AllActionButtons()
  add(("%d action buttons found"):format(#buttons))
  for _, s in ipairs(shown) do
    add("")
    KeyIconSection(add, s)
  end
  local text = table.concat(L, "\n")
  TactaraDB.hotkeyDumps = TactaraDB.hotkeyDumps or {}
  TactaraDB.hotkeyDumps[ns.Profiles.CharKey()] = { at = date and date("%Y-%m-%d %H:%M") or "?", text = text }
  ns.ShowCopyText("Tactara hotkey probe", text)
  ns.Print("hotkey probe: saved. Send your SavedVariables file or copy the window.")
end

---------------------------------------------------------------------------
-- /tac probe hotkeys watch: watches the helper for a while and writes down
-- each time an icon's key goes missing (and the first time it's there for
-- that spell), with the bar events of the seconds before. Read only.
---------------------------------------------------------------------------

local KEY_WATCH_EVENTS = { "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
  "UPDATE_OVERRIDE_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM", "ACTIONBAR_UPDATE_STATE", "SPELL_UPDATE_ICON",
  "SPELLS_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }
local KEY_WATCH_MAX = 8        -- moments with a key missing
local KEY_WATCH_MAX_THERE = 4  -- moments with the key there, to compare
local keyWatch, keyWatchFrame

local function FinishKeyWatch()
  local w = keyWatch
  if not (w and w.on) then return end
  w.on = false
  if w.ticker then w.ticker:Cancel() end
  if keyWatchFrame then keyWatchFrame:UnregisterAllEvents() end
  local _, class = UnitClass("player")
  local specID, specName = ns.RetailSpec()
  local L = {}
  local function add(text) L[#L + 1] = text end
  add(("Tactara %s hotkey watch. Read only: nothing was cast or changed."):format(ns.VersionText()))
  add(("%s, %s%s, watched %d seconds, %d moment(s) written down (%d with a key missing)"):format(ns.GAME,
    tostring(class), specID and (" " .. tostring(specName)) or "", math.floor(GetTime() - w.started + 0.5),
    #w.shots, w.missingShots))
  local spells = {}
  for spell, n in pairs(w.missing) do spells[#spells + 1] = ("%s %d"):format(spell, n) end
  table.sort(spells)
  add("checks with the key missing, by spell: " .. (#spells > 0 and table.concat(spells, ", ") or "none"))
  for _, shot in ipairs(w.shots) do
    add("")
    for _, l in ipairs(shot) do add(l) end
  end
  local text = table.concat(L, "\n")
  TactaraDB.hotkeyDumps = TactaraDB.hotkeyDumps or {}
  TactaraDB.hotkeyDumps[ns.Profiles.CharKey() .. " | watch"] = { at = date and date("%Y-%m-%d %H:%M") or "?", text = text }
  ns.Print(("hotkey watch done: %d moment(s) saved. Send your SavedVariables file or copy the window."):format(#w.shots))
  local function show() ns.ShowCopyText("Tactara hotkey watch", text) end
  if InCombatLockdown and InCombatLockdown() then
    w.showAfterCombat = show   -- don't pop a window up mid-fight
  else
    show()
  end
end

local function KeyWatchTick()
  local w = keyWatch
  if not (w and w.on) then return end
  local now = GetTime()
  local inCombat = (InCombatLockdown and InCombatLockdown()) or false
  for _, s in ipairs(ns.HelperShownSpells and ns.HelperShownSpells() or {}) do
    local missing = not s.key or s.key == ""
    if missing then w.missing[s.spell] = (w.missing[s.spell] or 0) + 1 end
    local state = missing and "missing" or "there"
    local seenKey = s.spell .. "|" .. state
    -- a missing key is written down each time it goes missing again (up to
    -- its limit); a key that's there only once per spell (up to its own
    -- limit), to compare. Either limit only stops the writing: the watch
    -- keeps counting the missing checks until its time is up.
    local fresh
    if missing then
      fresh = w.lastState[s.spell] ~= "missing" and w.missingShots < KEY_WATCH_MAX
    else
      fresh = not w.seen[seenKey] and w.thereShots < KEY_WATCH_MAX_THERE
    end
    w.lastState[s.spell] = state
    if fresh then
      w.seen[seenKey] = true
      if missing then w.missingShots = w.missingShots + 1 else w.thereShots = w.thereShots + 1 end
      local shot = {}
      local function add(text) shot[#shot + 1] = text end
      add(("-- %.1fs, %s, key %s --"):format(now - w.started, inCombat and "in combat" or "out of combat", state))
      local recent = {}
      for i = #w.events, 1, -1 do
        local e = w.events[i]
        if now - e.t > 3 then break end
        table.insert(recent, 1, ("%s%s %.1fs ago"):format(e.name, e.arg and (" " .. e.arg) or "", now - e.t))
      end
      add("bar events in the 3 seconds before: " .. (#recent > 0 and table.concat(recent, ", ") or "none"))
      local ok, err = pcall(KeyIconSection, add, s)
      if not ok then add("error: " .. tostring(err):gsub("^.-:%d+: ", ""):sub(1, 120)) end
      w.shots[#w.shots + 1] = shot
    end
  end
end

local function StartKeyWatch(secs)
  if keyWatch and keyWatch.on then FinishKeyWatch() return end
  keyWatch = { on = true, shots = {}, seen = {}, lastState = {}, missing = {}, events = {}, started = GetTime(),
    missingShots = 0, thereShots = 0 }
  if not keyWatchFrame then
    keyWatchFrame = CreateFrame("Frame")
    keyWatchFrame:SetScript("OnEvent", function(_, event, a1)
      local w = keyWatch
      if event == "PLAYER_REGEN_ENABLED" and w and w.showAfterCombat then
        local show = w.showAfterCombat
        w.showAfterCombat = nil
        show()
      end
      if not (w and w.on) then return end
      local arg = (event == "ACTIONBAR_SLOT_CHANGED" and type(a1) == "number" and not IsHidden(a1)) and ("slot " .. a1) or nil
      w.events[#w.events + 1] = { name = event, arg = arg, t = GetTime() }
      if #w.events > 200 then table.remove(w.events, 1) end
    end)
  end
  for _, e in ipairs(KEY_WATCH_EVENTS) do pcall(keyWatchFrame.RegisterEvent, keyWatchFrame, e) end
  if C_Timer and C_Timer.NewTicker then
    keyWatch.ticker = C_Timer.NewTicker(0.2, KeyWatchTick)
  end
  local token = keyWatch
  if C_Timer and C_Timer.After then
    C_Timer.After(secs, function() if keyWatch == token then FinishKeyWatch() end end)
  end
  ns.Print(("hotkey watch: watching the helper's keys for %d seconds. Fight as usual (Metamorphosis, procs);"
    .. " it writes down each time a key goes missing. Type /tac probe hotkeys watch again to stop early."):format(secs))
end

function ns.ProbeKeys(arg)
  if arg and arg:find("watch") then
    StartKeyWatch(math.min(math.max(tonumber(arg:match("(%d+)")) or 120, 10), 600))
    return
  end
  local delay = tonumber(arg and arg:match("(%d+)"))
  if delay and delay > 0 and C_Timer and C_Timer.After then
    delay = math.min(delay, 60)
    ns.Print(("hotkey probe in %d seconds."):format(delay))
    C_Timer.After(delay, RunKeyProbe)
  else
    RunKeyProbe()
  end
end

---------------------------------------------------------------------------
-- /tac probe reminders
-- Read only: what the trainer and before-the-pull reminders can see
-- (spells not learned yet and their levels, weapon enchants, poison and
-- imbue spells, pet). Nothing is cast or changed.
---------------------------------------------------------------------------

local REMINDER_FUNCTIONS = {
  "C_SpellBook.GetNumSpellBookSkillLines", "C_SpellBook.GetSpellBookSkillLineInfo",
  "C_SpellBook.GetSpellBookItemInfo", "C_SpellBook.GetSpellBookItemLevelLearned",
  "C_Spell.GetSpellLevelLearned", "GetSpellLevelLearned", "GetSpellAvailableLevel",
  "GetNumSpellTabs", "GetSpellTabInfo", "GetSpellBookItemInfo",
  "GetWeaponEnchantInfo", "GetInventoryItemID", "C_Item.GetItemInfoInstant",
  "C_Spell.GetSpellPowerCost", "C_UnitAuras.GetAuraDataBySpellName",
  "C_Item.GetItemCount", "GetItemCount", "C_Item.GetItemNameByID", "C_Container.GetContainerNumSlots",
  "C_Container.GetContainerItemInfo", "IsPlayerSpell", "GetMerchantItemID", "C_MerchantFrame.GetItemInfo", "PlaySound",
}

function ns.ProbeReminders()
  local L = {}
  local function add(text) L[#L + 1] = text end
  local function try(label, fn)
    local ok, err = pcall(fn)
    if not ok then add(label .. ": error " .. tostring(err):gsub("^.-:%d+: ", ""):sub(1, 100)) end
  end
  local R = ns.Reminders
  local version, build = GetBuildInfo()
  local _, class = UnitClass("player")
  add(("Tactara %s reminders probe. Read only: nothing was cast or changed."):format(ns.VersionText()))
  add(("game %s (%s), %s level %s, rotation: %s"):format(tostring(version), tostring(build), tostring(class),
    tostring(UnitLevel("player")), tostring(ns.activeName)))
  local have, missing = {}, {}
  for _, path in ipairs(REMINDER_FUNCTIONS) do
    if Has(path) then have[#have + 1] = path else missing[#missing + 1] = path end
  end
  add("functions: " .. table.concat(have, ", "))
  add("not there: " .. (#missing > 0 and table.concat(missing, ", ") or "none"))

  add("")
  add("== Spells not learned yet (spellbook) ==")
  try("spellbook", function()
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
      for li = 1, C_SpellBook.GetNumSpellBookSkillLines() or 0 do
        local line = C_SpellBook.GetSpellBookSkillLineInfo(li) or {}
        add(("line %d: %s, %s items, offspec %s, hidden %s"):format(li, Str(line.name), Str(line.numSpellBookItems),
          Str(line.offSpecID), Str(line.shouldHide)))
      end
    end
    local future = R.FutureSpells()
    add(("%d not learned yet:"):format(#future))
    for i, s in ipairs(future) do
      if i > 60 then add("...") break end
      add(("  %s (id %s) level %s, %s"):format(s.name, Str(s.id), Str(s.level), Str(s.line)))
    end
    local waiting = R.TrainerSpells()
    local names = {}
    for _, s in ipairs(waiting) do names[#names + 1] = s.name .. (s.inRotation and "*" or "") end
    add(("waiting at the trainer now (%d, * = in your rotation): %s"):format(#waiting,
      #names > 0 and table.concat(names, ", ") or "none"))
  end)
  try("rotation", function()
    local _, notYet = ns.RotationSpells()
    add("rotation spells not learned yet: " .. (#notYet > 0 and table.concat(notYet, ", ") or "none"))
  end)

  add("")
  add("== Before the pull ==")
  try("weapons", function()
    add("GetWeaponEnchantInfo: " .. (GetWeaponEnchantInfo and Fmt(GetWeaponEnchantInfo()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or "not there"))
    for _, slot in ipairs({ 16, 17 }) do
      local id = GetInventoryItemID and GetInventoryItemID("player", slot)
      local equipLoc = id and C_Item and C_Item.GetItemInfoInstant and select(4, C_Item.GetItemInfoInstant(id))
      add(("slot %d: item %s, %s"):format(slot, Str(id), Str(equipLoc)))
    end
  end)
  try("coats", function()
    for _, list in ipairs({ R.POISONS, R.IMBUES }) do
      for _, s in ipairs(list) do
        if ns.IsKnown(s) then
          local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", s, "HELPFUL")
          add(("known: %s, buff on you: %s"):format(s, ok and (aura and "yes" or "no") or "HIDDEN"))
        end
      end
    end
  end)
  try("pet", function()
    add(("pet: exists %s, dead %s"):format(Str(UnitExists("pet")), Str(UnitIsDead("pet"))))
  end)
  try("list", function()
    local list = R.PrePullList()
    local t = {}
    for _, x in ipairs(list) do t[#t + 1] = x.text .. " [" .. tostring(x.spell) .. "]" end
    add("missing now: " .. (#t > 0 and table.concat(t, ", ") or "nothing"))
    local comp = ns.HelperComp and ns.HelperComp()
    local prep = {}
    for _, e in ipairs(comp and comp.priority or {}) do
      local kinds = {}
      for _, c in ipairs(e.live) do kinds[#kinds + 1] = c.kind end
      if #kinds > 0 then prep[#prep + 1] = e.spell .. " @" .. table.concat(kinds, "/") end
    end
    add("rotation lines with checks: " .. (#prep > 0 and table.concat(prep, ", ") or "none"))
  end)
  try("after the fight", function()
    local t = {}
    for _, x in ipairs(R.AfterFightList()) do t[#t + 1] = x.text end
    add("after the fight right now: " .. (#t > 0 and table.concat(t, ", ") or "nothing"))
  end)

  try("stance bar", function()
    if not (GetNumShapeshiftForms and GetShapeshiftFormInfo) then return add("stance bar: functions missing") end
    local n = GetNumShapeshiftForms()
    local t = {}
    for i = 1, (tonumber(n) or 0) do
      local _, active, castable, spellID = GetShapeshiftFormInfo(i)
      local name = spellID and ns.Locale.NameOf(spellID) or "?"
      t[#t + 1] = ("%s #%s%s%s"):format(name, Str(spellID), active and " (on)" or "", castable == false and " (can't cast)" or "")
    end
    add(("stance bar (%s): %s"):format(Str(n), #t > 0 and table.concat(t, ", ") or "empty"))
    add(("the game has shown Tactara one of your buffs this session: %s; C_Secrets there: %s")
      :format(Str(ns.auraLookupsWork), Str(C_Secrets and C_Secrets.ShouldSpellAuraBeSecret and true)))
    local comp = ns.compiled and ns.compiled.main
    local checked = {}
    for _, e in ipairs(comp and comp.priority or {}) do
      for _, c in ipairs(e.live or {}) do
        if c.kind == "missing" and not checked[c.arg] then
          checked[c.arg] = true
          local left, full = ns.BuffTimeLeft(c.arg)
          add(("@missing %s: stance bar says %s, buff check says %s, time left %s of %s (low under %s), game's \"not there\" trusted: %s")
            :format(c.arg, Str(ns.FormActive(c.arg)), Str(ns.CheckLive(c)), Str(left and math.floor(left)),
              Str(full and math.floor(full)), Str(ns.BuffLowAt(full)), Str(ns.AuraReadable(c.arg))))
        end
      end
    end
  end)

  add("")
  add("== Supplies ==")
  try("ammo", function()
    for _, slot in ipairs({ 18, 16, 0 }) do
      local id = GetInventoryItemID and GetInventoryItemID("player", slot)
      local classID, subID
      if id and C_Item and C_Item.GetItemInfoInstant then
        classID, subID = select(6, C_Item.GetItemInfoInstant(id))
      end
      add(("slot %d: item %s, class %s/%s"):format(slot, Str(id), Str(classID), Str(subID)))
    end
    local kind = R.AmmoKind()
    add(("ammo kind: %s, shots counted: %s"):format(Str(kind), Str(kind and R.AmmoCount(kind))))
  end)
  try("items", function()
    local ids = {}
    for id in pairs(R.ITEM_NAMES) do ids[#ids + 1] = id end
    table.sort(ids)
    local t = {}
    for _, id in ipairs(ids) do
      local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
      local n = fn and fn(id)
      if n and n > 0 then t[#t + 1] = R.ItemName(id) .. " " .. tostring(n) end
    end
    add("in your bags: " .. (#t > 0 and table.concat(t, ", ") or "none of the reagents Tactara knows"))
  end)
  try("spells", function()
    local t = {}
    for _, r in ipairs(R.REAGENTS) do
      if ns.IsKnown(ns.Locale.Spell(r.spell)) then t[#t + 1] = r.spell .. (r.always and " (always)" or "") end
    end
    add("reagent spells you know: " .. (#t > 0 and table.concat(t, ", ") or "none"))
  end)
  try("supplies", function()
    local t = {}
    for _, x in ipairs(R.SupplyList()) do t[#t + 1] = x.text .. " [" .. x.key .. "]" end
    add(("running low now (%s): %s"):format(R.SupplyMode(), #t > 0 and table.concat(t, ", ") or "nothing"))
  end)

  local text = table.concat(L, "\n")
  ns.ShowCopyText("Tactara reminders probe", text)
  ns.Print("Reminders probe done. Copy the text in the window (Ctrl+C) and paste it to whoever asked for it. Nothing was changed.")
  return text
end

---------------------------------------------------------------------------
-- /tac probe locale
-- Read only: checks Tactara's spell ID table (SpellIDs.lua, used on games
-- in other languages) against the game. Best run on an English game: every
-- ID should come back with the same English name. Also lists the spells
-- your class's rotations use that have no ID yet, with the ID from your
-- spellbook when the game knows it.
---------------------------------------------------------------------------

function ns.ProbeLocale()
  local L = {}
  local function add(text) L[#L + 1] = text end
  local Loc = ns.Locale
  local version, build = GetBuildInfo()
  local _, class = UnitClass("player")
  add(("Tactara %s language probe. Read only: nothing was changed."):format(ns.VersionText()))
  add(("game %s (%s), language %s, %s"):format(tostring(version), tostring(build), tostring(Loc.locale), tostring(class)))

  local total, same, different, unknown = 0, 0, {}, {}
  for _, section in ipairs({ { "spells", ns.SPELL_IDS }, { "talents", ns.TALENT_IDS } }) do
    for cls, tbl in pairs(section[2] or {}) do
      for name, id in pairs(tbl) do
        total = total + 1
        local n = Loc.NameOf(id)
        if not n then
          unknown[#unknown + 1] = ("%s %s = %d"):format(cls, name, id)
        elseif n == name then
          same = same + 1
        else
          different[#different + 1] = ("%s %s = %d (game: %s)"):format(cls, name, id, n)
        end
      end
    end
  end
  table.sort(different); table.sort(unknown)
  add(("%d IDs checked: %d match, %d named differently, %d unknown to the game"):format(total, same, #different, #unknown))
  if Loc.english then
    add("named differently (on an English game these are wrong or renamed):")
  else
    add("named differently (normal on a game in another language):")
  end
  for i, t in ipairs(different) do if i > 80 then add("  ...") break end add("  " .. t) end
  add("unknown to the game:")
  for i, t in ipairs(unknown) do if i > 80 then add("  ...") break end add("  " .. t) end

  -- this class's rotation spells with no ID
  local wanted, seen = {}, {}
  local function want(n) if n and n ~= "" and not seen[n] then seen[n] = true; wanted[#wanted + 1] = n end end
  local NAMES = { ["if"] = true, ["unless"] = true, ["ifmissing"] = true, ["missing"] = true, ["nodebuff"] = true }
  for _, r in ipairs(ns.ListRotations(class) or {}) do
    local text = ns.GetRotationText(r.name)
    local rot = text and ns.Parse(text)
    if rot then
      want(rot.meta.detect)
      for t in (rot.meta.prefer or ""):gmatch("[^,]+") do want(ns.trim(t)) end
      local function line(l)
        for _, s in ipairs(l.spells or {}) do want(s) end
        for _, c in ipairs(l.conds or {}) do if NAMES[c.kind] then want(c.arg) end end
      end
      for key, list in pairs(rot.sections) do
        for _, item in ipairs(list) do
          if item.lines then for _, l in ipairs(item.lines) do line(l) end else line(item) end
        end
      end
    end
  end
  table.sort(wanted)
  local future = {}
  if ns.Reminders and ns.Reminders.FutureSpells then
    for _, s in ipairs(ns.Reminders.FutureSpells()) do future[s.name] = s.id end
  end
  local missing = {}
  for _, n in ipairs(wanted) do
    if not Loc.IdFor(n, class) then
      local found
      if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, n)
        if ok and type(info) == "table" then found = info.spellID end
      end
      found = found or future[n]
      missing[#missing + 1] = n .. (found and (" (your spellbook: " .. found .. ")") or "")
    end
  end
  add(("%s rotation spells with no ID: %s"):format(tostring(class), #missing > 0 and table.concat(missing, ", ") or "none"))

  local text = table.concat(L, "\n")
  ns.ShowCopyText("Tactara language probe", text)
  ns.Print("Language probe done. Copy the text in the window (Ctrl+C) and paste it to whoever asked for it. Nothing was changed.")
  return text
end

---------------------------------------------------------------------------
-- /tac probe taint
-- Read only: looks through the game's own tables for values that addon code
-- has tainted and lists each one with the addon the game blames. A taint
-- error inside Blizzard code (such as "execution tainted by 'Tactara'" on
-- nameplates) means that code read one of these. A /reload clears taint, so
-- run it when the error shows, before reloading. It works in small slices
-- over a few seconds so the game doesn't stutter.
---------------------------------------------------------------------------

-- Looked through in depth first: what nameplate code reads, and the shared
-- registries Blizzard code fills in when an addon calls it.
local TAINT_ROOTS = {
  "CVarCallbackRegistry", "NamePlateDriverFrame", "NamePlateConstants", "AuraUtil", "TableUtil", "PixelUtil",
  "EventRegistry", "SettingsPanel", "Settings", "GameTooltip", "UIErrorsFrame", "AddonCompartmentFrame",
}
local TAINT_ROOT_DEPTH, TAINT_GLOBAL_DEPTH = 6, 3
-- Every value Tactara tainted is kept (up to TAINT_MAX_HITS); other addons
-- are only counted, with a few examples each, so a big addon can't crowd
-- Tactara's out of the report.
local TAINT_MAX_CHECKS, TAINT_MAX_HITS, TAINT_EXAMPLES = 8000000, 5000, 8

-- Tactara's own names, and the Blizzard lists every addon adds itself to
-- (Escape-to-close windows, popups, slash commands, key binding labels).
local TAINT_EXPECTED = {
  "^Tactara", "^TACTARA", "^SLASH_TACTARA", "^BINDING_HEADER_TACTARA", "^BINDING_NAME_CLICK Tactara",
  "^UISpecialFrames%[", "^StaticPopupDialogs%.TACTARA_", "^SlashCmdList%.TACTARA", "^hash_SlashCmdList",
  "^AddonCompartmentFrame",
}

-- Only the game's own check: this runs for every value looked at.
local function SecretKey(k)
  local f = issecretvalue
  return f ~= nil and f(k) == true
end

local function TaintKey(k)
  if SecretKey(k) then return "[hidden]" end
  local t = type(k)
  if t == "string" then
    if k:match("^[%a_][%w_]*$") then return "." .. k end
    return ('["%s"]'):format(k)
  elseif t == "number" then
    return "[" .. tostring(k) .. "]"
  end
  return "[" .. t .. "]"
end

-- Returns a job; call job.Step(ms) until job.done. job.hits lists every
-- value Tactara tainted as { path = "A.b.c", by = "Tactara" };
-- job.others[addon] = { count = n, examples = { paths } } for other addons.
function ns.TaintScan(opts)
  opts = opts or {}
  local job = { done = false, checked = 0, tables = 0, unreadable = 0, unchecked = 0, hits = {}, others = {},
    uncheckedTypes = {} }
  local isv = issecurevariable
  if type(isv) ~= "function" then job.done, job.missing = true, true; return job end
  local now = debugprofilestop
  local qT, qName, qParent, qDepth, qMax = {}, {}, {}, {}, {}
  local seen, tail, head = {}, 0, 0
  local cur, key

  local function push(t, name, parent, depth, maxDepth)
    if type(t) ~= "table" then return end
    local ok, was = pcall(function() local w = seen[t]; seen[t] = true; return w end)
    if not ok or was then return end
    tail = tail + 1
    qT[tail], qName[tail], qParent[tail], qDepth[tail], qMax[tail] = t, name, parent, depth, maxDepth
  end

  local function PathOf(i, k)
    local first = TaintKey(k)
    if qName[i] == "" and type(k) == "string" and not SecretKey(k) then first = k end
    local parts = { first }
    while i do
      if qName[i] ~= "" then table.insert(parts, 1, qName[i]) end
      i = qParent[i]
    end
    return (table.concat(parts):gsub("^%.", ""))
  end

  for _, name in ipairs(opts.roots or TAINT_ROOTS) do
    local t = _G[name]
    if type(t) == "table" then push(t, name, nil, 1, TAINT_ROOT_DEPTH) end
  end
  if C_NamePlate and C_NamePlate.GetNamePlates then
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if ok and type(plates) == "table" then
      for i, plate in ipairs(plates) do push(plate, "nameplate" .. i, nil, 1, TAINT_ROOT_DEPTH) end
    end
  end
  push(_G, "", nil, 0, opts.globalDepth or TAINT_GLOBAL_DEPTH)

  -- Look at up to `budget` milliseconds' worth (or `budget` thousand values
  -- where the game has no millisecond clock) of values.
  function job.Step(budget)
    if job.done then return end
    local start = now and now()
    local steps, limit = 0, (budget or 8) * 1000
    while true do
      steps = steps + 1
      if steps % 200 == 0 and ((start and now() - start >= (budget or 8)) or (not start and steps >= limit)) then
        return
      end
      if job.checked >= (opts.maxChecks or TAINT_MAX_CHECKS) then
        job.stoppedEarly, job.done = true, true
        qT, seen = nil, nil
        return
      end
      if not cur then
        head = head + 1
        if head > tail then
          job.done = true
          qT, seen = nil, nil
          return
        end
        cur, key = head, nil
        job.tables = job.tables + 1
      end
      local t = qT[cur]
      local ok, k, v = pcall(next, t, key)
      if not ok then
        job.unreadable = job.unreadable + 1   -- locked by the game, or a hidden key
        cur = nil
      elseif not SecretKey(k) and k == nil then
        cur = nil
      else
        key = k
        job.checked = job.checked + 1
        local okS, secure, by = pcall(isv, t, k)
        if not okS then
          job.unchecked = job.unchecked + 1
          local kt = SecretKey(k) and "hidden" or type(k)
          job.uncheckedTypes[kt] = (job.uncheckedTypes[kt] or 0) + 1
        elseif not secure then
          by = tostring(by or "?")
          if by == ADDON then
            if #job.hits < (opts.maxHits or TAINT_MAX_HITS) then
              job.hits[#job.hits + 1] = { path = PathOf(cur, k), by = by }
            else
              job.moreHits = (job.moreHits or 0) + 1
            end
          else
            local o = job.others[by]
            if not o then o = { count = 0, examples = {} }; job.others[by] = o end
            o.count = o.count + 1
            if #o.examples < TAINT_EXAMPLES then o.examples[#o.examples + 1] = PathOf(cur, k) end
          end
        elseif type(v) == "table" and qDepth[cur] < qMax[cur] then
          -- a value an addon put there is that addon's own: only look inside
          -- what the game set
          push(v, (qName[cur] == "" and type(k) == "string" and not SecretKey(k)) and k or TaintKey(k),
            cur, qDepth[cur] + 1, qMax[cur])
        end
      end
    end
  end
  return job
end

-- The report text for a finished scan.
function ns.TaintReport(job, seconds)
  local L = {}
  local function add(s) L[#L + 1] = s end
  local version, build = GetBuildInfo()
  add(("Tactara %s taint check. Read only: nothing was changed."):format(ns.VersionText()))
  local where = "open world"
  if GetInstanceInfo then
    local ok, name, kind = pcall(GetInstanceInfo)
    if ok and kind and kind ~= "none" then where = tostring(name) .. " (" .. tostring(kind) .. ")" end
  end
  add(("game %s (%s), %s, %s, in combat: %s"):format(tostring(version), tostring(build),
    date and date("%Y-%m-%d %H:%M:%S") or "?", where, (InCombatLockdown and InCombatLockdown()) and "yes" or "no"))
  if job.missing then
    add("This game doesn't let addons check taint (issecurevariable is missing).")
    return table.concat(L, "\n")
  end
  local kinds = {}
  for kt, n in pairs(job.uncheckedTypes or {}) do kinds[#kinds + 1] = ("%d %s keys"):format(n, kt) end
  table.sort(kinds)
  add(("looked at %d values in %d tables%s; %d locked to addons, %d values couldn't be checked%s%s")
    :format(job.checked, job.tables, seconds and (" in " .. ("%.1f"):format(seconds) .. "s") or "",
      job.unreadable, job.unchecked, #kinds > 0 and (" (" .. table.concat(kinds, ", ") .. ")") or "",
      job.stoppedEarly and " (stopped early: too many to look at)" or ""))
  local mine, expected, order = {}, {}, {}
  for _, h in ipairs(job.hits) do
    local isExpected = false
    for _, p in ipairs(TAINT_EXPECTED) do if h.path:find(p) then isExpected = true; break end end
    if isExpected then expected[#expected + 1] = h.path else mine[#mine + 1] = h.path end
  end
  for by in pairs(job.others or {}) do order[#order + 1] = by end
  table.sort(mine); table.sort(expected); table.sort(order)
  add("")
  add(("== Tainted by Tactara, not expected (%d): look here first =="):format(#mine))
  if #mine == 0 then add("none") end
  for _, p in ipairs(mine) do add(p) end
  add("")
  add(("== Tainted by Tactara, expected (%d): its own names, popups, Escape-to-close windows, slash command =="):format(#expected))
  for i, p in ipairs(expected) do
    if i > 15 then add(("... and %d more"):format(#expected - 15)); break end
    add(p)
  end
  add("")
  add(("== Tainted by other addons or macros (%d) =="):format(#order))
  for _, by in ipairs(order) do
    local o = job.others[by]
    table.sort(o.examples)
    add(("%s: %d"):format(by, o.count))
    for _, p in ipairs(o.examples) do add("   " .. p) end
    if o.count > #o.examples then add(("   ... and %d more"):format(o.count - #o.examples)) end
  end
  if job.moreHits then add(("(%d more tainted by Tactara not listed)"):format(job.moreHits)) end
  return table.concat(L, "\n"), #mine
end

local taintJob, taintFrame
function ns.ProbeTaint()
  if taintJob and not taintJob.done then
    ns.Print("The taint check is still running.")
    return
  end
  local job = ns.TaintScan()
  taintJob = job
  if job.done then
    local text = ns.TaintReport(job)
    ns.ShowCopyText("Tactara taint check", text)
    ns.Print("This game doesn't let addons check taint, so there's nothing to report.")
    return
  end
  ns.Print("Checking the game's tables for tainted values. This takes a few seconds; you can keep playing.")
  local started = GetTime and GetTime() or 0
  taintFrame = taintFrame or CreateFrame("Frame", "TactaraTaintCheck")
  taintFrame:SetScript("OnUpdate", function(self)
    local ok, err = pcall(job.Step, 8)
    if not ok then job.done, job.failed = true, err end
    if not job.done then return end
    self:SetScript("OnUpdate", nil)
    local okR, text, count = pcall(ns.TaintReport, job, (GetTime and GetTime() or 0) - started)
    if not okR then text, count = "Taint check failed: " .. tostring(text), nil end
    if job.failed then text = text .. "\nstopped by an error: " .. tostring(job.failed) end
    TactaraDB.taintCheck = { at = date and date("%Y-%m-%d %H:%M:%S") or "?", text = text }
    ns.ShowCopyText("Tactara taint check", text)
    if count and count > 0 then
      ns.Print(("Taint check done: |cffffd100%d value(s) in the game's tables tainted by Tactara, outside its own"
        .. " names.|r Copy the window (Ctrl+C) and send it over. It's also saved, so it survives a /reload."):format(count))
    else
      ns.Print("Taint check done: nothing unexpected is tainted by Tactara right now. The window has the details"
        .. " (Ctrl+C to copy); it's also saved, so it survives a /reload.")
    end
  end)
end

---------------------------------------------------------------------------
-- /tac probe key
-- Writes down one fight: each press of the rotation key, how its skills
-- looked to Tactara just before it, and what the game did with it (skills it
-- tried, casts, error messages). It answers two things only the real game
-- can: does a macro go on to its next /cast line when the one before isn't
-- ready, and which presses go to waste. Only listens, changes nothing.
---------------------------------------------------------------------------

local K = { max = 600 }
ns.KeyProbe = K

local STATE = { yes = "ready", power = "not enough Energy/Rage/Mana", no = "not usable", unknown = "can't tell" }

local function MacroSpells(text)
  local list, seen = {}, {}
  for line in (text or ""):gmatch("[^\n]+") do
    local cmd, rest = line:match("^/(%a+)%s*(.*)$")
    if cmd == "cast" or cmd == "castsequence" then
      rest = rest:gsub("%b[]", ""):gsub("reset=%S+", "")
      for s in rest:gmatch("[^,;]+") do
        s = s:match("^%s*(.-)%s*$")
        if s ~= "" and not seen[s] then seen[s] = true; list[#list + 1] = s end
      end
    end
  end
  return list
end

local function Note(text)
  if not K.on then return end
  if #K.log >= K.max then K.more = (K.more or 0) + 1 return end
  K.log[#K.log + 1] = ("%6.2f  %s"):format(GetTime() - K.start, text)
end

local function ProbeSpell(id)
  if ns.IsSecret(id) then return "(hidden)" end
  local ok, name = pcall(function() return C_Spell.GetSpellName(id) end)
  if not ok or ns.IsSecret(name) then return "(hidden)" end
  return tostring(name or id)
end

local function Accepted(down) return (down and true or false) == (ns.useKeyDown and true or false) end

-- before the press: how every skill the key could use looks right now
function K.Before(button, down)
  if not K.on or not Accepted(down) then return end
  K.pressing, K.state = true, {}
  local texts = {}
  for i = 1, button:GetAttribute("numSteps") or 0 do texts[#texts + 1] = button:GetAttribute("step" .. i) or "" end
  for _, s in ipairs(MacroSpells(table.concat(texts, "\n"))) do
    K.state[s] = ns.OnCooldown(s) and "on cooldown" or STATE[ns.UsableState(s)] or "can't tell"
  end
  K.press = { tried = {}, at = #K.log + 1 }
  Note("")                                     -- filled in below, once the macro it ran is known
end

function K.After(button, down)
  if not K.pressing then return end
  K.pressing = false
  local idx = button:GetAttribute("lastIdx")
  local text = button:GetAttribute("macrotext") or ""
  local list, parts = MacroSpells(text), {}
  for _, s in ipairs(list) do parts[#parts + 1] = s .. " " .. (K.state[s] or "?") end
  local cp = ns.ComboPoints and ns.ComboPoints()
  if ns.IsSecret(cp) then cp = nil end
  local which = "step " .. tostring(idx)
  if ns.IsAoEButton(button) then which = "AoE " .. which end
  K.lastSpells = {}
  for _, s in ipairs(list) do K.lastSpells[s] = GetTime() end
  local label = ("PRESS %s, %s%s: %s"):format(which,
    InCombatLockdown() and "in combat" or "out of combat", cp and (", combo points " .. tostring(cp)) or "", table.concat(parts, " | "))
  if K.log[K.press.at] then K.log[K.press.at] = K.log[K.press.at]:sub(1, 8) .. label end
  K.macros[which] = text
  K.presses = K.presses + 1
  -- first skill on cooldown, a later one ready, nothing cast in the last
  -- second and a half: did the game go on to the later one?
  if #list > 1 and K.state[list[1]] == "on cooldown" and GetTime() - K.lastCast > 1.5 then
    local ready
    for i = 2, #list do if K.state[list[i]] == "ready" then ready = list[i] break end end
    if ready then
      K.fallback = K.fallback + 1
      for _, s in ipairs(K.press.tried) do
        if s ~= list[1] then K.fellThrough = K.fellThrough + 1 break end
      end
    end
  end
end

function K.Event(event, ...)
  if not K.on then return end
  if event == "UI_ERROR_MESSAGE" then
    local _, message = ...
    Note("    game says: " .. ((ns.IsSecret(message) and "(hidden)") or tostring(message)))
  elseif event == "UNIT_SPELLCAST_SENT" then
    local _, _, _, id = ...
    local name = ProbeSpell(id)
    if K.pressing then K.press.tried[#K.press.tried + 1] = name end
    -- the game queues a skill pressed at the end of the global cooldown and
    -- sends it when that ends, after the press
    local pressed = K.lastSpells and K.lastSpells[name]
    Note(("    %s: %s"):format(K.pressing and "the key sent" or pressed and GetTime() - pressed < 0.6 and "sent, probably queued by the key"
      or "sent by something else", name))
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    local _, _, id = ...
    K.lastCast, K.casts = GetTime(), K.casts + 1
    Note("    CAST " .. ProbeSpell(id))
  elseif event == "UNIT_SPELLCAST_FAILED" then
    local _, _, id = ...
    Note("    failed: " .. ProbeSpell(id))
  elseif event == "PLAYER_TARGET_CHANGED" then
    Note("    new target")
  elseif event == "PLAYER_REGEN_DISABLED" then
    K.fought = true
    Note("--- fight starts")
  elseif event == "PLAYER_REGEN_ENABLED" then
    Note("--- fight ends")
    if K.fought then
      local run = K.run
      C_Timer.After(1, function() if K.on and K.run == run then K.Stop() end end)
    end
  end
end

local keyFrame
local KEY_EVENTS = { "UI_ERROR_MESSAGE", "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }
local KEY_UNIT_EVENTS = { "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED" }

function K.Start()
  K.on, K.pressing, K.fought, K.more = true, false, InCombatLockdown() and true or false, nil
  K.run = (K.run or 0) + 1
  K.log, K.macros, K.presses, K.casts, K.fallback, K.fellThrough = {}, {}, 0, 0, 0, 0
  K.start, K.lastCast, K.lastSpells = GetTime(), 0, nil
  if not keyFrame then
    keyFrame = CreateFrame("Frame")
    K.frame = keyFrame
    keyFrame:SetScript("OnEvent", function(_, event, ...) K.Event(event, ...) end)
  end
  for _, e in ipairs(KEY_EVENTS) do pcall(keyFrame.RegisterEvent, keyFrame, e) end
  for _, e in ipairs(KEY_UNIT_EVENTS) do pcall(keyFrame.RegisterUnitEvent, keyFrame, e, "player") end
  ns.Print("Recording your key. Fight one enemy with it as usual; when the fight ends, a window opens with the report."
    .. " (|cffffd100/tac probe key|r again stops early.)")
end

function K.Stop()
  K.on, K.pressing = false, false
  if keyFrame and keyFrame.UnregisterAllEvents then keyFrame:UnregisterAllEvents() end
  local L = {}
  local function add(t) L[#L + 1] = t end
  local _, build = GetBuildInfo()
  add(("Tactara %s key probe. %s, level %s, game %s. Only listens, nothing was changed."):format(ns.VersionText(),
    tostring(ns.activeName), tostring(UnitLevel and UnitLevel("player")), tostring(build)))
  add(("key on %s"):format(ns.useKeyDown and "key down" or "key up"))
  add(("%d presses, %d casts"):format(K.presses, K.casts))
  add(("first skill on cooldown and a later one ready: %d presses, the game went on to another skill in %d"):format(K.fallback, K.fellThrough))
  add("")
  for _, t in ipairs(K.log) do add(t) end
  if K.more then add(("(%d more lines not kept)"):format(K.more)) end
  add("")
  local names = {}
  for n in pairs(K.macros) do names[#names + 1] = n end
  table.sort(names)
  for _, n in ipairs(names) do add(n .. " = " .. K.macros[n]:gsub("\n", " / ")) end
  local text = table.concat(L, "\n")
  ns.ShowCopyText("Tactara key probe", text)
  ns.Print("Key recording done. Click in the window, Ctrl+A, Ctrl+C, and paste it to whoever asked for it.")
  return text
end

function ns.ProbeKey()
  if K.on then K.Stop() else K.Start() end
end

for _, b in ipairs({ ns.mainButton, ns.aoeButton }) do
  b:HookScript("PreClick", function(self, _, down) K.Before(self, down) end)
  b:HookScript("OnClick", function(self, _, down) K.After(self, down) end)
end
