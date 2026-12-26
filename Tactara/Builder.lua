-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the builder view of the /tac window.
-- The same rotation as the text view, as spell icons: your spells on the
-- right, the rotation's steps on the left. Click a spell to add it, drag to
-- put things in order, right-click to take one out. Every change is made to
-- the rotation's text (RotationDoc.lua), so you can switch views any time
-- and what the builder doesn't show (checks, comments, the helper's
-- priority list) stays as it is.

local ADDON, ns = ...

local B = {}
ns.Builder = B
local Doc = ns.RotationDoc
local S = ns.Style

local TABS = {
  { key = "opener", label = "Opener",
    hint = "Opener: cast once, in this order, at the start of each fight. Start with an attack that reaches your target." },
  { key = "loop", label = "Loop",
    hint = "Loop: each press tries one step. If its spell isn't ready, the next press goes on. 3x comes up more often than 1x." },
  { key = "aoe", label = "AoE",
    hint = "AoE: what the AoE key repeats. Without steps here, it plays the Loop." },
  { key = "interrupt", label = "Interrupts",
    hint = "Interrupts: what the interrupt key tries, from the top down." },
  { key = "defensive", label = "Defensives",
    hint = "Defensives: what the helper suggests when your health is low. The keys never cast these." },
}
local TAB = {}
for _, t in ipairs(TABS) do TAB[t.key] = t end

local book = false               -- the open-book look
local ROWS, PAL_ROWS = 8, 7
local ROW_H, LIST_W, LIST_TOP, COLS, CELL, CELL_H, COL
local function SetLook(v)
  book = v
  if book then
    ROW_H, LIST_W, LIST_TOP = ns.Book.ROW_H, ns.Book.LEFT_W, 60
    COLS, CELL, CELL_H = 3, 149, ns.Book.CELL_H
    COL = { icon = 32, name = 66, nameW = 141, arrow = 208, fall = 226, fallSize = 22, fallStep = 26, more = 332,
      minus = 351, weight = 367, plus = 391 }
  else
    ROW_H, LIST_W, LIST_TOP = 35, 366, 58
    COLS, CELL, CELL_H = 5, 37, 37
    COL = { icon = 28, name = 58, nameW = 98, arrow = 157, fall = 170, fallSize = 20, fallStep = 24, more = 264,
      minus = 284, weight = 301, plus = 326 }
  end
end
local MAX_FALLBACKS = 4          -- icons on a row; more are counted ("+2")
local UNDO_KEPT = 50

local panel, list, palette, marker, ghost, nameBox, detail
local tabButtons, rows, cells
local kits = {}                  -- by look (book or not): its frames, once made
local host                       -- the editor: host.Changed(text)
local doc                        -- the rotation being edited (RotationDoc)
local undo = {}
local section = "loop"
local selStep, selLine           -- the selected line
local offset, palOffset = 0, 0
local spells = {}                -- your spells (the palette)
local known = {}                 -- this class's own way of casting a spell (see ReadForms)
local drag                       -- { kind = "spell"/"step"/"line", spell, step, line }
local lastScroll, dragEnded = 0, nil

---------------------------------------------------------------------------
-- Spells
---------------------------------------------------------------------------

local function English(name) return ns.Locale and ns.Locale.English(name) or name end
local function Localized(name) return ns.Locale and ns.Locale.Spell(name) or name end

-- a line's spell as your game calls it: the first one you know, else the first
local function LineSpell(line)
  local first
  for _, s in ipairs(line and line.spells or {}) do
    local name = Localized(s)
    if ns.IsKnown(name) then return name, true end
    first = first or name
  end
  return first, false
end

local function LineIcon(line)
  local spell, have = LineSpell(line)
  if not spell then return "Interface\\Icons\\INV_Misc_Gear_01", true end   -- /startattack, /use ...
  local tex = ns.SpellIcon(spell)
  if not have and C_Spell and C_Spell.GetSpellTexture and ns.Locale then    -- the game knows only your spells by name
    local id = ns.Locale.IdFor(English(spell))
    local ok, byID = pcall(C_Spell.GetSpellTexture, id)
    if id and ok and byID then tex = byID end
  end
  return tex, have
end

local function LineLabel(line)
  return LineSpell(line) or (line and line.cmd) or "?"
end

-- How this class's own rotations cast a spell: on the ground at your feet or
-- the mouse, only on an enemy... So Metamorphosis added here works like
-- Tactara's. Your specialization's rotation goes first.
local function ReadForms()
  known = { steps = {}, defensive = {} }
  local specID = ns.RetailSpec and ns.RetailSpec()
  local mine, others = {}, {}
  for _, r in ipairs(ns.ListRotations(ns.GetClassToken())) do
    if ns.builtin[r.name] then table.insert(r.spec == specID and mine or others, r.name) end
  end
  for _, name in ipairs(others) do mine[#mine + 1] = name end
  for _, name in ipairs(mine) do
    local d = Doc.New(ns.builtin[name])
    for _, sec in ipairs({ "opener", "loop", "aoe", "defensive" }) do
      local into = sec == "defensive" and known.defensive or known.steps
      for _, step in ipairs(d:Steps(sec)) do
        for _, line in ipairs(step.lines) do
          if line.spells and #line.spells == 1 and not into[line.spells[1]] then
            into[line.spells[1]] = { cmd = line.cmd, tail = sec == "defensive" and line.tail or nil }
          end
        end
      end
    end
  end
end

-- the command (and checks) for a spell added to a section
function B.CommandFor(spell, sec)
  local name = English(spell)
  if sec == "defensive" then
    local form = known.defensive and known.defensive[name]
    return form and form.cmd or ("/cast " .. name), form and form.tail or "@health 50"
  end
  local form = known.steps and known.steps[name]
  return sec ~= "interrupt" and form and form.cmd or ("/cast " .. name), nil
end

local function ReadSpells()
  spells = {}
  local seen = {}
  local all = ns.ActiveSpells()
  for pass = 1, 3 do                                       -- your specialization's spells first, the General tab's last
    for _, s in ipairs(all) do
      if pass == (s.general and 3 or s.spec and 1 or 2) and type(s.name) == "string" then
        local have = seen[s.name]
        if not have then
          seen[s.name] = s
          spells[#spells + 1] = s
        elseif not ns.IS_RETAIL then                       -- a higher rank: the one the key casts
          have.id, have.icon = s.id, s.icon
        end
      end
    end
  end
end

-- A key that starts with a spell on yourself waits there: out of a fight it
-- repeats step 1 until the fight starts, and a fallback isn't tried while the
-- spell is on cooldown. Returns that spell, only when the game says it can't
-- be cast at an enemy.
function ns.StuckFirstStep(comp)
  local step = comp and comp.steps and comp.steps[1]
  local harmful = C_Spell and C_Spell.IsSpellHarmful
  if not (step and harmful) or comp.pull or not step.spells or #step.spells == 0 then return nil end
  local ok, stuck = pcall(function() return harmful(step.spells[1]) == false end)
  return ok and stuck and step.spells[1] or nil
end

---------------------------------------------------------------------------
-- Changing the rotation
---------------------------------------------------------------------------

local Refresh

local function Clamp()
  local steps = doc and doc:Steps(section) or {}
  if selStep and not steps[selStep] then selStep, selLine = nil, nil end
  if selStep and not steps[selStep].lines[selLine or 1] then selLine = 1 end
  offset = math.max(0, math.min(offset, math.max(0, #steps + 1 - ROWS)))
end

-- Run an edit; when it did something, keep the text from before for Undo and
-- hand the new one to the editor.
local function Change(fn)
  if not doc then return nil end
  local before = doc:Text()
  local a, b = fn()
  local after = doc:Text()
  if after ~= before then
    undo[#undo + 1] = before
    if #undo > UNDO_KEPT then table.remove(undo, 1) end
    host.Changed(after)
  end
  Clamp()
  Refresh()
  return a, b
end

local function Select(step, line)
  selStep, selLine = step, step and (line or 1) or nil
  if step then                                             -- keep it in view
    if step <= offset then offset = step - 1 end
    if step > offset + ROWS then offset = step - ROWS end
  end
end

function B.Undo()
  local text = table.remove(undo)
  if not text then return end
  local name = doc:Meta("name")                            -- typed since: not part of Undo
  doc = Doc.New(text)
  if name then doc:SetMeta("name", name) end
  host.Changed(doc:Text())
  Clamp()
  Refresh()
end

-- A new step with this spell, at `pos` or after the selected step.
function B.AddSpell(spell, pos)
  if not spell then return end
  Change(function()
    local cmd, tail = B.CommandFor(spell, section)
    pos = doc:AddStep(section, pos or (selStep and selStep + 1), cmd, tail)
    Select(pos)
  end)
end

-- This spell as a fallback of a step (the selected one, or the last).
function B.AddFallback(spell, step, pos)
  step = step or selStep or #doc:Steps(section)
  if not Doc.HasFallbacks(section) or not doc:Steps(section)[step] then return B.AddSpell(spell) end
  Change(function()
    Select(step, doc:AddLine(section, step, pos, (B.CommandFor(spell, section))))
  end)
end

function B.Remove(step, line)
  Change(function()
    if line then doc:RemoveLine(section, step, line) else doc:RemoveStep(section, step) end
    if selStep == step then selLine = 1 end
  end)
end

function B.Weight(step, by)
  Change(function()
    local st = doc:Steps(section)[step]
    if st then doc:SetWeight(section, step, st.weight + by) end
  end)
end

---------------------------------------------------------------------------
-- Dragging. Your spells, steps and fallbacks move inside this window only
-- (nothing is on the game's cursor); spells dragged here from the game's
-- own spellbook or action bars are taken too.
---------------------------------------------------------------------------

-- Where a drop lands, from the row under the mouse and how far down it the
-- mouse is (0 = top edge, 1 = bottom edge).
--   { at = "step", pos = N }       between steps, as number N
--   { at = "line", step = N }      on step N: a fallback of it (its last one,
--                                  or number `pos` when dropped on one)
function B.Spot(kind, row, count, down, sec)
  if row > count then return { at = "step", pos = count + 1 } end
  if kind == "step" or not Doc.HasFallbacks(sec) then
    return { at = "step", pos = down < 0.5 and row or row + 1 }
  end
  if down < 0.25 then return { at = "step", pos = row } end
  if down > 0.75 then return { at = "step", pos = row + 1 } end
  return { at = "line", step = row }
end

local function MouseDown(row)                              -- how far down a row the mouse is
  local ok, f = pcall(function()
    local _, y = GetCursorPosition()
    return (row:GetTop() - y / row:GetEffectiveScale()) / row:GetHeight()
  end)
  return ok and type(f) == "number" and math.max(0, math.min(1, f)) or 0.5
end

local function SpotUnderMouse(kind)
  local count = #doc:Steps(section)
  for _, row in ipairs(rows) do
    if row:IsShown() and row:IsMouseOver() then
      if kind ~= "step" and Doc.HasFallbacks(section) then
        for k, b in ipairs(row.falls) do
          if b:IsShown() and b:IsMouseOver() then return { at = "line", step = row.step, pos = k + 1 }, row end
        end
      end
      return B.Spot(kind, row.step, count, MouseDown(row), section), row
    end
  end
  if list:IsMouseOver() then return { at = "step", pos = count + 1 }, nil end
  return nil
end

function B.Drop(d, spot)
  if not (d and spot) then return end
  if d.kind == "spell" then
    if spot.at == "line" then B.AddFallback(d.spell, spot.step, spot.pos) else B.AddSpell(d.spell, spot.pos) end
  elseif d.kind == "step" then
    Change(function()
      local to = spot.pos > d.step and spot.pos - 1 or spot.pos
      if doc:MoveStep(section, d.step, to) then Select(to) end
    end)
  elseif d.kind == "line" then
    Change(function()
      if spot.at == "line" then
        local s, k = doc:MoveLine(section, d.step, d.line, spot.step, spot.pos)
        if s then Select(s, k) end
      else
        local pos = doc:SplitLine(section, d.step, d.line, spot.pos)
        if pos then Select(pos) end
      end
    end)
  end
end

local function StopDrag(cancel)
  local d = drag
  drag = nil
  if d then dragEnded = GetTime() end
  ghost:Hide()
  marker:Hide()
  if not d or cancel then return end
  if palette:IsMouseOver() and d.kind ~= "spell" then      -- back to your spells: take it out
    B.Remove(d.step, d.kind == "line" and d.line or nil)
    return
  end
  B.Drop(d, (SpotUnderMouse(d.kind)))
end

local function StartDrag(d, icon)
  drag = d
  GameTooltip:Hide()
  ghost.icon:SetTexture(icon)
  ghost:Show()
end

-- The mouse button coming up after a drag isn't a click.
local function WasDrag() return drag ~= nil or dragEnded == GetTime() end

-- The spell the game's cursor holds, as its name (nil and the kind of thing
-- it is when it's something else).
local function CursorSpell()
  if not GetCursorInfo then return nil end
  local ok, kind, _, _, id, base = pcall(GetCursorInfo)
  if not ok or not kind then return nil end
  if kind ~= "spell" then return nil, kind end
  local name
  pcall(function()
    name = (base and base ~= 0 and ns.Locale.NameOf(base)) or (id and ns.Locale.NameOf(id)) or nil
  end)
  return name, kind
end

-- Something from outside was dropped on (or clicked onto) the list.
local function TakeCursor()
  local spell, kind = CursorSpell()
  if not kind then return false end
  if spell then
    local spot = SpotUnderMouse("spell")
    if ClearCursor then ClearCursor() end
    B.Drop({ kind = "spell", spell = spell }, spot or { at = "step" })
  elseif kind == "spell" then
    ns.Print("The game didn't say which spell that is. Pick it from the list on the right instead.")
  else
    ns.Print("Only spells can go in the builder. For items, macros and other commands, use the text view.")
  end
  return true
end

local function PlaceMarker(spot, row)
  if not spot then marker:Hide() return end
  marker:ClearAllPoints()
  if spot.at == "line" and row then
    marker.fill:SetAlpha(0.28)
    marker:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    marker:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 1)
  else
    marker.fill:SetAlpha(1)
    local shown = spot.pos - offset                        -- 1 = the line above the first row
    shown = math.max(1, math.min(ROWS + 1, shown))
    marker:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(shown - 1) * ROW_H + 1)
    marker:SetPoint("BOTTOMRIGHT", list, "TOPLEFT", LIST_W, -(shown - 1) * ROW_H - 1)
  end
  marker:Show()
end

local function OnUpdate()
  local holding = not drag and CursorHasSpell and CursorHasSpell()
  if not (drag or holding) then
    if marker:IsShown() then marker:Hide() end
    return
  end
  if drag then
    local ok = pcall(function()
      local x, y = GetCursorPosition()
      local scale = UIParent:GetEffectiveScale()
      ghost:ClearAllPoints()
      ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale + 12, y / scale - 12)
    end)
    if not ok then StopDrag(true) return end
    -- the button is up but the drag's own frame never heard about it
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then StopDrag() return end
  end
  -- hold it over the first or last row to scroll
  local now = GetTime()
  if now - lastScroll > 0.25 then
    local by = 0
    if rows[1]:IsMouseOver() and MouseDown(rows[1]) < 0.4 then by = -1
    elseif rows[ROWS]:IsMouseOver() and MouseDown(rows[ROWS]) > 0.6 then by = 1 end
    local before = offset
    offset = offset + by
    Clamp()
    if offset ~= before then lastScroll = now; Refresh() end
  end
  PlaceMarker(SpotUnderMouse(drag and drag.kind or "spell"))
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local BRAND = S.BRAND

-- small flat button: dark, lighter under the mouse
local function Flat(parent, w, h, text, font)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bg:SetColorTexture(1, 1, 1, 0.08)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.14)
  b.text = b:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  b.text:SetPoint("CENTER", 0, 0)
  b.text:SetText(text or "")
  if book then
    b.bg:SetColorTexture(0.25, 0.12, 0.02, 0.22)
    hl:SetColorTexture(1, 0.96, 0.80, 0.35)
    ns.Book.Write(b.text, w < 30 and 14 or 12)             -- the -, + and x stand out more
  end
  return b
end

local function IconButton(parent, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  if book then ns.Book.FrameIcon(b) else b.edges = S.Edges(b, b.icon) end
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.22)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  return b
end

local function Tip(owner, spell, id, lines)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  local shown = id and pcall(GameTooltip.SetSpellByID, GameTooltip, id)
  if not shown then GameTooltip:AddLine(spell or "") end
  for _, l in ipairs(lines) do GameTooltip:AddLine(l, BRAND[1], BRAND[2], BRAND[3], true) end
  GameTooltip:Show()
end
local function HideTip() GameTooltip:Hide() end

local function SpellID(name)
  for _, s in ipairs(spells) do if s.name == name then return s.id end end
  return ns.Locale and ns.Locale.IdFor(English(name)) or nil
end

local function LineTip(owner, n, k)
  local step = doc:Steps(section)[n]
  local line = step and step.lines[k]
  if not line then return end
  local spell, have = LineSpell(line)
  local lines = {}
  if spell and not have then lines[#lines + 1] = "You can't cast this right now (you don't have it, or a talent made it a passive), so it's skipped." end
  if line.cmd:find("[", 1, true) or (line.tail or "") ~= "" then
    lines[#lines + 1] = "Written as: " .. line.cmd .. ((line.tail or "") ~= "" and (" " .. line.tail) or "")
  end
  if k > 1 then
    lines[#lines + 1] = "Fallback: takes over while you don't have the spell before it, or when its [condition] isn't met."
    lines[#lines + 1] = "A spell that's only on cooldown ends the press, so this one isn't tried then. Give it a step of its own for that."
    lines[#lines + 1] = "Drag it to another step, or between steps to make it a step of its own. Right-click to remove it."
  else
    lines[#lines + 1] = "Drag to move the step. Right-click to remove this spell."
  end
  Tip(owner, spell or line.cmd, spell and SpellID(spell), lines)
end

local function DrawRow(row, n, step, count)
  row.step = n
  local isAdd = step == nil
  row.add:SetShown(isAdd)
  row.num:SetShown(not isAdd)
  row.main:SetShown(not isAdd)
  row.name:SetShown(not isAdd)
  row.close:SetShown(not isAdd)
  row.arrow:SetShown(not isAdd and #step.lines > 1)
  row.more:SetShown(not isAdd and #step.lines - 1 > MAX_FALLBACKS)
  local weighted = not isAdd and Doc.HasWeights(section)
  row.minus:SetShown(weighted)
  row.plus:SetShown(weighted)
  row.weight:SetShown(weighted)
  row.sel:SetShown(not isAdd and selStep == n)
  if book then row.bg:SetColorTexture(0.25, 0.12, 0.02, isAdd and 0 or (n % 2 == 0 and 0.03 or 0.08))
  else row.bg:SetColorTexture(1, 1, 1, isAdd and 0.02 or (n % 2 == 0 and 0.05 or 0.08)) end
  for k = 1, MAX_FALLBACKS do row.falls[k]:SetShown(not isAdd and step.lines[k + 1] ~= nil) end
  if isAdd then
    row.add:SetText(count == 0 and "Click a spell on the right, or drag it here, to add the first step."
      or "+  click or drag a spell to add a step")
    return
  end
  row.num:SetText(n)
  local function icon(b, line, k)
    local tex, have = LineIcon(line)
    b.icon:SetTexture(tex)
    b.icon:SetDesaturated(not have)
    b.icon:SetAlpha(have and 1 or 0.55)
    local on = selStep == n and (selLine or 1) == k
    if book then b.lit:SetShown(on) else b.edges:Set(on and 2 or 1, on and BRAND or S.DARK) end
  end
  icon(row.main, step.lines[1], 1)
  local _, have = LineSpell(step.lines[1])
  row.name:SetText(LineLabel(step.lines[1]))
  local clear = have or not step.lines[1].spells
  if book then ns.Book.Write(row.name); row.name:SetAlpha(clear and 1 or 0.7)
  elseif clear then row.name:SetTextColor(1, 1, 1) else row.name:SetTextColor(0.55, 0.55, 0.55) end
  for k = 1, MAX_FALLBACKS do
    if step.lines[k + 1] then icon(row.falls[k], step.lines[k + 1], k + 1) end
  end
  row.more:SetText("+" .. (#step.lines - 1 - MAX_FALLBACKS))
  row.weight:SetText(step.weight .. "x")
end

local AIM_TEXT = { normal = "Lands: normal", cursor = "Lands: at my mouse", player = "Lands: at my feet", custom = "Lands: see text view" }
local AIM_NEXT = { normal = "cursor", cursor = "player", player = "normal" }

local function DrawDetail()
  local step = selStep and doc:Steps(section)[selStep]
  local line = step and step.lines[selLine or 1]
  detail.aim:SetShown(line ~= nil and Doc.HasFallbacks(section) and line.spells ~= nil)
  local hp = section == "defensive" and line and Doc.Health(line)
  detail.less:SetShown(hp and true or false)
  detail.more:SetShown(hp and true or false)
  detail.health:SetShown(hp and true or false)
  detail.text:SetPoint("RIGHT", detail, "RIGHT", line and -140 or -4, 0)   -- room for the buttons on the right
  if not line then
    detail.text:SetText(ns.Book.Ink("|cffaaaaaa" .. TAB[section].hint .. "|r"))
    return
  end
  local spell, have = LineSpell(line)
  local what
  if spell and not have then what = "you can't cast it, so it's skipped"
  elseif (selLine or 1) > 1 then what = ("fallback %d of step %d"):format(selLine - 1, selStep)
  elseif #step.lines > 1 then what = ("step %d, with %d fallback%s"):format(selStep, #step.lines - 1, #step.lines > 2 and "s" or "")
  else what = "step " .. selStep end
  detail.text:SetText(ns.Book.Ink(LineLabel(line) .. "  |cffaaaaaa" .. what .. "|r"))
  if hp then detail.health:SetText("below " .. hp .. "%") end
  local aim = Doc.Aim(line)
  detail.aim.text:SetText(AIM_TEXT[aim])
  detail.aim.value = aim
end

Refresh = function()
  if not (panel and doc) then return end
  local steps = doc:Steps(section)
  for _, t in ipairs(TABS) do
    local b = tabButtons[t.key]
    local n = #doc:Steps(t.key)
    local on = t.key == section
    if book then
      ns.Book.TabText(b, t.label .. (n > 0 and (" " .. n) or ""))
      ns.Book.SelectTab(b, on)
    else
      b.text:SetText(t.label .. (n > 0 and (" |cffaaaaaa" .. n .. "|r") or ""))
      b.bg:SetColorTexture(on and BRAND[1] or 1, on and BRAND[2] or 1, on and BRAND[3] or 1, on and 0.32 or 0.08)
    end
  end
  for i, row in ipairs(rows) do
    local n = offset + i
    row:SetShown(n <= #steps + 1)
    if n <= #steps + 1 then DrawRow(row, n, steps[n], #steps) end
  end
  panel.copy:SetShown(section == "aoe" and #steps == 0 and #doc:Steps("loop") > 0)
  -- how far down the list you are
  local total = #steps + 1
  panel.bar:SetShown(total > ROWS)
  if total > ROWS then
    local h = ROWS * ROW_H
    panel.bar:ClearAllPoints()
    panel.bar:SetPoint("TOPLEFT", list, "TOPRIGHT", 2, -h * offset / total)
    panel.bar:SetSize(3, h * ROWS / total)
  end
  -- your spells; the ones this list uses already get a blue edge
  local used = {}
  for _, step in ipairs(steps) do
    for _, line in ipairs(step.lines) do for _, s in ipairs(line.spells or {}) do used[Localized(s)] = true end end
  end
  local perPage = COLS * PAL_ROWS
  local lastOffset = book and math.floor(math.max(0, #spells - 1) / perPage) * perPage
    or math.max(0, math.ceil((#spells - perPage) / COLS) * COLS)
  palOffset = math.max(0, math.min(palOffset, lastOffset))
  for i, cell in ipairs(cells) do
    local s = spells[palOffset + i]
    cell.spell = s
    cell:SetShown(s ~= nil)
    if s then
      cell.icon:SetTexture(s.icon or ns.SpellIcon(s.name))
      if book then
        cell.name:SetText(s.name)
        cell.note:SetText(used[s.name] and "in this list" or "")
      else cell.edges:Set(used[s.name] and 2 or 1, used[s.name] and BRAND or S.DARK) end
    end
  end
  if book then
    local page, pageCount = palOffset / perPage + 1, lastOffset / perPage + 1
    palette.pages:SetText(("Page %d/%d"):format(page, pageCount))
    for _, part in ipairs({ palette.pages, palette.prev, palette.next }) do part:SetShown(pageCount > 1) end
    palette.prev:SetEnabled(page > 1)
    palette.next:SetEnabled(page < pageCount)
  end
  palette.title:SetText(#spells > perPage and not book and ("Your spells (%d, scroll for more)"):format(#spells)
    or #spells > 0 and "Your spells" or "Your spells: none found")
  if #undo > 0 then panel.undo:Enable() else panel.undo:Disable() end
  DrawDetail()
end

function B.Refresh() Refresh() end

---------------------------------------------------------------------------
-- Building the view
---------------------------------------------------------------------------

local function BuildRow(i)
  local row = CreateFrame("Button", nil, list)
  row:SetSize(LIST_W, ROW_H - 1)
  row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 1) * ROW_H)
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  row.sel = row:CreateTexture(nil, "BORDER")
  row.sel:SetAllPoints()
  row.sel:SetColorTexture(BRAND[1], BRAND[2], BRAND[3], 0.16)
  local function Text(font, x, w, justify)
    local fs = row:CreateFontString(nil, "OVERLAY", font)
    fs:SetPoint("LEFT", row, "LEFT", x, 0)
    fs:SetWidth(w)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
  end
  row.num = Text("GameFontDisableSmall", book and 0 or 2, book and 14 or 18, "CENTER")   -- the book's icon frames reach further left
  row.name = Text("GameFontHighlightSmall", COL.name, COL.nameW)
  row.arrow = Text("GameFontDisableSmall", COL.arrow, 10, "CENTER")
  row.arrow:SetText(">")
  row.more = Text("GameFontDisableSmall", COL.more, 18)
  row.weight = Text("GameFontHighlightSmall", COL.weight, 24, "CENTER")
  row.add = Text("GameFontDisableSmall", 10, LIST_W - 20)

  if book then
    for _, fs in ipairs({ row.num, row.arrow, row.more, row.add }) do ns.Book.Write(fs) end
    ns.Book.Write(row.name, 14)
    ns.Book.Write(row.weight, 13)
    row.sel:SetColorTexture(1, 0.96, 0.80, 0.45)
  end

  row.main = IconButton(row, COL.icon)
  row.main:SetPoint("LEFT", row, "LEFT", 24, 0)
  row.falls = {}
  for k = 1, MAX_FALLBACKS do
    row.falls[k] = IconButton(row, COL.fallSize)
    row.falls[k]:SetPoint("LEFT", row, "LEFT", COL.fall + (k - 1) * COL.fallStep, 0)
  end
  row.minus = Flat(row, 16, 18, "-")
  row.minus:SetPoint("LEFT", row, "LEFT", COL.minus, 0)
  row.plus = Flat(row, 16, 18, "+")
  row.plus:SetPoint("LEFT", row, "LEFT", COL.plus, 0)
  row.close = Flat(row, 16, 18, ns.Book.Ink("|cffff7777x|r"))
  row.close:SetPoint("RIGHT", row, "RIGHT", -3, 0)

  row.minus:SetScript("OnClick", function() B.Weight(row.step, -1) end)
  row.plus:SetScript("OnClick", function() B.Weight(row.step, 1) end)
  row.close:SetScript("OnClick", function() B.Remove(row.step) end)
  for _, def in ipairs({ { row.minus, "Less often in the loop" }, { row.plus, "More often in the loop" },
    { row.close, "Remove this step and its fallbacks" } }) do
    def[1]:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(def[2]); GameTooltip:Show()
    end)
    def[1]:SetScript("OnLeave", HideTip)
  end

  -- the row and its main icon: the step. A fallback icon: that line.
  local function Wire(b, k)
    b:SetScript("OnClick", function(_, mouse)
      if WasDrag() or TakeCursor() then return end
      local step = doc:Steps(section)[row.step]
      if not step then Select(nil); Refresh() return end   -- the "add a step" row
      if mouse == "RightButton" then
        if b == row then return end                        -- only an icon says which spell
        B.Remove(row.step, k)
      else
        Select(row.step, k)
        Refresh()
      end
    end)
    b:SetScript("OnDragStart", function()
      local step = doc:Steps(section)[row.step]
      local line = step and step.lines[k]
      if not line then return end
      StartDrag({ kind = k > 1 and "line" or "step", step = row.step, line = k }, (LineIcon(line)))
    end)
    b:SetScript("OnDragStop", function() StopDrag() end)
    b:SetScript("OnReceiveDrag", TakeCursor)
  end
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row:RegisterForDrag("LeftButton")
  Wire(row, 1)
  Wire(row.main, 1)
  row.main:SetScript("OnEnter", function(self) if not drag then LineTip(self, row.step, 1) end end)
  row.main:SetScript("OnLeave", HideTip)
  for k = 1, MAX_FALLBACKS do
    Wire(row.falls[k], k + 1)
    row.falls[k]:SetScript("OnEnter", function(self) if not drag then LineTip(self, row.step, k + 1) end end)
    row.falls[k]:SetScript("OnLeave", HideTip)
  end
  return row
end

local function BuildCell(i)
  local cell = IconButton(palette, 32)
  cell:SetPoint("TOPLEFT", palette, "TOPLEFT", ((i - 1) % COLS) * CELL + 2, -math.floor((i - 1) / COLS) * CELL_H - 2)
  if book then                                             -- the name beside it, like the spellbook
    cell:SetHitRectInsets(0, 38 - CELL, 0, 0)
    cell.name = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cell.name:SetPoint("TOPLEFT", cell, "TOPRIGHT", 6, -3)
    cell.name:SetWidth(CELL - 44)
    cell.name:SetJustifyH("LEFT")
    cell.name:SetMaxLines(2)
    ns.Book.Write(cell.name, 12)
    cell.note = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cell.note:SetPoint("TOPLEFT", cell.name, "BOTTOMLEFT", 0, -1)
    ns.Book.Write(cell.note, 11)
  end
  cell:SetScript("OnClick", function(self, mouse)
    if WasDrag() or TakeCursor() or not self.spell or mouse == "RightButton" then return end
    if IsShiftKeyDown and IsShiftKeyDown() then B.AddFallback(self.spell.name) else B.AddSpell(self.spell.name) end
  end)
  cell:SetScript("OnDragStart", function(self)
    if self.spell then StartDrag({ kind = "spell", spell = self.spell.name }, self.spell.icon or ns.SpellIcon(self.spell.name)) end
  end)
  cell:SetScript("OnDragStop", function() StopDrag() end)
  cell:SetScript("OnReceiveDrag", TakeCursor)
  cell:SetScript("OnEnter", function(self)
    if drag or not self.spell then return end
    Tip(self, self.spell.name, self.spell.id, Doc.HasFallbacks(section) and {
      "Click: add it as a step, after the selected one.",
      "Shift-click: add it as a fallback of the selected step, for when you don't have that spell.",
      "Or drag it where you want it.",
    } or { "Click to add it, or drag it where you want it." })
  end)
  cell:SetScript("OnLeave", HideTip)
  return cell
end

local function Keep()
  kits[book] = { panel = panel, list = list, palette = palette, marker = marker, ghost = ghost, nameBox = nameBox, detail = detail,
    tabs = tabButtons, rows = rows, cells = cells }
  B.kit = kits[book]             -- for the tests
end

-- parent: the editor window; editor = { Changed = function(text) } is told
-- about every change.
function B.Build(parent, editor)
  host = editor
  SetLook(ns.Book.On())
  tabButtons, rows, cells = {}, {}, {}
  local id = book and "TactaraBuilderBook" or "TactaraBuilder"
  panel = CreateFrame("Frame", id, book and parent.pages or parent)
  if book then
    panel:SetAllPoints(parent.pages)
  else
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 200, -54)
    panel:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -12, 72)
  end

  local label = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -8)
  label:SetText("Name")
  local ok, box = pcall(CreateFrame, "EditBox", id .. "Name", panel, "InputBoxTemplate")
  nameBox = ok and box or CreateFrame("EditBox", id .. "Name", panel)
  nameBox:SetSize(220, 20)
  if book then                                             -- in the strip above the pages, where the spellbook has its search box
    nameBox:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -56 - ns.Book.LOOK_W, ns.Book.STRIP - 1)
    label:ClearAllPoints()
    label:SetPoint("RIGHT", nameBox, "LEFT", -10, 0)
  else nameBox:SetPoint("LEFT", label, "RIGHT", 12, 0) end
  nameBox:SetAutoFocus(false)
  nameBox:SetFontObject(ChatFontNormal)
  nameBox:SetMaxLetters(60)
  nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  nameBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  nameBox:SetScript("OnTextChanged", function(self, userInput)
    if not (userInput and doc) then return end
    if doc:SetMeta("name", ns.trim(self:GetText() or "")) then host.Changed(doc:Text()) end
  end)
  nameBox:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Rotation name")
    GameTooltip:AddLine("Change it and click Save to keep your version next to the original, as a rotation of its own.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  nameBox:SetScript("OnLeave", HideTip)

  panel.undo = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
  panel.undo:SetSize(70, 20)
  panel.undo:SetText("Undo")
  if book then
    panel.undo:SetSize(84, 24)
    panel.undo:SetPoint("TOPLEFT", panel, "TOPLEFT", ns.Book.RIGHT + 4 * 91, -472 - ns.Book.DROP)
  else panel.undo:SetPoint("LEFT", nameBox, "RIGHT", 10, 0) end
  panel.undo:SetScript("OnClick", B.Undo)

  local prev
  for _, t in ipairs(TABS) do
    local b
    if book then
      b = ns.Book.Tab(panel, t.label, true, function() B.ShowSection(t.key) end)
      if prev then b:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", 3, 0)
      else b:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", 70, 1) end
    else
      b = Flat(panel, 71, 22, t.label)
      if prev then b:SetPoint("LEFT", prev, "RIGHT", 3, 0) else b:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -LIST_TOP + 26) end
      b:SetScript("OnClick", function() B.ShowSection(t.key) end)
    end
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(t.label)
      GameTooltip:AddLine(t.hint, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", HideTip)
    tabButtons[t.key] = b
    prev = b
  end

  list = CreateFrame("Frame", nil, panel)
  list:SetPoint("TOPLEFT", panel, "TOPLEFT", book and ns.Book.LEFT or 0, -LIST_TOP)
  list:SetSize(LIST_W, ROWS * ROW_H)
  list:EnableMouse(true)
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta; Clamp(); Refresh() end)
  list:SetScript("OnReceiveDrag", TakeCursor)
  list:SetScript("OnMouseUp", function()
    if WasDrag() or TakeCursor() then return end
    Select(nil); Refresh()
  end)
  for i = 1, ROWS do rows[i] = BuildRow(i) end
  panel.bar = panel:CreateTexture(nil, "ARTWORK")
  if book then panel.bar:SetColorTexture(0.25, 0.12, 0.02, 0.45) else panel.bar:SetColorTexture(BRAND[1], BRAND[2], BRAND[3], 0.6) end

  panel.copy = Flat(panel, 170, 22, "Start from the Loop's steps")
  panel.copy:SetPoint("TOPLEFT", list, "TOPLEFT", 10, -ROW_H - 8)
  panel.copy:SetFrameLevel((list:GetFrameLevel() or 1) + 20)
  panel.copy:SetScript("OnClick", function() Change(function() doc:CopySteps("loop", "aoe") end) end)

  palette = CreateFrame("Frame", nil, panel)
  palette:SetPoint("TOPLEFT", panel, "TOPLEFT", book and ns.Book.RIGHT or (LIST_W + 14), book and -110 or -LIST_TOP)
  palette:SetSize(COLS * CELL, PAL_ROWS * CELL_H + 2)
  palette:EnableMouse(true)
  palette:EnableMouseWheel(true)
  local function Turn(by)                                  -- a row at a time; in the book, a page
    palOffset = palOffset + by * (book and COLS * PAL_ROWS or COLS)
    Refresh()
  end
  palette:SetScript("OnMouseWheel", function(_, delta) Turn(-delta) end)
  palette:SetScript("OnReceiveDrag", TakeCursor)
  palette.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  palette.title:SetPoint("BOTTOMLEFT", palette, "TOPLEFT", 2, 8)
  for i = 1, COLS * PAL_ROWS do cells[i] = BuildCell(i) end
  local how = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  how:SetPoint("TOPLEFT", panel, "TOPLEFT", LIST_W + 16, -2)
  how:SetSize(COLS * CELL, 28)
  how:SetJustifyH("LEFT")
  how:SetText("Click a spell to add it. Drag to put in order, right-click to remove.")
  palette.how = how
  if book then
    local x = ns.Book.RIGHT
    palette.title:ClearAllPoints()
    palette.title:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -73)
    ns.Book.Write(palette.title, 17)
    ns.Book.Divider(panel, x, -96, ns.Book.RIGHT_W)
    ns.Book.Divider(panel, ns.Book.LEFT, -48, LIST_W)
    how:ClearAllPoints()
    how:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -436 - ns.Book.DROP)
    how:SetSize(ns.Book.RIGHT_W, 14)
    ns.Book.Write(how, 12)
    palette.pages = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ns.Book.Write(palette.pages, 12)
    local function Arrow(which, by)
      local b = CreateFrame("Button", nil, panel)
      b:SetSize(24, 24)
      b:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. which .. "Page-Up")
      b:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. which .. "Page-Down")
      b:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. which .. "Page-Disabled")
      b:SetScript("OnClick", function() Turn(by) end)
      return b
    end
    palette.next, palette.prev = Arrow("Next", 1), Arrow("Prev", -1)
    palette.next:SetPoint("TOPLEFT", panel, "TOPLEFT", x + ns.Book.RIGHT_W - 28, -398 - ns.Book.DROP)
    palette.prev:SetPoint("RIGHT", palette.next, "LEFT", -4, 0)
    palette.pages:SetPoint("RIGHT", palette.prev, "LEFT", -6, 0)
  end

  detail = CreateFrame("Frame", nil, panel)
  if book then
    detail:SetPoint("TOPLEFT", panel, "TOPLEFT", ns.Book.LEFT, -LIST_TOP - ROWS * ROW_H - 6)
    detail:SetWidth(LIST_W)
  else
    detail:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0)
    detail:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
  end
  detail:SetHeight(28)
  detail.aim = Flat(detail, 130, 20, "")
  detail.aim:SetPoint("RIGHT", detail, "RIGHT", -4, 0)
  detail.aim:SetScript("OnClick", function(self)
    local nxt = AIM_NEXT[self.value or "custom"]
    if nxt and selStep then Change(function() doc:SetAim(section, selStep, selLine or 1, nxt) end) end
  end)
  detail.aim:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Where a ground spell lands")
    GameTooltip:AddLine("Only for spells you place on the ground. The game doesn't let an addon place them on your target.", 1, 1, 1, true)
    GameTooltip:AddLine("Normal: cast as usual. At my mouse: right where the mouse points. At my feet: where you stand.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  detail.aim:SetScript("OnLeave", HideTip)
  detail.more = Flat(detail, 18, 20, "+")
  detail.more:SetPoint("RIGHT", detail, "RIGHT", -4, 0)
  detail.health = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  detail.health:SetPoint("RIGHT", detail.more, "LEFT", -4, 0)
  detail.health:SetWidth(70)
  if book then ns.Book.Write(detail.health, 12) end
  detail.less = Flat(detail, 18, 20, "-")
  detail.less:SetPoint("RIGHT", detail.health, "LEFT", -4, 0)
  local function Health(by)
    return function()
      local step = selStep and doc:Steps(section)[selStep]
      local hp = step and Doc.Health(step.lines[1])
      if hp then Change(function() doc:SetHealth(section, selStep, 1, hp + by) end) end
    end
  end
  detail.less:SetScript("OnClick", Health(-5))
  detail.more:SetScript("OnClick", Health(5))
  detail.text = detail:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  detail.text:SetPoint("LEFT", detail, "LEFT", 6, 0)
  detail.text:SetPoint("RIGHT", detail, "RIGHT", -140, 0)
  detail.text:SetJustifyH("LEFT")
  if book then ns.Book.Write(detail.text, 12) end

  marker = CreateFrame("Frame", nil, panel)
  marker:SetFrameLevel((list:GetFrameLevel() or 1) + 30)
  marker:EnableMouse(false)
  marker.fill = marker:CreateTexture(nil, "OVERLAY")
  marker.fill:SetAllPoints()
  marker.fill:SetColorTexture(BRAND[1], BRAND[2], BRAND[3], 1)
  marker:Hide()

  ghost = CreateFrame("Frame", nil, UIParent)
  ghost:SetFrameStrata("TOOLTIP")
  ghost:SetSize(30, 30)
  ghost:EnableMouse(false)
  ghost.icon = ghost:CreateTexture(nil, "OVERLAY")
  ghost.icon:SetAllPoints()
  ghost.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  ghost.icon:SetAlpha(0.85)
  ghost:Hide()

  panel:SetScript("OnUpdate", OnUpdate)
  panel:SetScript("OnHide", function() StopDrag(true) end)
  panel:Hide()
  Keep()
end

-- The window changes its look (ns.Book.SetLook): put these frames away and
-- bring back the other look's, or have B.Build make them. What you're editing,
-- Undo and the selected step stay as they are.
function B.SwitchLook()
  if not panel then return end
  SetLook(ns.Book.On())
  palOffset = 0
  local k = kits[book]
  if not k then panel = nil return end
  panel, list, palette, marker, ghost, nameBox, detail = k.panel, k.list, k.palette, k.marker, k.ghost, k.nameBox, k.detail
  tabButtons, rows, cells = k.tabs, k.rows, k.cells
  B.kit = k
end

function B.ShowSection(key)
  if not TAB[key] then return end
  if drag then StopDrag(true) end
  section, offset, selStep, selLine = key, 0, nil, nil
  Refresh()
end

-- Show this text. `fresh`: another rotation, so Undo starts over.
function B.Load(text, fresh)
  if not panel then return end
  if drag then StopDrag(true) end
  if fresh then offset, selStep, selLine = 0, nil, nil end
  if fresh or not doc or doc:Text() ~= text then undo = {} end   -- typed in the text view since: nothing to undo here
  doc = Doc.New(text)
  nameBox:SetText(doc:Meta("name") or "")
  ReadForms()
  ReadSpells()
  Clamp()
  Refresh()
end

-- Your spells, talents or specialization changed while the window is open.
function B.OnRebuilt()
  if not (panel and doc) or drag then return end
  ReadForms()
  ReadSpells()
  Refresh()
end

function B.SetShown(show) if panel then panel:SetShown(show) end end

-- A new rotation to fill in, for the specialization you're playing (WoW
-- Forever: like the rotation in use): empty opener and loop, and what
-- Tactara's own rotation has around them (attack, pet, interrupts,
-- defensives) already there.
function B.NewText()
  local class = ns.GetClassToken() or "ANY"
  local specID, specName, like
  if ns.IS_RETAIL then specID, specName = ns.RetailSpec()
  else
    like = ns.activeName and ns.builtin[ns.activeName] and ns.activeName or nil
    for _, r in ipairs(ns.ListRotations(class)) do
      if not like and ns.builtin[r.name] then like = r.name end
    end
    specName = like and like:match("^.- %- (.+)$")
  end
  local base = specName and ("My " .. specName) or "My rotation"
  local name, n = base, 1
  while ns.GetRotationText(name) do n = n + 1; name = base .. " " .. n end
  local from
  for _, r in ipairs(ns.ListRotations(class)) do
    if ns.builtin[r.name] and (specID and r.spec == specID or like == r.name) then from = Doc.New(ns.builtin[r.name]) break end
  end
  local L = { "name: " .. name, "class: " .. class }
  if specID then L[#L + 1] = "spec: " .. specID end
  local function copy(sec, empty)
    L[#L + 1] = ""
    L[#L + 1] = "[" .. sec .. "]"
    local count = 0
    for _, step in ipairs(from and from:Steps(sec) or {}) do
      local line = step.lines[1]
      L[#L + 1] = line.cmd .. ((line.tail or "") ~= "" and (" " .. line.tail) or "")
      count = count + 1
    end
    if count == 0 and empty then L[#L + 1] = empty end
  end
  copy("keypress", "/startattack [harm,nodead]")
  for _, sec in ipairs({ "[opener]", "[loop]" }) do L[#L + 1] = ""; L[#L + 1] = sec end
  copy("interrupt")
  copy("defensive")
  return table.concat(L, "\n") .. "\n"
end
