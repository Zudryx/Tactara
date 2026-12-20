-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the helper popup.
-- Big icon = best skill to use right now (from the rotation's [priority]
-- list), smaller icons = what comes after (1 to 10 icons, or everything
-- usable now). To the right, an interrupt
-- slot (red) and a defensive slot (orange) appear only when needed. Each
-- icon shows the key it's bound to on your action bars. The frames around
-- the icons follow the "Display look" setting (Style.lua).

local ADDON, ns = ...

local BIG, SMALL, UTIL = 48, 30, 36
local popup

local function Hotkey(spell)
  if not spell then return "" end
  local ok, text = pcall(function()
    for _, btn in ipairs((ns.ButtonsForSpell(spell))) do
      local hk = btn.HotKey or (btn.GetName and btn:GetName() and _G[btn:GetName() .. "HotKey"])
      local t = hk and hk.GetText and hk:GetText()
      if t and t ~= "" and t ~= RANGE_INDICATOR then return t end
    end
    return ""
  end)
  return ok and text or ""
end
ns.HelperHotkey = Hotkey   -- for /tac probe hotkeys

-- What the popup shows right now, for /tac probe hotkeys.
function ns.HelperShownSpells()
  local out = {}
  if not popup then return out end
  for i, h in ipairs(popup.icons or {}) do
    if h.spell and h:IsShown() then out[#out + 1] = { where = i == 1 and "big icon" or ("icon " .. i), spell = h.spell, key = h.key and h.key:GetText() } end
  end
  for _, which in ipairs({ "interrupt", "defensive" }) do
    local h = popup[which]
    if h and h.spell and h:IsShown() then out[#out + 1] = { where = which, spell = h.spell, key = h.key and h.key:GetText() } end
  end
  return out
end

---------------------------------------------------------------------------
-- Cooldown sweep and tints, like the default action bars: red = out of
-- range, blue = waiting on mana/rage/energy, grey = can't be used right now.
-- Anything the game hides (boss fights, arenas) leaves the icon plain.
---------------------------------------------------------------------------

local TINTS = {
  none = { 1, 1, 1 },
  range = { 0.85, 0.15, 0.15 },
  power = { 0.45, 0.45, 1 },
  unusable = { 0.4, 0.4, 0.4 },
}

-- start, duration of a real cooldown (not the global cooldown); 0, 0 when
-- it's ready; nil when the game won't say.
function ns.IconCooldown(spell)
  if not (C_Spell and C_Spell.GetSpellCooldown) then return nil end
  local ok, start, dur = pcall(function()
    local cd = C_Spell.GetSpellCooldown(spell)
    if ns.IsSecret(cd) then error("hidden") end
    if type(cd) ~= "table" then return 0, 0 end
    if ns.IsSecret(cd.isOnGCD) or ns.IsSecret(cd.startTime) or ns.IsSecret(cd.duration) then error("hidden") end
    if cd.isOnGCD then return 0, 0 end
    local st, du = (cd.startTime or 0) + 0, (cd.duration or 0) + 0
    if du <= 1.5 or st <= 0 or st + du <= GetTime() then return 0, 0 end
    return st, du
  end)
  if ok then return start, dur end
  return nil
end

-- true / false, or nil when there's no target or the game won't say
function ns.IconInRange(spell)
  if not (C_Spell and C_Spell.IsSpellInRange) then return nil end
  local ok, r = pcall(function()
    if not UnitExists("target") then return nil end
    local v = C_Spell.IsSpellInRange(spell, "target")
    if ns.IsSecret(v) or v == nil then return nil end   -- nil: the game hides it
    return v and true or false
  end)
  if ok then return r end
  return nil
end

-- which tint an icon gets: "none", "range", "power" or "unusable"
function ns.IconTint(spell)
  if TactaraCharDB.helperTint == false then return "none" end
  local state = ns.UsableState(spell)
  if state == "no" then return "unusable" end
  if state == "power" then return "power" end
  if ns.IconInRange(spell) == false then return "range" end
  return "none"
end

local function UpdateIconState(holder, spell)
  -- tint
  local tint = spell and ns.IconTint(spell) or "none"
  if holder.tint ~= tint then
    holder.tint = tint
    local c = TINTS[tint]
    holder.tex:SetVertexColor(c[1], c[2], c[3])
    if tint == "range" then holder.key:SetTextColor(1, 0.2, 0.2) else holder.key:SetTextColor(1, 1, 1) end
  end
  -- cooldown sweep
  local cd = holder.cd
  if not cd then return end
  local start, dur = 0, 0
  if spell and TactaraCharDB.helperCooldowns ~= false then
    start, dur = ns.IconCooldown(spell)
    start, dur = start or 0, dur or 0
  end
  if start ~= holder.cdStart or dur ~= holder.cdDur then
    holder.cdStart, holder.cdDur = start, dur
    if dur > 0 then
      cd:SetCooldown(start, dur)
      cd:Show()
    elseif cd.Clear then
      cd:Clear()
    else
      cd:SetCooldown(0, 0)
    end
  end
end
ns.UpdateIconState = UpdateIconState

-- The frame around each icon: the best spell now in Tactara's cyan, the
-- ones after it a thin dark edge, the interrupt and defensive slots in their
-- own colors with a caption under them. The minimal look keeps only a thin
-- colored edge on those two slots.
local UTIL_KINDS = { interrupt = "INTERRUPT", defensive = "DEFENSIVE" }

local function StyleIcon(h)
  local S = ns.Style
  local minimal = S.Minimal()
  if UTIL_KINDS[h.kind] then
    local color = ns.GLOW_COLORS[h.kind]
    h.edges:Set(minimal and 1 or 2, color)
    if h.tag then
      S.Caption(h.tag, color)
      if minimal then h.tag:Hide() else h.tag:Show() end
    end
  elseif minimal then
    h.edges:Set(0)
  elseif h.kind == "now" then
    h.edges:Set(2, S.BRAND)
  else
    h.edges:Set(1, S.DARK, 0.85)
  end
  h.look = S.Look()
end

-- kind: "now" (the best spell), "next", "interrupt" or "defensive"
local function MakeIcon(parent, size, kind)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(size, size)
  holder.tex = holder:CreateTexture(nil, "ARTWORK")
  holder.tex:SetAllPoints()
  holder.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- the sweep sits over the icon; key text and labels sit over the sweep
  local okCD, cd = pcall(CreateFrame, "Cooldown", nil, holder, "CooldownFrameTemplate")
  if okCD and cd then
    cd:SetAllPoints(holder.tex)
    if cd.SetDrawEdge then cd:SetDrawEdge(false) end
    if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(size < 40) end
    holder.cd = cd
  end
  holder.over = CreateFrame("Frame", nil, holder)
  holder.over:SetAllPoints()
  if holder.over.SetFrameLevel and holder.GetFrameLevel then
    holder.over:SetFrameLevel((holder:GetFrameLevel() or 1) + 3)
  end
  holder.key = holder.over:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  holder.key:SetPoint("TOPRIGHT", -2, -2)
  holder.kind = kind
  holder.edges = ns.Style.Edges(holder, holder.tex)
  if UTIL_KINDS[kind] then
    holder.tag = holder.over:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    holder.tag:SetPoint("TOP", holder, "BOTTOM", 0, -3)
    holder.tag:SetText(UTIL_KINDS[kind])
  end
  StyleIcon(holder)
  return holder
end

local function SetIcon(holder, spell)
  if spell then
    holder.tex:SetTexture(ns.SpellIcon(spell))
    holder.key:SetText(Hotkey(spell))
    holder.spell = spell
    UpdateIconState(holder, spell)
    holder:Show()
  else
    holder.spell = nil
    UpdateIconState(holder, nil)
    holder:Hide()
  end
end

-- Icons the game shows or hides by your health (WoW Forever hides your
-- health from addons; see "Health the game hides" in Helper.lua). They sit
-- over a slot, the first in the list on top, each with its own health line,
-- so you see the one Tactara would pick if it could read your health.
local function GatedLayer(f, list, i, anchor, size, kind)
  if list[i] then return list[i] end
  local h = MakeIcon(f, size, kind)
  h:SetPoint("CENTER", anchor, "CENTER", 0, 0)
  list[i] = h
  return h
end

local function ShowGated(f, list, anchor, entries, size, kind)
  entries = entries or {}
  local base = (anchor.GetFrameLevel and anchor:GetFrameLevel()) or 1
  for i = 1, math.max(#entries, #list) do
    local e = entries[i]
    if e then
      local h = GatedLayer(f, list, i, anchor, size, kind)
      if h.look ~= ns.Style.Look() then StyleIcon(h) end
      -- the first one highest; each needs room for its own text layer (+3)
      if h.SetFrameLevel then h:SetFrameLevel(base + 5 * (#entries - i + 1)) end
      if h.over and h.over.SetFrameLevel then h.over:SetFrameLevel(h:GetFrameLevel() + 3) end
      SetIcon(h, e.spell)
      ns.ApplyHealthGate(h, e.gate)
    elseif list[i] then
      SetIcon(list[i], nil)
    end
  end
end

-- Icons are made as they're needed: big first one, smaller ones after it.
local function HelperIcon(f, i)
  if f.icons[i] then return f.icons[i] end
  local h = MakeIcon(f, i == 1 and BIG or SMALL, i == 1 and "now" or "next")
  if i == 1 then
    h:SetPoint("LEFT", f, "LEFT", 0, 0)
  else
    h:SetPoint("BOTTOMLEFT", HelperIcon(f, i - 1), "BOTTOMRIGHT", 4, 0)
    h:SetAlpha(0.8)
  end
  f.icons[i] = h
  return h
end

-- Room for this many icons, with the interrupt and defensive slots after them.
local function LayoutPopup(f, slots)
  if f.slots == slots then return end
  f.slots = slots
  local w = BIG + (slots - 1) * (SMALL + 4)
  f.interrupt:ClearAllPoints()
  f.interrupt:SetPoint("LEFT", f, "LEFT", w + 10, -5)
  ns.SetDisplayWidth(f, w + 2 * (UTIL + 8))
end

function ns.CreateHelperPopup()
  if popup then return popup end
  local f = CreateFrame("Frame", "TactaraHelperPopup", UIParent)
  f:SetSize(BIG + 2 * (SMALL + 4) + 2 * (UTIL + 8), BIG)
  f:SetFrameStrata("MEDIUM")
  ns.MakeMovable(f, "helperPos", 0, -110)

  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetPoint("TOPLEFT", -4, 4)
  f.bg:SetPoint("BOTTOMRIGHT", 4, -16)
  f.bg:SetColorTexture(0, 0, 0, 0.5)

  f.icons = {}
  for i = 1, 3 do HelperIcon(f, i) end
  f.pullTag = f.icons[1].over:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.pullTag:SetPoint("BOTTOM", 0, 2)
  f.pullTag:SetText("PULL")
  ns.Style.Caption(f.pullTag, ns.Style.BRAND)
  f.pullTag:Hide()
  -- your combo points, for rotations that spend them
  f.combo = f.icons[1].over:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  f.combo:SetPoint("TOPLEFT", 2, -2)
  f.combo:Hide()

  f.interrupt = MakeIcon(f, UTIL, "interrupt")
  f.defensive = MakeIcon(f, UTIL, "defensive")
  f.defensive:SetPoint("LEFT", f.interrupt, "RIGHT", 10, 0)
  f.defLayers, f.nowLayers = {}, {}

  f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.label:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -2)
  LayoutPopup(f, 3)

  popup = f
  ns.helperPopup = f
  ns.UpdateHelperPopup()
  return f
end

function ns.UpdateHelperPopup()
  local f = popup
  if not f then return end
  if not TactaraCharDB.showHelper or ns.HiddenForMount() then
    f:Hide()
    return
  end
  local locked = TactaraCharDB.locked
  f:EnableMouse(not locked)
  if locked then f.bg:Hide() else f.bg:Show() end

  local look = ns.Style.Look()
  for _, h in ipairs(f.icons) do
    if h.look ~= look then StyleIcon(h) end
  end
  if f.interrupt.look ~= look then StyleIcon(f.interrupt); StyleIcon(f.defensive) end

  local n, all = ns.IconCount("helperIcons")
  local shown, pull, gatedNow, topEntry = ns.HelperQueue(n, true, "priority", all)
  local util = ns.lastUtility or {}
  local slots = all and math.max(#shown, 1) or n
  LayoutPopup(f, slots)
  for i = slots + 1, #f.icons do SetIcon(f.icons[i], nil) end

  -- combo points: the count on the first icon, in a fight or once you have some
  local comboText, comboFull = nil, false
  local fighting = InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player"))
  if ns.UsesCombo(ns.HelperComp()) and not pull then
    local text, full = ns.ComboText()
    local count = ns.ComboPoints()
    if text and (fighting or (type(count) == "number" and count > 0)) then comboText, comboFull = text, full end
  end
  if comboText then
    f.combo:SetText(comboText)
    if comboFull then f.combo:SetTextColor(1, 0.82, 0) else f.combo:SetTextColor(1, 1, 1) end
    f.combo:Show()
  else
    f.combo:Hide()
  end

  if #shown == 0 then
    if locked then f:Hide() return end
    f:Show()
    for i = 1, slots do SetIcon(HelperIcon(f, i), nil) end
    SetIcon(f.interrupt, nil); SetIcon(f.defensive, nil)
    ShowGated(f, f.defLayers, f.defensive, nil, UTIL, "defensive")
    ShowGated(f, f.nowLayers, f.icons[1], nil, BIG, "now")
    f.label:SetText("Tactara helper: no rotation yet (drag to move, /tac lock)")
    return
  end

  f:Show()
  -- not fighting: normal, see-through or hidden (settings page)
  if not ns.ApplyIdleLook(f, TactaraCharDB.helperIdle) then return end
  for i = 1, slots do SetIcon(HelperIcon(f, i), shown[i]) end
  if pull then f.pullTag:Show() else f.pullTag:Hide() end
  SetIcon(f.interrupt, util.interrupt)
  SetIcon(f.defensive, util.defensive)
  -- the ones only the game can show, by your health
  ShowGated(f, f.defLayers, f.defensive, util.defensiveGated, UTIL, "defensive")
  ShowGated(f, f.nowLayers, f.icons[1], gatedNow, BIG, "now")

  -- enemy picked, not fighting yet: anything your rotation wants up first
  local prep = ns.Reminders and ns.Reminders.PrePullText()
  -- why the first icon is there (settings page: "Show the reason under the helper", /tac reasons)
  local reasons = TactaraCharDB.helperReasons ~= false
  local why = reasons and not pull and ns.WantsReason() and ns.PickReason(topEntry) or nil
  -- a line the game shows by your target's health (@targethealth): Tactara
  -- can't tell whether it's showing, so the line says when it would
  for _, g in ipairs(reasons and not pull and gatedNow or {}) do
    if g.gate and g.gate.unit == "target" then
      local when = ("%s if your target is below %d%%"):format(g.spell, g.gate.pct)
      why = why and ("%s (%s)"):format(why, when) or when
      break
    end
  end
  if prep then
    f.label:SetText(prep)
  elseif why then
    f.label:SetText(why)
  elseif locked then
    f.label:SetText("")
  else
    f.label:SetText("Tactara HELPER: best skill now (drag, /tac lock)")
  end
end
