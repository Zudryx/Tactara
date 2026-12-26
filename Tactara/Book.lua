-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the /tac window as an open book.
-- It uses the pages, ribbon, dividers and icon frames of the game's own
-- spellbook, by name, so it always looks like the book your game has; no
-- picture of it is in this addon. Each game has its own book, so the sizes
-- follow each game's spellbook window (Blizzard_PlayerSpells): retail's is
-- 1612 wide with a ribbon in the middle, WoW Forever's 1148 wide without one.
--
-- Editor.lua and Builder.lua make the same buttons, lists and text box in
-- either look; this file has the art, the colors for writing on paper, and
-- where things go. A button in the window switches between the book and the
-- plain window (Bk.SetLook), and so do Settings and /tac window. The plain
-- window is also what you get when the game doesn't have the art.

local ADDON, ns = ...

local Bk = {}
ns.Book = Bk

local K = 0.66                    -- retail's window, as a part of the game's
Bk.W = 1068                       -- the window
Bk.PAGES_W = 1062
Bk.LEFT_W, Bk.RIGHT_W = 428, 448  -- how wide writing can be on each page: retail's ribbon hangs right of the left one's
Bk.LOOK_W = 88                    -- the button for the other look, in the strip above the pages

-- What differs between the two books. H: the window's height. PAGE_TOP: where
-- the pages start, below the title bar and the strip. LEFT, RIGHT: where
-- writing starts on each page (from the pages' left edge). STRIP: the strip's
-- buttons. ROW_H, CELL_H: the builder's rows and spells. DROP: how much lower
-- the lines below them sit. art: the pages, and where their pictures go.
-- Forever's pictures hold the strip too, and are drawn a little shorter than
-- they are (600 for 649), so the window fits a small screen.
local BOOKS = {
  retail = { H = 583, PAGE_TOP = 57, PAGES_H = 523, LEFT = 56, RIGHT = 581, STRIP = -28, ROW_H = 39, CELL_H = 40, DROP = 0,
    art = { top = -57, h = 523, left = "spellbook-background-evergreen-left", right = "spellbook-background-evergreen-right",
      strip = "spellbook-background-evergreen-header", ribbon = "spellbook-background-evergreen-ribbon" } },
  forever = { H = 624, PAGE_TOP = 64, PAGES_H = 556, LEFT = 60, RIGHT = 581, STRIP = -33, ROW_H = 41, CELL_H = 42, DROP = 20,
    art = { top = -20, h = 600, left = "spellbook-Page-Left-C60", right = "spellbook-Page-Right-C60" } },
}
local ART = BOOKS[ns.GAME] and BOOKS[ns.GAME].art
for k, v in pairs(BOOKS[ns.GAME] or {}) do if k ~= "art" then Bk[k] = v end end

local function AtlasInfo(name)
  if not (name and C_Texture and C_Texture.GetAtlasInfo) then return nil end
  local ok, info = pcall(C_Texture.GetAtlasInfo, name)
  return ok and type(info) == "table" and info or nil
end

function Bk.Available()
  return ART ~= nil and AtlasInfo(ART.left) ~= nil and AtlasInfo(ART.right) ~= nil
end

-- Which look the windows have right now. Bk.SetLook changes it, together
-- with the window: everything that's drawn asks here.
local on
local lastOpen                    -- see Bk.TakePlace
function Bk.On()
  if on == nil then on = Bk.Available() and not (TactaraDB and TactaraDB.windowLook == "plain") end
  return on
end
function Bk.Use(v) on = v and Bk.Available() or false end

-- Switch Tactara's windows between the open book and the plain look, on the
-- spot. Each window puts its frames away and gives back a function that brings
-- it back in the look that's on by then.
function Bk.SetLook(look)
  local book = look ~= "plain"
  TactaraDB.windowLook = book and "book" or "plain"
  if not Bk.Available() or book == Bk.On() then return end
  if GameTooltip then GameTooltip:Hide() end
  local editor, planner = ns.Editor.PutAway(), ns.TalentPlanner.PutAway()
  Bk.Use(book)
  local a, b = editor(), planner()                         -- the one that's open, if any
  lastOpen = a or b or lastOpen
end

-- The button that does it, in every window with two looks. name, what, about:
-- the other look than the plain one, if it isn't the open book.
function Bk.LookButton(parent, name, what, about)
  local book = Bk.On()
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(Bk.LOOK_W, 22)
  b:SetText(book and "Plain look" or name or "Book look")
  b:SetScript("OnClick", function() Bk.SetLook(book and "plain" or "book") end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(book and "Switch to the plain window" or "Switch to " .. (what or "the open book"))
    GameTooltip:AddLine(book and "The simple dark window." or about or "The pages of the game's own spellbook.", 1, 1, 1, true)
    GameTooltip:AddLine("It has everything this one has, and keeps changes you haven't saved. Also in Settings: Rotation window.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- The rotation window and the talent planner are one window to the player, with
-- the tabs below: the one that opens takes the other's place on the screen
-- (its top, they aren't the same size). Call it before the other is hidden.
function Bk.TakePlace(frame)
  if lastOpen and lastOpen ~= frame then
    local x, top = lastOpen:GetCenter(), lastOpen:GetTop()
    if x and top then
      frame:ClearAllPoints()
      frame:SetPoint("TOP", UIParent, "BOTTOMLEFT", x, top)
    end
  end
  lastOpen = frame
end

---------------------------------------------------------------------------
-- Writing on paper
---------------------------------------------------------------------------

function Bk.Color()
  local c = SPELLBOOK_FONT_COLOR
  if type(c) == "table" and c.GetRGB then
    local ok, r, g, b = pcall(c.GetRGB, c)
    if ok and type(r) == "number" then return r, g, b end
  end
  return 0.25, 0.12, 0.02
end

-- dark brown, no shadow, and a size if given
function Bk.Write(fs, size)
  if not fs then return end
  fs:SetTextColor(Bk.Color())
  pcall(fs.SetShadowColor, fs, 0, 0, 0, 0)
  if size then
    pcall(function()
      local font, _, flags = fs:GetFont()
      if font then fs:SetFont(font, size, flags or "") end
    end)
  end
end

-- Colors made for dark windows, as inks that read on paper. The page is a
-- mid brown near its edges, so they are all close to black (picked against
-- the page colors in a screenshot of the window).
local INKS = { aaaaaa = "2a1506", ["00ff00"] = "0b3a05", ["88ccff"] = "0a2340", ffaa00 = "4a1e00", ff5555 = "5a0404",
  ffd100 = "402200", ff7777 = "5a0404" }
function Bk.Ink(text)
  if not Bk.On() or type(text) ~= "string" then return text end
  return (text:gsub("|cff(%x%x%x%x%x%x)", function(hex)
    local ink = INKS[hex:lower()]
    return ink and ("|cff" .. ink) or nil
  end))
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------

local function SetAtlas(tex, name, useSize)
  local ok = pcall(tex.SetAtlas, tex, name, useSize or false)
  return ok
end

-- the line under a heading
function Bk.Divider(parent, x, y, w)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetPoint("TOPLEFT", parent, "TOPLEFT", x - 21, y)
  t:SetSize(w + 21, 8)
  SetAtlas(t, "spellbook-divider")
  return t
end

-- The spellbook's gold frame around an icon button, rounded corners included.
-- The frame's picture is bigger than the button, with an ornament hanging out
-- on the left and below: Blizzard's offsets, on its 40-pixel button.
function Bk.FrameIcon(b)
  local size = b:GetWidth()
  b.icon:ClearAllPoints()
  b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.icon:SetSize(size * 0.9, size * 0.9)
  pcall(function()
    local mask = b:CreateMaskTexture()
    mask:SetAllPoints(b.icon)
    mask:SetAtlas("spellbook-item-spellicon-mask")
    b.icon:AddMaskTexture(mask)
  end)
  b.shade = b:CreateTexture(nil, "ARTWORK", nil, 1)        -- over the icon, under the frame
  b.shade:SetPoint("TOPLEFT", b, "TOPLEFT", -size * 0.3, size * 0.075)
  b.shade:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", size * 0.05, -size * 0.2)
  SetAtlas(b.shade, "spellbook-item-iconframe-shadow")
  b.gold = b:CreateTexture(nil, "OVERLAY")
  b.gold:SetPoint("TOPLEFT", b, "TOPLEFT", -size * 11 / 40, size / 40)
  b.gold:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", size / 40, -size * 7 / 40)
  SetAtlas(b.gold, "spellbook-item-iconframe")
  b.lit = b:CreateTexture(nil, "OVERLAY", nil, 2)
  b.lit:SetAllPoints()
  SetAtlas(b.lit, "spellbook-item-iconframe-hover")
  pcall(b.lit.SetBlendMode, b.lit, "ADD")
  b.lit:Hide()
end

-- A tab like the spellbook's: on top of the pages, or hanging below the window.
function Bk.Tab(parent, text, top, onClick)
  local ok, tab = pcall(CreateFrame, "Button", nil, parent, top and "PanelTopTabButtonTemplate" or "PanelTabButtonTemplate")
  if not ok or not tab then
    tab = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  end
  tab:SetSize(84, top and 30 or 32)
  tab:SetText(text)
  tab:SetScript("OnClick", onClick)
  if PanelTemplates_TabResize and tab.Text and tab.Left then pcall(PanelTemplates_TabResize, tab, 0) end
  return tab
end

function Bk.TabText(tab, text)
  tab:SetText(text)
  if PanelTemplates_TabResize and tab.Text and tab.Left then pcall(PanelTemplates_TabResize, tab, 0) end
end

function Bk.SelectTab(tab, selected)
  if tab.LeftActive and PanelTemplates_SelectTab and PanelTemplates_DeselectTab then
    pcall(selected and PanelTemplates_SelectTab or PanelTemplates_DeselectTab, tab)
  elseif selected then tab:Disable() else tab:Enable() end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

function Bk.CreateWindow(name)
  local ok, frame = pcall(CreateFrame, "Frame", name, UIParent, "PortraitFrameTemplate")
  if not ok or not frame then return nil end
  frame:SetSize(Bk.W, Bk.H)
  pcall(function() frame:SetTitle("Tactara " .. ns.VersionText()) end)
  pcall(function() frame:SetPortraitToAsset(ns.Style.ICON) end)
  if frame.TopTileStreaks then frame.TopTileStreaks:Hide() end

  local art = ART
  local function Tex(atlas, sub)
    local t = frame:CreateTexture(nil, "BACKGROUND", nil, sub)
    SetAtlas(t, atlas)
    return t
  end
  if art.strip and AtlasInfo(art.strip) then
    local strip = Tex(art.strip, 1)
    strip:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, -21)
    strip:SetSize(Bk.PAGES_W, 38)
  end
  local left = Tex(art.left, 2)
  left:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, art.top)
  left:SetSize(Bk.PAGES_W / 2, art.h)
  local right = Tex(art.right, 2)
  right:SetPoint("TOPLEFT", left, "TOPRIGHT", 0, 0)
  right:SetSize(Bk.PAGES_W / 2, art.h)
  local info = art.ribbon and AtlasInfo(art.ribbon)
  if info and info.width and info.height then
    local ribbon = Tex(art.ribbon, 3)
    ribbon:SetPoint("TOPRIGHT", left, "TOPRIGHT", 62 * K, 0)
    ribbon:SetSize(info.width * K, info.height * K)
  end
  -- everything on the pages is placed from here
  local pages = CreateFrame("Frame", nil, frame)
  pages:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, -Bk.PAGE_TOP)
  pages:SetSize(Bk.PAGES_W, Bk.PAGES_H)
  frame.pages = pages
  return frame
end

-- The tabs below the window. The talent planner is WoW Forever's (retail's
-- trees come later, see T.RETAIL_NOTE), so only that game's book links to it.
function Bk.Tabs()
  local tabs = { { "builder", "Builder" }, { "text", "Rotations" } }
  if not ns.IS_RETAIL then tabs[#tabs + 1] = { "talents", "Talents" } end
  tabs[#tabs + 1] = { "settings", "Settings" }
  return tabs
end

-- Puts what Editor.Build made where it goes in the book. p: frame, header,
-- status, listTitle, listItems, buttons, help, box, scrollFrame, editBox,
-- import (what the Import button does), view (function(view)), settings and
-- talents (what those tabs do)
function Bk.ArrangeEditor(p)
  local frame, pages, b = p.frame, p.frame.pages, p.buttons
  local L, R, LW, RW = Bk.LEFT, Bk.RIGHT, Bk.LEFT_W, Bk.RIGHT_W
  local function Place(region, x, y, w, h)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", pages, "TOPLEFT", x, y)
    if w then region:SetWidth(w) end
    if h then region:SetHeight(h) end
  end

  -- the Rotations view's left page: your rotations and keys
  local shelf = CreateFrame("Frame", nil, pages)
  shelf:SetAllPoints(pages)
  Bk.shelf = shelf
  p.listTitle:SetParent(shelf)
  Place(p.listTitle, L, -24, 300)
  p.listTitle:SetJustifyH("LEFT")
  Bk.Write(p.listTitle, 18)
  Bk.Divider(shelf, L, -48, LW)
  for i, item in ipairs(p.listItems) do
    item:SetParent(shelf)
    item:SetSize(LW, 22)
    Place(item, L, -60 - (i - 1) * 22)
    Bk.Write(item.text, 13)
    item.sel:SetColorTexture(1, 0.96, 0.80, 0.45)
    item.hl:SetColorTexture(1, 0.96, 0.80, 0.25)
  end
  b.import = CreateFrame("Button", nil, shelf, "UIPanelButtonTemplate")
  b.import:SetSize(138, 24)
  b.import:SetText("Import")
  b.import:SetScript("OnClick", p.import)
  b.new:SetText("New")
  for i, name in ipairs({ "new", "import", "auto" }) do
    b[name]:SetParent(shelf)
    b[name]:SetSize(138, 24)
    Place(b[name], L + (i - 1) * 145, -292)
  end
  local keys = shelf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  Place(keys, L, -330, 200)
  keys:SetJustifyH("LEFT")
  keys:SetText("Keys")
  Bk.Write(keys, 18)
  Bk.Divider(shelf, L, -352, LW)
  for i, name in ipairs({ "keyMain", "keyAoE", "keyInt", "highlight" }) do
    b[name]:SetParent(shelf)
    b[name]:SetSize(210, 24)
    Place(b[name], L + ((i - 1) % 2) * 218, -364 - math.floor((i - 1) / 2) * 28)
  end

  -- its right page: the text
  local text = CreateFrame("Frame", nil, pages)
  text:SetAllPoints(pages)
  Bk.textPage = text
  Bk.textDivider = Bk.Divider(text, R, -96, RW)
  p.box:Hide()
  p.scrollFrame:SetParent(text)
  p.scrollFrame:ClearAllPoints()
  p.scrollFrame:SetPoint("TOPLEFT", pages, "TOPLEFT", R, -108)
  p.scrollFrame:SetSize(RW - 26, 348 + Bk.DROP)
  p.editBox:SetWidth(RW - 30)
  p.editBox:SetHeight(340 + Bk.DROP)
  p.editBox:SetTextColor(Bk.Color())
  pcall(p.editBox.SetShadowColor, p.editBox, 0, 0, 0, 0)

  -- both views: the rotation's name, the status line and the main buttons
  p.header:SetWordWrap(false)
  Bk.Write(p.header, 17)
  Bk.header = p.header
  p.status:ClearAllPoints()
  p.status:SetPoint("TOPLEFT", pages, "TOPLEFT", L, -426 - Bk.DROP)
  p.status:SetWidth(LW)
  Bk.Write(p.status, 12)
  for i, name in ipairs({ "save", "use", "delete", "preview", "selectall" }) do
    b[name]:SetSize(84, 24)
    Place(b[name], R + (i - 1) * 91, -472 - Bk.DROP)
  end

  -- the strip above the pages
  p.help:ClearAllPoints()
  p.help:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, Bk.STRIP)
  b.look:ClearAllPoints()
  b.look:SetPoint("RIGHT", p.help, "LEFT", -6, 0)
  b.settings:Hide()
  b.talents:Hide()
  if b.view then b.view:Hide() end

  Bk.views = Bk.BottomTabs(frame, function(name)
    if p[name] then p[name]() else p.view(name) end        -- settings and talents open their own window
  end)
end

-- The tabs below a window of the book: open(name) is what a click does.
function Bk.BottomTabs(frame, open)
  local tabs, prev = {}, nil
  for _, def in ipairs(Bk.Tabs()) do
    local tab = Bk.Tab(frame, def[2], false, function() open(def[1]) end)
    if prev then tab:SetPoint("TOPLEFT", prev, "TOPRIGHT", 3, 0)
    else tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 22, 2) end
    tabs[def[1]] = tab
    prev = tab
  end
  return tabs
end

-- The builder's page or the rotations' (Editor.SetView).
function Bk.ShowView(view)
  local builder = view == "builder"
  Bk.shelf:SetShown(not builder)
  Bk.textPage:SetShown(not builder)
  Bk.header:ClearAllPoints()
  Bk.header:SetPoint("TOPLEFT", Bk.shelf, "TOPLEFT", builder and Bk.LEFT or Bk.RIGHT, builder and -24 or -73)
  Bk.header:SetWidth(builder and 370 or Bk.RIGHT_W)
  for name, tab in pairs(Bk.views) do Bk.SelectTab(tab, name == view) end
end
