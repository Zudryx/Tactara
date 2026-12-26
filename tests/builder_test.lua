-- The builder view of the /tac window, on a stand-in for the retail client
-- that lays the window out (anchors, sizes) so clicks, drags and drops use
-- real mouse positions. The spellbook is a real one, from /tac probe spells
-- (tests/retail_spells).
--   lua tests/builder_test.lua build/retail/Tactara tests/retail_spells plain|book [file to write the layout to]
--   lua tests/builder_test.lua build/forever/Tactara forever plain|book [file]
-- "forever" plays it as every class of WoW Forever instead, with the spells
-- of tests/class_data.lua (tests/builder_forever.lua has those checks).
-- "book" plays it with the game's spellbook art present, so the window is the
-- open book (Book.lua).
local root, dumps, BOOK, layoutFile = arg[1], arg[2], arg[3] == "book", arg[4]
local FOREVER = dumps == "forever"
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; print("  FAIL: " .. msg) end end

---------------------------------------------------------------------------
-- A spellbook from a dump
---------------------------------------------------------------------------
local function readDump(path)
  local d = { lines = {}, items = {}, names = {}, ids = {} }
  for raw in io.open(path):read("a"):gmatch("[^\n]+") do
    d.class, d.spec, d.specID = d.class, d.spec, d.specID
    local class, spec, id = raw:match("Interface %d+, (%u+) level %d+, specialization (.-) (%d+) %(")
    if class then d.class, d.spec, d.specID = class, spec, tonumber(id) end
    if raw:find("^====") then break end
    local tab = raw:match("^== (.-) ==$")
    if tab then
      d.lines[#d.lines + 1] = { name = tab:gsub(" %(.*$", ""), itemIndexOffset = #d.items, numSpellBookItems = 0,
        specID = tonumber(tab:match("%(spec (%d+)%)")), offSpecID = tonumber(tab:match("%(other spec (%d+)%)")) }
    elseif #d.lines > 0 then
      local name, sid, marks = raw:match("^(.-) %((%d+)%)(.*)$")
      if name then
        sid = tonumber(sid)
        local future = marks:find("not learned") ~= nil
        d.items[#d.items + 1] = { name = name, spellID = sid, actionID = sid, iconID = 100000 + sid,
          itemType = future and 2 or marks:find("flyout") and 4 or 1,
          isPassive = marks:find("passive") ~= nil, isOffSpec = marks:find("other spec") ~= nil }
        d.lines[#d.lines].numSpellBookItems = d.lines[#d.lines].numSpellBookItems + 1
        if not marks:find("other spec") and not future then d.names[name] = d.names[name] or sid end
        d.ids[sid] = name
      end
    end
  end
  -- the talents listed after it: what the game calls taken (also the first
  -- one of a hero tree that wasn't chosen), and which are passive
  d.taken, d.passive = {}, {}
  for raw in (io.open(path):read("a"):match("==== Talents.*") or ""):gmatch("[^\n]+") do
    for name, id, rest in raw:gmatch("([^()]-) %((%d+)%)([^(]*)") do
      id = tonumber(id); name = name:gsub("^choice: ", ""):gsub("^.* OR ", "")
      if rest:find("^ passive") then d.passive[id] = true end
      if raw:find("- taken", 1, true) or raw:find("- took " .. name, 1, true) then d.taken[id] = true end
      d.ids[id] = d.ids[id] or name
    end
  end
  table.insert(d.lines, 1, { name = "General", itemIndexOffset = 0, numSpellBookItems = 0 })
  return d
end
local forever = FOREVER and dofile("tests/builder_forever.lua") or nil
local me = forever and forever.character("WARRIOR", "arms", 60) or readDump(dumps .. "/DEMONHUNTER-Havoc.txt")

---------------------------------------------------------------------------
-- WoW stand-in with a layout
---------------------------------------------------------------------------
local W, H = 1366, 768
local mouse = { x = 0, y = 0, down = false }
local now = 1000
local chat, timers, allFrames = {}, {}, {}
local X = { LEFT = 0, TOPLEFT = 0, BOTTOMLEFT = 0, RIGHT = 1, TOPRIGHT = 1, BOTTOMRIGHT = 1, TOP = 0.5, BOTTOM = 0.5, CENTER = 0.5 }
local Y = { TOP = 1, TOPLEFT = 1, TOPRIGHT = 1, BOTTOM = 0, BOTTOMLEFT = 0, BOTTOMRIGHT = 0, LEFT = 0.5, RIGHT = 0.5, CENTER = 0.5 }

local M = {}
local function new(kind, name, parent)
  local o = setmetatable({ _kind = kind, _name = name, _parent = parent, _points = {}, _scripts = {}, _hooks = {}, _attrs = {},
    _shown = true, _text = "", _enabled = true, _level = parent and (parent._level or 0) + 1 or 0 }, { __index = function(_, k)
      if M[k] then return M[k] end
      if type(k) == "string" and k:find("^%u") then return function() end end
    end })
  allFrames[#allFrames + 1] = o
  return o
end
function M.SetPoint(s, p, a, b, c, d)
  local rel, rp, x, y
  if type(a) == "table" then rel, rp, x, y = a, b or p, c or 0, d or 0
  elseif type(a) == "number" then rel, rp, x, y = s._parent, p, a, b or 0
  else rel, rp, x, y = s._parent, b or p, c or 0, d or 0 end
  s._points[p] = { rel = rel, rp = rp, x = x, y = y }
end
function M.SetAllPoints(s, rel) s._points = {}; s:SetPoint("TOPLEFT", rel or s._parent, "TOPLEFT"); s:SetPoint("BOTTOMRIGHT", rel or s._parent, "BOTTOMRIGHT") end
function M.ClearAllPoints(s) s._points = {} end
function M.SetSize(s, w, h) s._w, s._h = w, h end
function M.SetWidth(s, w) s._w = w end
function M.SetHeight(s, h) s._h = h end
local function rect(s, depth)
  if s == UIParent then return 0, 0, W, H end
  depth = depth or 0
  assert(depth < 40, "anchors go in a circle")
  if s._line then                                          -- from the middle of one frame to the middle of another
    local a, b, w = s._line.from, s._line.to, (s._line.w or 4) / 2
    local al, ab, ar, at = rect(a[1], depth + 1); local bl, bb, br, bt = rect(b[1], depth + 1)
    local x1, y1, x2, y2 = (al + ar) / 2 + a[2], (ab + at) / 2 + a[3], (bl + br) / 2 + b[2], (bb + bt) / 2 + b[3]
    return math.min(x1, x2) - (x1 == x2 and w or 0), math.min(y1, y2) - (y1 == y2 and w or 0), math.max(x1, x2) + (x1 == x2 and w or 0), math.max(y1, y2) + (y1 == y2 and w or 0)
  end
  local w = s._w or (s._kind == "FontString" and 6 * #tostring(s._text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) or 0
  local h = s._h or (s._kind == "FontString" and 12) or 0
  local ex, ey = {}, {}
  for p, a in pairs(s._points) do
    local l, b, r, t = rect(a.rel or UIParent, depth + 1)
    ex[X[p]] = l + (r - l) * X[a.rp] + a.x
    ey[Y[p]] = b + (t - b) * Y[a.rp] + a.y
  end
  local l, r, b, t
  if ex[0] and ex[1] then l, r = ex[0], ex[1] elseif ex[0] then l, r = ex[0], ex[0] + w elseif ex[1] then l, r = ex[1] - w, ex[1]
  else local c = ex[0.5] or 0; l, r = c - w / 2, c + w / 2 end
  if ey[0] and ey[1] then b, t = ey[0], ey[1] elseif ey[1] then b, t = ey[1] - h, ey[1] elseif ey[0] then b, t = ey[0], ey[0] + h
  else local c = ey[0.5] or 0; b, t = c - h / 2, c + h / 2 end
  return l, b, r, t
end
local function visible(s) while s do if not s._shown then return false end s = s._parent end return true end
function M.GetTop(s) local _, _, _, t = rect(s); return t end
function M.GetCenter(s) local l, b, r, t = rect(s); return (l + r) / 2, (b + t) / 2 end
function M.SetValue(s, v) if s._value ~= v then s._value = v; if s._scripts.OnValueChanged then s._scripts.OnValueChanged(s, v) end end end
function M.SetCursorPosition(s, n) s._cursor = n end
function M.GetCursorPosition(s) return s._cursor or 0 end
function M.GetHeight(s) local _, b, _, t = rect(s); return t - b end
function M.GetWidth(s) local l, _, r = rect(s); return r - l end
function M.GetEffectiveScale() return 1 end
function M.GetFrameLevel(s) return s._level end
function M.SetFrameLevel(s, n) s._level = n end
function M.IsMouseOver(s)
  local l, b, r, t = rect(s)
  return mouse.x >= l and mouse.x <= r and mouse.y >= b and mouse.y <= t
end
function M.SetScript(s, k, f) s._scripts[k] = f end
function M.GetScript(s, k) return s._scripts[k] end
function M.HookScript(s, k, f) s._hooks[k] = s._hooks[k] or {}; table.insert(s._hooks[k], f) end
function M.SetAttribute(s, k, v) s._attrs[k] = v end
function M.GetAttribute(s, k) return s._attrs[k] end
function M.SetText(s, t) s._text = tostring(t or ""); if s._kind == "EditBox" and s._scripts.OnTextChanged then s._scripts.OnTextChanged(s, false) end end
function M.GetText(s) return s._text end
function M.GetName(s) return s._name end
function M.IsShown(s) return s._shown end
function M.IsVisible(s) return visible(s) end
function M.Show(s) local was = s._shown; s._shown = true; if not was and s._scripts.OnShow then s._scripts.OnShow(s) end end
function M.Hide(s) local was = s._shown; s._shown = false; if was and s._scripts.OnHide then s._scripts.OnHide(s) end end
function M.SetShown(s, v) if v then s:Show() else s:Hide() end end
function M.Enable(s) s._enabled = true end
function M.Disable(s) s._enabled = false end
function M.SetEnabled(s, v) s._enabled = v and true or false end
function M.IsEnabled(s) return s._enabled end
function M.SetTexture(s, t) s._texture = t; s._color = nil end
function M.SetColorTexture(s, r, g, b, a) s._color = { r, g, b, a or 1 }; s._texture = nil end
function M.SetAlpha(s, a) s._alpha = a end
function M.SetAtlas(s, a, useSize)
  s._texture = a; s._color = nil; s._uv = nil
  local info = useSize and C_Texture and C_Texture.GetAtlasInfo(a)
  if info then s._w, s._h = info.width, info.height end
end
function M.SetTexCoord(s, ...) s._uv = table.concat({ ... }, ",") end
function M.CreateLine(s, _, layer) local t = new("Texture", nil, s); t._layer = layer; t._line = {}; return t end
function M.SetThumbTexture(s, f) s._thumb = new("Texture", nil, s); s._thumb._texture = f; s._thumb._w, s._thumb._h = 0, 0 end      -- no size until it's loaded, like the game
function M.GetThumbTexture(s) return s._thumb end
function M.SetThickness(s, w) s._line.w = w end
function M.SetStartPoint(s, p, rel, x, y) s._line.from = { rel, x or 0, y or 0 } end
function M.SetEndPoint(s, p, rel, x, y) s._line.to = { rel, x or 0, y or 0 } end
function M.SetParent(s, p) s._parent = p end
function M.SetMaxLines(s, n) s._lines = n end
function M.CreateMaskTexture(s) return new("MaskTexture", nil, s) end
function M.SetDesaturated(s, v) s._gray = v end
function M.SetTextColor(s, r, g, b) s._tc = { r, g, b } end
function M.SetJustifyH(s, j) s._just = j end
function M.GetFont() return "font", 12 end
function M.GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function M.GetVerticalScroll() return 0 end
function M.GetVerticalScrollRange() return 0 end
function M.CreateTexture(s, _, layer) local t = new("Texture", nil, s); t._layer = layer; return t end
function M.CreateFontString(s, _, layer, font) local t = new("FontString", nil, s); t._layer = layer; t._font = font; return t end
function M.CreateAnimationGroup(s) return new("AnimationGroup", nil, s) end
function M.CreateAnimation(s) return new("Animation", nil, s) end

function CreateFrame(kind, name, parent, template)
  local f = new(kind, name, parent)
  f._template = template
  if name then _G[name] = f end
  if template == "PortraitFrameTemplate" then rawset(f, "TopTileStreaks", new("Texture", nil, f)) end
  if template and template:find("TabButtonTemplate") then
    for _, k in ipairs({ "Text", "Left", "LeftActive" }) do rawset(f, k, new(k == "Text" and "FontString" or "Texture", nil, f)) end
    rawset(f, "SetText", function(s, txt) s._text = txt; s.Text._text = txt end)
  end
  return f
end
function PanelTemplates_TabResize(tab, padding) tab:SetWidth(6 * #tab._text + 20 + (padding or 0)) end
function PanelTemplates_SelectTab(tab) tab._selected = true end
function PanelTemplates_DeselectTab(tab) tab._selected = false end
UIParent = new("Frame", "UIParent")
Minimap = new("Frame", "Minimap", UIParent); Minimap.GetCenter = function() return 100, 100 end
UIErrorsFrame = new("Frame", "UIErrorsFrame", UIParent)
GameTooltip = new("GameTooltip", "GameTooltip", UIParent)
local tip = {}
GameTooltip.SetOwner = function() tip = {} end
GameTooltip.AddLine = function(_, t) tip[#tip + 1] = t end
GameTooltip.SetSpellByID = function(_, id) tip[#tip + 1] = "spell " .. id end
ChatFontNormal = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
C_Timer = { After = function(_, f) timers[#timers + 1] = f end, NewTicker = function() return { Cancel = function() end } end }
local function runTimers() local n = 0; while #timers > 0 and n < 200 do n = n + 1; table.remove(timers, 1)() end end
SlashCmdList, UISpecialFrames = {}, {}
function GetTime() return now end
function InCombatLockdown() return false end
function UnitAffectingCombat() return false end
function UnitClass() return me.class, me.class, 1 end
function UnitName() return "Tester" end
function UnitLevel() return me.level or 80 end
function UnitExists() return false end
function UnitCanAttack() return false end
function UnitIsDead() return false end
function GetCVarBool() return true end
function GetBindingKey() end
function GetCursorPosition() return mouse.x, mouse.y end
function IsMouseButtonDown() return mouse.down end
local shift = false
function IsShiftKeyDown() return shift end
function IsControlKeyDown() return false end
function IsAltKeyDown() return false end
function SetOverrideBindingClick() end
function ClearOverrideBindings() end
function SecureHandlerWrapScript() end
function SecureCmdOptionParse() return "0" end
function GetMacroIndexByName() return 0 end
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
function GetBuildInfo()
  if FOREVER then return "1.60.1", "71619", "Dec 2026", 16001 end
  return "12.1.7", "71586", "Dec 2026", 120107
end
function GetSpecialization() return 1 end
function GetSpecializationInfo() return me.specID, me.spec, "", 1, "DAMAGER" end
Enum = { SpellBookItemType = { Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 }, SpellBookSpellBank = { Player = 0 } }
C_SpellBook = {
  FindSpellBookSlotForSpell = function(name) if me.names[name] then return 1, 0 end end,
  GetNumSpellBookSkillLines = function() return #me.lines end,
  GetSpellBookSkillLineInfo = function(i) return me.lines[i] end,
  GetSpellBookItemInfo = function(i) return me.items[i] or { itemType = 1 } end,
}
local HELPFUL = { ["Immolation Aura"] = true, Metamorphosis = true, Blur = true, Darkness = true, ["Spectral Sight"] = true }
C_Spell = {
  GetSpellTexture = function(s)
    if type(s) == "number" then return 100000 + s end
    return me.names[s] and 100000 + me.names[s] or nil
  end,
  GetSpellName = function(id) return me.ids[id] end,
  GetSpellInfo = function(s) if me.names[s] then return { spellID = me.names[s], name = s } end end,
  IsSpellHarmful = function(s) return not HELPFUL[s] end,
}
C_UnitAuras = {}
if BOOK then
  -- the art's real proportions: a page is square, the ribbon a little over half of one high
  local ATLAS = { ["spellbook-background-evergreen-left"] = { 806, 805 }, ["spellbook-background-evergreen-right"] = { 806, 805 },
    ["spellbook-background-evergreen-header"] = { 1612, 54 }, ["spellbook-background-evergreen-ribbon"] = { 160, 480 } }
  if FOREVER then ATLAS = { ["spellbook-Page-Left-C60"] = { 574, 702 }, ["spellbook-Page-Right-C60"] = { 574, 702 },
    -- the talent window's (sizes from a screenshot of it)
    ["Talents-Background-c60"] = { 1212, 701 }, ["Talents-Square-Box-c60"] = { 122, 36 }, ["Talents-Main-Ring-c60"] = { 43, 43 },
    ["talents-main-ring-box-c60"] = { 22, 18 }, ["Talents-small-divider-c60"] = { 332, 56 }, ["Talents-divider-left-c60"] = { 600, 50 },
    ["Talents-divider-right-c60"] = { 600, 50 }, ["Talents-divider-vertical-c60"] = { 4, 510 } }
    for _, c in ipairs({ "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid" }) do ATLAS["talent-background-" .. c] = { 1212, 595 } end
    for _, c in ipairs({ "yellow", "green", "gray", "locked", "red", "shadow" }) do ATLAS["talents-node-square-" .. c] = { 40, 40 } end
    for _, c in ipairs({ "alliance", "horde" }) do ATLAS["charactercreate-icon-" .. c] = { 100, 120 } end
    UnitFactionGroup = function() local f = os.getenv("FACTION") or "Alliance"; return f, f end
    for _, c in ipairs({ "yellow", "gray", "locked" }) do ATLAS["talents-arrow-head-" .. c] = { 10, 9 } end
  end
  C_Texture = { GetAtlasInfo = function(n) local a = ATLAS[n]; return a and { width = a[1], height = a[2], leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } or nil end }
  SPELLBOOK_FONT_COLOR = { GetRGB = function() return 0.25, 0.12, 0.02 end }
end
local cursor
function GetCursorInfo() if cursor then return table.unpack(cursor) end end
function CursorHasSpell() return cursor ~= nil and cursor[1] == "spell" end
function ClearCursor() cursor = nil end

---------------------------------------------------------------------------
-- The mouse
---------------------------------------------------------------------------
local function at(region, fx, fy)                          -- fx, fy: 0-1 from the left and the top
  local l, b, r, t = rect(region)
  mouse.x, mouse.y = l + (r - l) * (fx or 0.5), t - (t - b) * (fy or 0.5)
end
local function click(b, button)
  check(visible(b), "clicking something hidden")
  now = now + 1
  at(b)
  b._scripts.OnClick(b, button or "LeftButton")
end
local function hover(b) at(b); b._scripts.OnEnter(b); return table.concat(tip, "\n") end

local ns = {}
for line in io.open(root .. "/Tactara.toc"):read("a"):gmatch("[^\r\n]+") do
  if not line:find("^##") and line:find("%.lua$") then
    assert(loadfile(root .. "/" .. line:gsub("\\", "/")))("Tactara", ns)
  end
end
ns.eventFrame._scripts.OnEvent(ns.eventFrame, "ADDON_LOADED", "Tactara"); runTimers()
ns.eventFrame._scripts.OnEvent(ns.eventFrame, "PLAYER_LOGIN"); runTimers()
local Doc = ns.RotationDoc
-- the builder, with the parts of the look that's up (ns.Builder.kit)
local B = setmetatable({}, { __index = function(_, k)
  local kit = ns.Builder.kit
  if k == "how" then return kit.palette.how elseif k == "pageNext" then return kit.palette.next elseif k == "pagePrev" then return kit.palette.prev end
  return kit and kit[k] or ns.Builder[k]
end })
local function win() return ns.Book.On() and TactaraEditorBook or TactaraEditor end
local function textBox() return ns.Book.On() and TactaraEditorBookText or TactaraEditorText end
local function textScroll() return ns.Book.On() and TactaraEditorBookScroll or TactaraEditorScroll end
local function tick() now = now + 0.1; B.panel._scripts.OnUpdate(B.panel, 0.1) end
-- press on `from`, move to a point on `to`, let go
local function drag(from, to, fx, fy)
  check(visible(from), "dragging something hidden")
  now = now + 1
  at(from); mouse.down = true
  from._scripts.OnDragStart(from)
  tick()
  at(to, fx, fy)
  tick()
  mouse.down = false
  from._scripts.OnDragStop(from)
  if from._scripts.OnClick then from._scripts.OnClick(from, "LeftButton") end   -- the same mouse-up must not count as a click
end

local editText = function() return textBox()._text end
local function steps(sec)                                  -- "2x Eye Beam > Blade Dance"
  local out = {}
  for _, st in ipairs(Doc.New(editText()):Steps(sec)) do
    local l = {}
    for _, line in ipairs(st.lines) do l[#l + 1] = line.cmd:gsub("^/cast ", "") end
    out[#out + 1] = (Doc.HasWeights(sec) and st.weight .. "x " or "") .. table.concat(l, " > ")
  end
  return out
end
local function cell(name) for _, c in ipairs(B.cells) do if c._shown and c.spell and c.spell.name == name then return c end end end

local function view(v)                                     -- switch views the way each look does it
  if ns.Book.On() then click(ns.Book.views[v]) else click(ns.Editor.buttons.view) end
end

-- nothing sticks out of the window or lies on something else
local function inside(a, b, what)
  local l, bo, r, t = rect(a)
  local L, BO, R, T = rect(b)
  check(l >= L - 0.5 and r <= R + 0.5 and bo >= BO - 0.5 and t <= T + 0.5, what .. (" sticks out: %.0f,%.0f-%.0f,%.0f of %.0f,%.0f-%.0f,%.0f"):format(l, bo, r, t, L, BO, R, T))
end
local function apart(list, what)
  for i = 1, #list do
    for j = i + 1, #list do
      local l, b, r, t = rect(list[i]); local L, BO, R, T = rect(list[j])
      check(r <= L + 0.5 or R <= l + 0.5 or t <= BO + 0.5 or T <= b + 0.5, ("%s: %d and %d overlap"):format(what, i, j))
    end
  end
end
local function layout()
  local book = ns.Book.On()
  for i, row in ipairs(B.rows) do
    inside(row, B.panel, "row " .. i)
    apart({ row.num, row.main, row.name, row.arrow, row.falls[1], row.falls[2], row.falls[3], row.falls[4], row.more, row.minus, row.weight, row.plus, row.close }, "row " .. i)
  end
  local areas = { B.detail, B.nameBox, B.panel.undo, B.how }
  if book then
    for _, n in ipairs({ "save", "use", "delete", "preview", "selectall" }) do if n ~= "selectall" then areas[#areas + 1] = ns.Editor.buttons[n] end end
    areas[#areas + 1] = B.pageNext; areas[#areas + 1] = B.pagePrev
    areas[#areas + 1] = ns.Editor.buttons.look
  end
  for _, r in ipairs(B.rows) do areas[#areas + 1] = r end
  for _, c in ipairs(B.cells) do inside(c, B.panel, "spell"); areas[#areas + 1] = c end
  for _, t in pairs(B.tabs) do inside(t, book and win() or B.panel, "tab"); areas[#areas + 1] = t end
  apart(areas, "builder areas")
  if book then
    -- nothing you read or click on the left page is under the ribbon
    local pageL = rect(win().pages)
    for i, row in ipairs(B.rows) do local _, _, r = rect(row); check(r - pageL <= 498, "row " .. i .. " stays clear of the ribbon: " .. r - pageL) end
    for i, c in ipairs(B.cells) do local _, _, r = rect(c.name); check(r - pageL <= 1034, "spell name " .. i .. " stays on the page: " .. r - pageL) end
    -- the Rotations view: its own things, and none of the builder's
    view("text")
    check(visible(textBox()) and not visible(B.panel) and visible(ns.Editor.listItems[1]), "the Rotations tab")
    local E = ns.Editor.buttons
    local both = { E.new, E.import, E.auto, E.keyMain, E.keyAoE, E.keyInt, E.highlight, E.save, E.use, E.delete, E.preview, E.selectall, textScroll() }
    inside(E.look, win(), "look button")
    for _, it in ipairs(ns.Editor.listItems) do both[#both + 1] = it end
    for i, r in ipairs(both) do inside(r, win().pages, "rotations view " .. i) end
    apart(both, "rotations view")
    view("builder")
    check(visible(B.panel) and not visible(ns.Editor.listItems[1]) and not visible(E.new), "and back to the Builder tab")
  end
  apart(book and { B.panel } or { B.panel, ns.Editor.buttons.view, ns.Editor.buttons.settings, ns.Editor.buttons.save, ns.Editor.buttons.preview, ns.Editor.buttons.new, ns.Editor.buttons.selectall,
    not ns.IS_RETAIL and ns.Editor.buttons.talents or ns.Editor.buttons.look, ns.Editor.buttons.look and not ns.IS_RETAIL and ns.Editor.buttons.look or nil }, "window")
end

-- the window as it is now, one line per thing on it (layoutFile)
local function WriteLayout(window)
  window = window or win()
  local out = io.open(layoutFile, "w")
  for _, f in ipairs(allFrames) do
    if f ~= UIParent and visible(f) and f._layer ~= "HIGHLIGHT" then
      local top, inWindow = f, false
      while top do if top == window then inWindow = true end top = top._parent end
      if inWindow then
        local l, b, r, t = rect(f)
        local c = f._color or f._tc or {}
        local tex = type(f._texture) == "number" and me.ids[f._texture - 100000] or f._texture or ""
        out:write(table.concat({ f._kind, f._layer or "", f._level, ("%.1f\t%.1f\t%.1f\t%.1f"):format(l, H - t, r, H - b),
          c[1] and table.concat(c, ",") or "", tostring(tex), f._gray and "gray" or "", f._just or "", f._font or "", f._template or "",
          (tostring(f._text):gsub("[\t\n]", " ")) }, "\t") .. "\n")
      end
    end
  end
  out:close()
end

if FOREVER then
  forever.run({ ns = ns, B = B, Doc = Doc, BOOK = BOOK, check = check, visible = visible, rect = rect, click = click, drag = drag, view = view,
    layout = layout, win = win, textBox = textBox, editText = editText, steps = steps, cell = cell, runTimers = runTimers,
    allFrames = allFrames, chat = chat, play = function(who) me = who end, writeLayout = layoutFile and WriteLayout or nil })
  if fails == 0 then print(("BUILDER TEST PASSED (WoW Forever, %s look, 9 classes)"):format(BOOK and "book" or "plain")) os.exit(0) end
  print(fails .. " FAILURE(S)"); os.exit(1)
end

---------------------------------------------------------------------------
-- Opening it
---------------------------------------------------------------------------
SlashCmdList.TACTARA(""); runTimers()
check(win() and visible(win()), "the window opens")
check(ns.Book.On() == BOOK, "the open book when the art is there, the plain window when not")
check(ns.activeName == "Demon Hunter - Havoc", "Havoc's rotation is active: " .. tostring(ns.activeName))
check(visible(B.panel) and not visible(textBox()), "retail opens in the builder view")
local original = ns.builtin["Demon Hunter - Havoc"]
check(editText() == original, "opening it changes nothing")
check(B.nameBox._text == "Demon Hunter - Havoc", "the name is shown")
check(visible(B.rows[8]) and B.rows[1].name._text == "The Hunt", "the loop's steps are listed: " .. B.rows[1].name._text)
check(B.rows[1].weight._text == "1x" and B.rows[2].weight._text == "3x", "weights of the first two steps")
check(B.rows[7].name._text == "Felblade" and visible(B.rows[7].falls[1]) and not visible(B.rows[7].falls[2]), "one fallback on Felblade's step")
for _, s in ipairs({ "Eye Beam", "Blade Dance", "Metamorphosis", "Throw Glaive", "Felblade" }) do check(cell(s), s .. " is in the spell list") end
for _, s in ipairs({ "Demon Spikes", "Demon Blades", "Fracture" }) do check(not cell(s), s .. " (passive or another specialization's) isn't") end
check(B.cells[1].spell.name == "Blade Dance", "the specialization's spells come first: " .. B.cells[1].spell.name)

layout()

---------------------------------------------------------------------------
-- A rotation from scratch
---------------------------------------------------------------------------
if BOOK then view("text") end
click(ns.Editor.buttons.new)
check(visible(B.panel), "New opens in the builder")
check(B.nameBox._text == "My Havoc", "New makes one for the specialization: " .. B.nameBox._text)
local fresh = ns.Parse(editText())
check(fresh.spec == 577 and fresh.meta.class == "DEMONHUNTER" and #fresh.sections.loop == 0, "New: spec, class and an empty loop")
check(#fresh.sections.interrupt == 2 and #fresh.sections.defensive == 2 and #fresh.sections.keypress == 1, "New: interrupts and defensives are filled in")
check(B.rows[1].add._shown and B.rows[1].add._text:find("first step"), "an empty list says what to do")
click(cell("Eye Beam")); click(cell("Blade Dance")); click(cell("Metamorphosis"))
check(table.concat(steps("loop"), ", ") == "1x Eye Beam, 1x Blade Dance, 1x [@player] Metamorphosis",
  "clicks add steps in order, Metamorphosis at your feet like Tactara's own: " .. table.concat(steps("loop"), ", "))
shift = true; click(cell("Chaos Strike")); shift = false
check(steps("loop")[3] == "1x [@player] Metamorphosis > Chaos Strike", "shift-click adds a fallback: " .. steps("loop")[3])
click(B.rows[1].plus); click(B.rows[1].plus); click(B.rows[2].plus); click(B.rows[2].minus); click(B.rows[2].minus)
check(steps("loop")[1] == "3x Eye Beam" and steps("loop")[2] == "1x Blade Dance", "plus and minus: " .. table.concat(steps("loop"), ", "))

-- drags: from the spells between two steps, onto a step, onto a fallback, past the end
drag(cell("Felblade"), B.rows[2], 0.4, 0.1)
check(steps("loop")[2] == "1x Felblade", "dropped above step 2: " .. table.concat(steps("loop"), ", "))
drag(cell("Throw Glaive"), B.rows[2], 0.4, 0.5)
check(steps("loop")[2] == "1x Felblade > Throw Glaive", "dropped on step 2: a fallback: " .. steps("loop")[2])
drag(cell("Chaos Strike"), B.rows[2].falls[1])
check(steps("loop")[2] == "1x Felblade > Chaos Strike > Throw Glaive", "dropped on a fallback: goes before it: " .. steps("loop")[2])
drag(cell("The Hunt"), B.rows[5], 0.5, 0.5)
check(#steps("loop") == 5 and steps("loop")[5] == "1x The Hunt", "dropped on the last, empty row: a new last step")
drag(cell("The Hunt"), win(), 0.02, 0.5)
check(#steps("loop") == 5, "dropped outside: nothing")
-- steps and fallbacks
drag(B.rows[5], B.rows[1], 0.5, 0.2)
check(steps("loop")[1] == "1x The Hunt" and steps("loop")[2] == "3x Eye Beam", "a step dragged to the top: " .. table.concat(steps("loop"), ", "))
drag(B.rows[1].main, B.rows[3], 0.5, 0.9)
check(steps("loop")[3] == "1x The Hunt" and steps("loop")[1] == "3x Eye Beam", "and by its icon, below step 3: " .. table.concat(steps("loop"), ", "))
drag(B.rows[2].falls[2], B.rows[1], 0.5, 0.5)
check(steps("loop")[1] == "3x Eye Beam > Throw Glaive" and steps("loop")[2] == "1x Felblade > Chaos Strike", "a fallback to another step: " .. table.concat(steps("loop"), ", "))
drag(B.rows[1].falls[1], B.rows[2], 0.5, 0.05)
check(steps("loop")[1] == "3x Eye Beam" and steps("loop")[2] == "1x Throw Glaive", "a fallback between steps: a step of its own: " .. table.concat(steps("loop"), ", "))
drag(B.rows[2], B.cells[3])
check(steps("loop")[2] == "1x Felblade > Chaos Strike", "a step dragged back to the spells is taken out: " .. table.concat(steps("loop"), ", "))
-- the drag's own frame never hears the button come up: it still ends
at(cell("Felblade")); mouse.down = true; cell("Felblade")._scripts.OnDragStart(cell("Felblade")); tick()
at(B.rows[1], 0.5, 0.5); tick(); mouse.down = false; tick(); tick()
check(steps("loop")[1] == "3x Eye Beam > Felblade", "a drag ends when the button is up: " .. steps("loop")[1])
-- right-click
click(B.rows[1].falls[1], "RightButton")
check(steps("loop")[1] == "3x Eye Beam", "right-click takes a fallback out")
click(B.rows[2].main, "RightButton")
check(steps("loop")[2] == "1x Chaos Strike", "right-click on the step's own spell: its fallback takes over: " .. steps("loop")[2])
local before = editText()
click(B.rows[2].close)
check(#steps("loop") == 4, "x takes the whole step out")
click(B.panel.undo); check(editText() == before, "Undo brings it back")
if BOOK then
  check(ns.Book.Ink("|cffaaaaaaA|r |cff123456B|r") == "|cff2a1506A|r |cff123456B|r", "light colors become inks on paper")
  check(not win().TopTileStreaks._shown, "the plain window's stripes are off")
  local function tabNames() local n = {}; for _, t in ipairs(ns.Book.Tabs()) do n[#n + 1] = t[2] end return table.concat(n, " ") end
  check(tabNames() == "Builder Rotations Settings" and not ns.Book.views.talents, "retail's tabs: no talent planner yet: " .. tabNames())
  ns.IS_RETAIL = false
  check(tabNames() == "Builder Rotations Talents Settings", "WoW Forever's book links to the talent planner: " .. tabNames())
  ns.IS_RETAIL = true
  -- the gold frame hangs out of the button like Blizzard's (11 left, 7 below, on 40)
  local l, bo = rect(B.rows[1].main); local gl, gb = rect(B.rows[1].main.gold)
  check(math.abs((l - gl) - 32 * 11 / 40) < 0.1 and math.abs((bo - gb) - 32 * 7 / 40) < 0.1, "the icon frame's ornament hangs outside")
end
for _ = 1, 60 do B.Undo() end
check(#steps("loop") == 0 and not B.panel.undo._enabled, "Undo goes back to the start")

-- a spell from the game's own spellbook or bars
cursor = { "spell", 12, "spell", 258920, nil }
at(B.rows[1], 0.5, 0.5); tick()
B.rows[1]._scripts.OnReceiveDrag(B.rows[1])
check(steps("loop")[1] == "1x Immolation Aura" and cursor == nil, "a spell from the game's spellbook: " .. tostring(steps("loop")[1]))
cursor = { "spell", 12, "spell", 452497, 198013 }          -- Abyssal Gaze: goes in as Eye Beam
at(B.rows[2], 0.5, 0.5); B.rows[2]._scripts.OnClick(B.rows[2], "LeftButton")
check(steps("loop")[2] == "1x Eye Beam", "a changed spell goes in under its base name: " .. tostring(steps("loop")[2]))
chat = {}; cursor = { "item", 1, "link" }
B.rows[1]._scripts.OnReceiveDrag(B.rows[1])
check(#steps("loop") == 2 and cursor and chat[1] and chat[1]:find("Only spells"), "an item stays on the cursor, with a note")
cursor = nil

-- a first step that can't start a fight is pointed out
ns.Editor.OnRebuilt(); runTimers()
local function status() for _, f in ipairs(allFrames) do if f._kind == "FontString" and tostring(f._text):find("At your level", 1, true) then return f._text end end return "" end
check(status():find("Immolation Aura may not start a fight", 1, true), "warns about a first step that can't start a fight: " .. status())
B.AddFallback("Felblade", 1); runTimers()
check(status():find("may not start a fight", 1, true), "an attack behind it doesn't help: it isn't tried while the first is on cooldown")
B.Undo()
click(B.tabs.opener); click(cell("Felblade")); runTimers()
check(not status():find("may not start", 1, true), "no warning with an attack first: " .. status())

---------------------------------------------------------------------------
-- The other lists, both views, saving
---------------------------------------------------------------------------
click(B.tabs.aoe)
check(B.panel.copy._shown, "an empty AoE list offers the Loop's steps")
click(B.panel.copy)
check(#steps("aoe") == 2 and not B.panel.copy._shown, "and copies them")
click(B.rows[1].main); click(B.detail.aim)
check(steps("aoe")[1] == "1x [@cursor] Immolation Aura", "where a spell lands: at the mouse: " .. steps("aoe")[1])
click(B.detail.aim); check(steps("aoe")[1] == "1x [@player] Immolation Aura", "at your feet")
click(B.detail.aim); check(steps("aoe")[1] == "1x Immolation Aura", "and back to normal")
click(B.tabs.defensive)
click(B.rows[1].main); click(B.detail.more); click(B.detail.more); click(B.detail.less)
check(editText():find("/cast Blur @health 55\n", 1, true), "a defensive's health check")
click(cell("Chaos Nova"))
check(editText():find("/cast Blur @health 55\n/cast Chaos Nova @health 50\n", 1, true), "a new defensive gets one too")
check(not visible(B.rows[1].minus) and not visible(B.detail.aim), "no weights or landing spots for defensives")

view("text")
check(visible(textBox()) and not visible(B.panel) and TactaraDB.editorView == "text", "Text view")
local typed = editText():gsub("%[loop%]", "# my own note\n[loop]\n2x /cast Chaos Strike @if Felblade")
textBox()._text = typed
textBox()._scripts.OnTextChanged(textBox(), true); runTimers()
view("builder")
check(visible(B.panel) and editText() == typed, "back to the builder with what was typed")
click(B.tabs.loop)
check(B.rows[1].name._text == "Chaos Strike" and B.rows[1].weight._text == "2x", "the typed step is there")
click(B.rows[1].plus)
check(editText() == (typed:gsub("2x /cast Chaos Strike", "3x /cast Chaos Strike")), "a change in the builder only touches that line")
B.nameBox._text = "Zapper"; B.nameBox._scripts.OnTextChanged(B.nameBox, true)
click(ns.Editor.buttons.save); runTimers()
check(TactaraDB.rotations["Zapper"] and TactaraDB.rotations["Zapper"]:find("# my own note", 1, true), "saved under its new name")
click(ns.Editor.buttons.use); runTimers()
check(ns.activeName == "Zapper" and #ns.compiled.main.steps > 0, "and in use: " .. tostring(ns.activeName))
check(TactaraDB.rotations["Demon Hunter - Havoc"] == nil and ns.GetRotationText("Demon Hunter - Havoc") == original, "Tactara's own rotation is untouched")

---------------------------------------------------------------------------
-- The other look, on the spot
---------------------------------------------------------------------------
if not BOOK then
  check(not ns.Editor.buttons.look, "no button for a look the game has no art for")
  ns.Book.SetLook("book"); check(not ns.Book.On() and visible(TactaraEditor) and not TactaraEditorBook, "and nothing switches")
  TactaraDB.windowLook = nil
else
  local E = ns.Editor
  E.Select("Demon Hunter - Havoc")
  check(E.buttons.look._text == "Plain look" and visible(E.buttons.look), "the book offers the plain window")
  click(B.tabs.loop); click(cell("Felblade")); click(B.rows[2].main)
  local edited, bookWin = editText(), win()
  local row2, step2 = B.rows[2].name._text, B.rows[2].step
  bookWin:ClearAllPoints(); bookWin:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 650, 390)
  click(E.buttons.look); runTimers()
  check(not ns.Book.On() and win() == TactaraEditor and visible(TactaraEditor) and not visible(bookWin), "one click: the plain window instead of the book")
  check(TactaraDB.windowLook == "plain", "and it's remembered")
  local x, y = TactaraEditor:GetCenter(); check(x == 650 and y == 390, "in the same place: " .. x .. ", " .. y)
  check(editText() == edited and editText() ~= original and visible(B.panel), "with the changes that weren't saved")
  check(B.rows[2].name._text == row2 and B.rows[2].step == step2 and B.rows[2].sel._shown and B.nameBox._text == "Demon Hunter - Havoc", "the same list and the same selected step")
  check(B.rows[2].name._tc[1] == 1 and not B.rows[2].name._text:find("|c"), "in light writing on dark")
  E.OnRebuilt(); runTimers(); layout()
  click(B.panel.undo); check(editText() == original, "Undo still knows what you did in the book")
  click(cell("Throw Glaive")); check(steps("loop")[step2 + 1] == "1x Throw Glaive", "adding works in the plain window: " .. table.concat(steps("loop"), ", "))
  at(B.rows[1]); for _ = 1, 9 do B.rows[1]._parent._scripts.OnMouseWheel(B.rows[1]._parent, 1) end
  drag(cell("Blade Dance"), B.rows[1], 0.5, 0.1); check(steps("loop")[1] == "1x Blade Dance", "and dragging: " .. steps("loop")[1])
  -- the text view, and back to the book
  view("text"); check(visible(TactaraEditorText) and not visible(B.panel), "the plain window's text view")
  TactaraEditorText._cursor = 40; edited = editText()
  local made = #allFrames
  check(E.buttons.look._text == "Book look", "the plain window offers the book")
  click(E.buttons.look); runTimers()
  check(ns.Book.On() and win() == bookWin and visible(bookWin) and not visible(TactaraEditor) and TactaraDB.windowLook == "book", "back to the book")
  check(visible(TactaraEditorBookText) and not visible(B.panel) and editText() == edited and TactaraEditorBookText._cursor == 40, "on the same view, text and cursor")
  check(#allFrames == made, "the book is the one from before, not a new one")
  view("builder"); check(steps("loop")[1] == "1x Blade Dance" and B.rows[1].name._text == "Blade Dance", "the builder shows it too")
  layout()
  for _ = 1, 4 do click(E.buttons.look) end; runTimers()
  check(#allFrames == made and ns.Book.On() and editText() == edited, "back and forth makes nothing new and loses nothing")
  -- a new rotation that isn't saved yet stays one
  view("text"); click(E.buttons.new); click(cell("Eye Beam")); click(E.buttons.look); runTimers()
  local function shows(txt) for _, f in ipairs(allFrames) do if f._kind == "FontString" and visible(f) and tostring(f._text):find(txt, 1, true) then return true end end end
  check(B.nameBox._text == "My Havoc" and shows("New rotation (not saved yet)") and not E.buttons.use._enabled, "a new, unsaved rotation is still that")
  -- closed: the settings page and the command
  E.Toggle(); check(not visible(win()), "closed")
  SlashCmdList.TACTARA("window"); check(ns.Book.On() and not visible(TactaraEditorBook) and not visible(TactaraEditor), "/tac window switches without opening it")
  ns.Book.SetLook("plain"); ns.Book.SetLook("plain"); check(not ns.Book.On(), "the settings page")
  SlashCmdList.TACTARA("window book"); check(ns.Book.On(), "/tac window book")
  SlashCmdList.TACTARA(""); runTimers(); check(visible(TactaraEditorBook) and B.nameBox._text == "My Havoc", "and it opens in that look")
  E.Select("Zapper"); click(B.tabs.loop)
end

-- your Havoc rotation waits while you play another specialization
me.specID, me.spec = 581, "Vengeance"
ns.Rebuild("test")
check(ns.activeName == "Demon Hunter - Vengeance", "another specialization: its own rotation: " .. tostring(ns.activeName))
me.specID, me.spec = 577, "Havoc"
ns.Rebuild("test")
check(ns.activeName == "Zapper", "back in Havoc: your choice again: " .. tostring(ns.activeName))

-- a talent learned with the window open shows up in the spells
for _, it in ipairs(me.items) do if it.name == "Fel Rush" then it.itemType = 2 end end
ns.Rebuild("test"); ns.Editor.OnRebuilt(); check(not cell("Fel Rush"), "a spell you lost leaves the list")
for _, it in ipairs(me.items) do if it.name == "Fel Rush" then it.itemType = 1 end end
ns.Rebuild("test"); ns.Editor.OnRebuilt(); check(cell("Fel Rush"), "and comes back")

-- scrolling a long list: wheel, and holding a drag over the edge
ns.Editor.Select("Demon Hunter - Havoc")
for _ = 1, 6 do click(cell("Felblade")) end
check(B.rows[8].step > 8, "a new last step scrolls into view")
local list = B.rows[1]._parent
list._scripts.OnMouseWheel(list, 20); check(B.rows[1].step == 1, "wheel up to the top")
at(cell("Eye Beam")); mouse.down = true; cell("Eye Beam")._scripts.OnDragStart(cell("Eye Beam"))
at(B.rows[8], 0.5, 0.95); for _ = 1, 20 do tick() end
check(B.rows[1].step > 3, "holding a drag at the bottom scrolls down: " .. B.rows[1].step)
B.panel:Hide(); mouse.down = false; B.panel:Show()
check(not ns.activeName:find("Eye"), "hiding the window drops the drag")
check(hover(B.rows[1].main):find("Right%-click"), "a step says what you can do with it")
check(hover(B.cells[1]):find("Shift%-click"), "and so does a spell")
-- more spells than fit: the book turns pages, the plain window scrolls
do
  local had = #me.items
  me.lines[#me.lines + 1] = { name = "Test", itemIndexOffset = had, numSpellBookItems = 40, specID = 577 }
  for i = 1, 40 do me.items[had + i] = { name = "Test spell " .. i, spellID = 900000 + i, iconID = 1, itemType = 1 } end
  ns.Editor.OnRebuilt()
  local first = B.cells[1].spell.name
  if BOOK then
    check(visible(B.pageNext) and not B.pagePrev._enabled, "page arrows show")
    click(B.pageNext); check(B.cells[1].spell.name ~= first and B.pagePrev._enabled, "next page")
    click(B.pageNext); check(not B.pageNext._enabled, "the last page")
    click(B.pagePrev); click(B.pagePrev); check(B.cells[1].spell.name == first, "and back to the first")
  else
    local pal = B.cells[1]._parent
    pal._scripts.OnMouseWheel(pal, -1); check(B.cells[1].spell.name ~= first, "the wheel scrolls the spells")
    pal._scripts.OnMouseWheel(pal, 5); check(B.cells[1].spell.name == first, "and back")
  end
  me.lines[#me.lines] = nil
  for i = 1, 40 do me.items[had + i] = nil end
  ns.Editor.OnRebuilt()
end

---------------------------------------------------------------------------
-- Havoc's helper mid-fight: the best skill that's ready and affordable, not
-- the key's next step
---------------------------------------------------------------------------
do
  TactaraCharDB.active = "auto"
  ns.Rebuild("test")
  local cd, poor = {}, {}
  C_Spell.GetSpellCooldown = function(s) return { isActive = cd[s] == true, startTime = 0, duration = 0 } end
  C_Spell.IsSpellUsable = function(s) return not poor[s], poor[s] == true end
  local realCombat, realExists, realAttack = InCombatLockdown, UnitExists, UnitCanAttack
  InCombatLockdown = function() return true end
  UnitExists = function(u) return u == "target" end
  UnitCanAttack = function() return true end
  now = now + 60
  local comp = ns.compiled.main
  check(ns.HelperUsesPriority(comp), "Havoc's helper has its own priorities")
  local function first() now = now + 1; return (ns.PriorityCandidates(comp, 3))[1] end
  check(first() == "The Hunt", "everything ready: The Hunt: " .. tostring(first()))
  cd["The Hunt"] = true; check(first() == "Eye Beam", "then Eye Beam: " .. tostring(first()))
  cd["Eye Beam"] = true; check(first() == "Essence Break", "then Essence Break: " .. tostring(first()))
  cd["Essence Break"] = true; check(first() == "Blade Dance", "then Blade Dance: " .. tostring(first()))
  cd["Blade Dance"] = true; check(first() == "Metamorphosis", "Metamorphosis once Eye Beam and Blade Dance are on cooldown: " .. tostring(first()))
  cd["Metamorphosis"] = true; check(first() == "Chaos Strike", "then Chaos Strike: " .. tostring(first()))
  poor["Chaos Strike"] = true; check(first() == "Immolation Aura", "no Fury: build it: " .. tostring(first()))
  cd["Immolation Aura"] = true; check(first() == "Felblade", "then Felblade: " .. tostring(first()))
  cd["Felblade"] = true; check(first() == "Throw Glaive", "and Throw Glaive when nothing else is ready: " .. tostring(first()))
  InCombatLockdown, UnitExists, UnitCanAttack = realCombat, realExists, realAttack
end

if layoutFile then
  ns.Editor.Select("Demon Hunter - Havoc"); click(B.tabs.loop); click(B.rows[3].main); runTimers()
  if os.getenv("VIEW") == "text" then view("text") end
  WriteLayout()
  if os.getenv("VIEW") == "text" then view("builder") end
end

---------------------------------------------------------------------------
-- A talent that turns a spell into a passive: Radiant Glory and Avenging Wrath
---------------------------------------------------------------------------
IsPlayerSpell = function(id) return me.taken[id] == true or (me.ids[id] ~= nil and me.names[me.ids[id]] == id) end
C_Spell.IsSpellPassive = function(id) return me.passive[id] == true end
do
  local was, findSlot = me, C_SpellBook.FindSpellBookSlotForSpell
  me = readDump(dumps .. "/PALADIN-Retribution.txt")
  local at
  for i, it in ipairs(me.items) do if it.name == "Radiant Glory" then at = i end end
  check(at and me.items[at].isPassive and me.taken[31884] and IsPlayerSpell(31884), "the recorded Paladin has Radiant Glory, and the game says Avenging Wrath is known")
  me.items[at].actionID = 31884                            -- it sits in Avenging Wrath's place
  me.passive[me.items[at].spellID] = true
  local function look(how)
    ns.Rebuild("test")
    check(ns.activeName == "Paladin - Retribution", how .. ": Retribution's rotation: " .. tostring(ns.activeName))
    check(not ns.IsKnown("Avenging Wrath"), how .. ": Avenging Wrath can't be pressed")
    check(ns.IsKnown("Radiant Glory") and ns.IsKnown("Wake of Ashes") and ns.IsKnown("Final Verdict") and ns.IsKnown("Hammer of Justice"), how .. ": everything else is there")
    for _, which in ipairs({ "main", "aoe" }) do
      for i, step in ipairs(ns.compiled[which].steps) do
        check(not (step.text or step.macro or ""):find("Avenging Wrath", 1, true), how .. ": step " .. i .. " of " .. which .. " casts it")
      end
    end
  end
  look("the game finds nothing under its name")
  C_Spell.GetOverrideSpell = function(id) return id == 31884 and me.items[at].spellID or id end
  look("the game says what replaced it")
  C_SpellBook.FindSpellBookSlotForSpell = function(name) if name == "Avenging Wrath" then return at, 0 end return findSlot(name) end
  look("the game finds the passive under its name")
  -- without that talent it's a spell like any other
  me.items[at] = { name = "Avenging Wrath", spellID = 31884, actionID = 31884, itemType = 1, isPassive = false, isOffSpec = false }
  me.names["Avenging Wrath"] = 31884
  ns.Rebuild("test"); check(ns.IsKnown("Avenging Wrath"), "without Radiant Glory it's back")
  -- a spell that's changed for the moment is still yours
  C_SpellBook.FindSpellBookSlotForSpell = function(name) if name ~= "Wake of Ashes" then return findSlot(name) end end
  for _, it in ipairs(me.items) do if it.name == "Wake of Ashes" then it.name, it.spellID = "Hammer of Light", 427453 end end
  ns.Rebuild("test"); check(ns.IsKnown("Wake of Ashes"), "Wake of Ashes while it's Hammer of Light")
  C_SpellBook.FindSpellBookSlotForSpell, C_Spell.GetOverrideSpell = findSlot, nil
  me = was
  ns.Rebuild("test")
end

---------------------------------------------------------------------------
-- Every specialization: its rotation opens, every list shows, and nothing changes
---------------------------------------------------------------------------
local count = 0
local p = io.popen('ls "' .. dumps .. '"')
for file in p:read("a"):gmatch("[^\n]+") do
  if file:find("%.txt$") then
    me = readDump(dumps .. "/" .. file)
    if me.specID then
      local okR, errR = pcall(ns.Rebuild, "test")
      check(okR, file .. ": " .. tostring(errR))
      local name = ns.activeName
      if name and ns.builtin[name] then
        count = count + 1
        -- what counts as known is what the spellbook lets you press
        local can = {}
        for _, it in ipairs(me.items) do if it.itemType == 1 and not it.isOffSpec and not it.isPassive then can[it.name] = true end end
        local passives = {}
        for id in pairs(me.passive) do if me.ids[id] then passives[me.ids[id]] = true end end
        for _, t in ipairs({ "opener", "loop", "aoe", "interrupt", "defensive" }) do
          for _, st in ipairs(Doc.New(ns.builtin[name]):Steps(t)) do
            for _, line in ipairs(st.lines) do
              for _, s in ipairs(line.spells or {}) do
                check(not ns.IsKnown(s) or can[s] or passives[s], file .. ": " .. s .. " counts as known, but the spellbook doesn't have it")
                check(ns.IsKnown(s) or not can[s], file .. ": " .. s .. " is in the spellbook, but doesn't count as known")
              end
            end
          end
        end
        ns.Editor.Select(name)
        for _, t in ipairs({ "opener", "loop", "aoe", "interrupt", "defensive" }) do
          local ok, err = pcall(click, B.tabs[t])
          check(ok, file .. " " .. t .. ": " .. tostring(err))
          local n = #Doc.New(ns.builtin[name]):Steps(t)
          check(visible(B.rows[1]) and (n == 0 or B.rows[1].name._text ~= ""), file .. " " .. t .. " is listed")
        end
        check(editText() == ns.builtin[name], file .. ": looking at it changes nothing")
        check(#B.cells > 0 and B.cells[1].spell, file .. ": has spells")
        check(#Doc.New(ns.Builder.NewText()):Steps("keypress") > 0, file .. ": New works")
      end
    end
  end
end
check(count == 40, "specializations looked at: " .. count)

if fails == 0 then print(("BUILDER TEST PASSED (%s look, %d specializations)"):format(BOOK and "book" or "plain", count)) os.exit(0) end
print(fails .. " FAILURE(S)"); os.exit(1)
