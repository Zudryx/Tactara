-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the look of the game's own talent window, for the talent planner.
--
-- Made of the art WoW Forever's talent window uses (named by atlas, never
-- copied into the addon): the class's painting behind the trees, the round
-- tree icons, the frames around talents and the arrows between them. Sizes
-- and places follow Blizzard_ClassTalentsFrame.xml (Camelot), 1218 by 708.
-- There's also a landscape of Tactara's own for the background, to pick
-- instead of the class's painting: one for the Alliance and one for the Horde
-- (Media/TalentAlliance.blp, TalentHorde.blp), with the game's crests on them.
-- TalentPlanner.lua makes the planner's own parts and puts them on it.

local ADDON, ns = ...
local TP = {}
ns.TalentPanel = TP

TP.W, TP.H = 1218, 708
-- Across: the builds, three trees, the build level by level.
TP.TREES, TP.TREE_W = 206, 265
TP.SIDE = TP.TREES + 3 * TP.TREE_W     -- where the right column starts
-- Down, from the top of the window: the strip, the header bar, the trees and
-- the build's text, the bottom bar.
TP.HEADER, TP.TOP, TP.TEXT, TP.BOTTOM = -73, -122, -566, -668

local PAINT_W, PAINT_H = 1212, 595     -- the class painting, as the game draws it

-- The landscapes: how bright they're shown, and where a crest goes (on the
-- banner, the gate or the stone): the middle of the spot from the picture's
-- top left corner, how wide the game's picture of it is there (the crest is
-- less than half of that, the rest is empty) and how much it leans. gray:
-- carved in stone; dark: black on the Horde's red cloth, where red wouldn't show.
local LANDS = {
  Alliance = { file = "TalentAlliance", bright = 0.52,
    { x = 1020, y = 222, w = 84 }, { x = 1112, y = 419, w = 72, lean = -0.17, gray = true } },
  Horde = { file = "TalentHorde", bright = 0.60,
    { x = 1015, y = 219, w = 98, dark = true }, { x = 885, y = 252, w = 57, dark = true } },
}
local CREST = "charactercreate-icon-%s"      -- the game's own, from its character creation

local function AtlasInfo(name)
  local ok, info = pcall(function() return C_Texture.GetAtlasInfo(name) end)
  return ok and info or nil
end

local function SetAtlas(tex, name, useSize)
  return (pcall(tex.SetAtlas, tex, name, useSize or false))
end

function TP.Available()
  return AtlasInfo("Talents-Background-c60") ~= nil and AtlasInfo("talents-node-square-yellow") ~= nil
end

-- A text in the game's font for it, or a plain one if that's gone.
local function Text(parent, layer, font, sub)
  local ok, fs = pcall(parent.CreateFontString, parent, nil, layer, font, sub)
  if ok and fs then return fs end
  return parent:CreateFontString(nil, layer, "GameFontNormal")
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

function TP.CreateWindow(name, class)
  local ok, frame = pcall(CreateFrame, "Frame", name, UIParent, "PortraitFrameTemplate")
  if not ok or not frame then return nil end
  frame:SetSize(TP.W, TP.H)
  pcall(function() frame:SetTitle("Tactara " .. ns.VersionText()) end)
  pcall(function() frame:SetPortraitToAsset(ns.Style.ICON) end)
  if frame.TopTileStreaks then frame.TopTileStreaks:Hide() end

  local back = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
  SetAtlas(back, "Talents-Background-c60")
  back:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 3, 4)
  back:SetSize(PAINT_W, 701)

  -- The two backgrounds: textures by name, shown by TP.SetScene.
  local scenes = { class = {}, land = {} }
  frame.scenes = scenes
  -- darker where there's text to read
  local function Shade(scene, x, w, top, bottom, alpha)
    local s = frame:CreateTexture(nil, "BACKGROUND", nil, 4)
    s:SetPoint("TOPLEFT", frame, "TOPLEFT", x, top)
    s:SetSize(w, top - bottom)
    s:SetColorTexture(0, 0, 0, alpha)
    scene[#scene + 1] = s
  end

  -- The class's painting is three scenes side by side, one per tree. The trees
  -- are closer together here than in the game's window, so each shows the
  -- middle of its scene, at the painting's own size.
  local atlas = "talent-background-" .. (class or ""):lower()
  local info = AtlasInfo(atlas)
  if info then
    local third = PAINT_W / 3
    local l, r, t, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
    for i = 1, 3 do
      local tex = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
      scenes.class[#scenes.class + 1] = tex
      SetAtlas(tex, atlas)
      tex:SetPoint("TOPLEFT", frame, "TOPLEFT", TP.TREES + (i - 1) * TP.TREE_W, TP.TOP)
      tex:SetSize(TP.TREE_W, TP.TOP - TP.BOTTOM)
      if l and r and t and b then
        local x = ((i - 1) * third + (third - TP.TREE_W) / 2) / PAINT_W
        tex:SetTexCoord(l + (r - l) * x, l + (r - l) * (x + TP.TREE_W / PAINT_W), t + (b - t) * (TP.HEADER - TP.TOP) / PAINT_H, b)
      end
    end
  end
  Shade(scenes.class, 5, TP.TREES - 5, TP.TOP, TP.BOTTOM, 0.35)
  Shade(scenes.class, TP.SIDE, TP.W - 5 - TP.SIDE, TP.TOP, TP.BOTTOM, 0.35)
  Shade(scenes.class, TP.TREES, 3 * TP.TREE_W, TP.TEXT, TP.BOTTOM, 0.6)

  -- The landscape goes behind everything, with a see-through dark block under
  -- the lists, the trees and the text.
  local side = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "Horde" or "Alliance"
  local place = LANDS[side]
  local land = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
  land:SetTexture("Interface\\AddOns\\Tactara\\Media\\" .. place.file)
  land:SetVertexColor(place.bright, place.bright, place.bright)
  land:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, TP.TOP)
  land:SetSize(PAINT_W, TP.TOP - TP.BOTTOM)
  scenes.land[1] = land
  local crest = CREST:format(side:lower())
  local size = AtlasInfo(crest)
  if size and not ((size.width or 0) > 0 and (size.height or 0) > 0) then size = nil end
  for _, spot in ipairs(size and place or {}) do
    local tex = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
    SetAtlas(tex, crest)
    tex:SetSize(spot.w, size.height * spot.w / size.width)      -- in its own proportions
    tex:SetPoint("CENTER", land, "TOPLEFT", spot.x, -spot.y)
    tex:SetVertexColor(place.bright, place.bright, place.bright)
    if spot.gray then tex:SetDesaturated(true); tex:SetAlpha(0.7) end
    if spot.dark then tex:SetDesaturated(true); tex:SetVertexColor(0.10, 0.06, 0.05) end
    if spot.lean then pcall(tex.SetRotation, tex, spot.lean) end
    scenes.land[#scenes.land + 1] = tex
  end
  Shade(scenes.land, 5, TP.TREES - 5, TP.TOP, TP.BOTTOM, 0.55)
  Shade(scenes.land, TP.SIDE, TP.W - 5 - TP.SIDE, TP.TOP, TP.BOTTOM, 0.55)
  Shade(scenes.land, TP.TREES, 3 * TP.TREE_W, TP.TOP, TP.TEXT, 0.40)
  Shade(scenes.land, TP.TREES, 3 * TP.TREE_W, TP.TEXT, TP.BOTTOM, 0.60)
  TP.SetScene(frame, TactaraDB.talentScene)

  -- the inner frame, the line under the header bar and the ones between columns
  local border = frame:CreateTexture(nil, "OVERLAY")
  SetAtlas(border, "Talents-inner-frame-c60")
  border:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, TP.HEADER + 4)
  border:SetPoint("BOTTOMRIGHT", frame, "TOPLEFT", TP.W - 1, TP.BOTTOM - 4)
  for side, point in pairs({ left = "TOPRIGHT", right = "TOPLEFT" }) do
    local line = frame:CreateTexture(nil, "OVERLAY")
    SetAtlas(line, "Talents-divider-" .. side .. "-c60", true)
    line:SetPoint(point, border, "TOP", 0, -4)
  end
  local vertical = AtlasInfo("Talents-divider-vertical-c60")
  for i = 0, 3 do
    local line = frame:CreateTexture(nil, "OVERLAY")
    SetAtlas(line, "Talents-divider-vertical-c60")
    line:SetSize(vertical and vertical.width or 4, TP.TOP - (i % 3 == 0 and TP.BOTTOM or TP.TEXT) - 6)   -- not through the text
    line:SetPoint("TOP", frame, "TOPLEFT", TP.TREES + i * TP.TREE_W, TP.TOP - 4)
  end

  -- "Unspent Talents" and its box, in the header bar. The box's picture is empty
  -- on the left (the box is its last 48 pixels), so both go by its right side,
  -- where the game has them.
  local box = frame:CreateTexture(nil, "ARTWORK")
  SetAtlas(box, "Talents-Square-Box-c60", true)
  box:SetPoint("RIGHT", frame, "TOPLEFT", TP.SIDE - 12, TP.HEADER - 24)
  frame.unspent = Text(frame, "OVERLAY", "Game32Font_Shadow2")
  frame.unspent:SetPoint("CENTER", box, "RIGHT", -28, 0)
  local label = Text(frame, "OVERLAY", "SystemFont_Shadow_Med1")
  label:SetPoint("RIGHT", box, "RIGHT", -62, 0)
  label:SetText("Unspent Talents")
  return frame
end

-- What's behind the trees: "class" (the game's painting for your class) or
-- "land" (Tactara's landscape for your faction).
function TP.SetScene(frame, scene)
  if scene ~= "land" then scene = "class" end
  for name, textures in pairs(frame.scenes) do
    for _, tex in ipairs(textures) do tex:SetShown(name == scene) end
  end
end

---------------------------------------------------------------------------
-- A tree's header: its icon in a ring, the points in it and its name
---------------------------------------------------------------------------

function TP.Header(parent)
  local h = CreateFrame("Frame", nil, parent)
  h:SetSize(48, 48)
  h:SetPoint("CENTER", parent, "TOPLEFT", 46, -27)
  h.icon = h:CreateTexture(nil, "BORDER")
  h.icon:SetSize(36, 36)
  h.icon:SetPoint("CENTER", h, "CENTER", -3, 3)
  pcall(function()
    local mask = h:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(40, 40)
    mask:SetPoint("CENTER", h, "CENTER", -2, 2)
    h.icon:AddMaskTexture(mask)
  end)
  local ring = h:CreateTexture(nil, "OVERLAY")
  SetAtlas(ring, "Talents-Main-Ring-c60", true)
  ring:SetPoint("CENTER", h.icon, "CENTER", 0, 0)
  local box = h:CreateTexture(nil, "OVERLAY", nil, 1)
  SetAtlas(box, "talents-main-ring-box-c60", true)
  box:SetPoint("CENTER", h, "CENTER", 14, -12)
  h.count = h:CreateFontString(nil, "OVERLAY", "GameFontNormal", 2)
  h.count:SetPoint("CENTER", box, "CENTER", 0, 0)
  h.name = Text(h, "OVERLAY", "GameFontWhiteLarge")
  h.name:SetPoint("LEFT", h, "LEFT", 54, 2)
  local info = AtlasInfo("Talents-small-divider-c60")
  local line = parent:CreateTexture(nil, "ARTWORK")
  SetAtlas(line, "Talents-small-divider-c60")
  local w = TP.TREE_W - 12                                  -- the game's is wider than a tree is here
  line:SetSize(w, info and info.width and info.width > 0 and info.height * w / info.width or 40)
  line:SetPoint("BOTTOM", parent, "TOP", 0, -72)
  return h
end

-- The game's icons for the trees, left to right (none on an error: the
-- planner shows a talent's icon then).
function TP.TreeIcons(treeID)
  local icons = {}
  pcall(function()
    for i, d in ipairs(C_Traits.GetGroupDisplayInfoByTreeID(treeID) or {}) do icons[i] = d.icon end
  end)
  return icons
end

---------------------------------------------------------------------------
-- A talent, and the arrow to the next one
---------------------------------------------------------------------------

function TP.Node(b)
  b:SetSize(36, 36)
  b.shadow = b:CreateTexture(nil, "BACKGROUND")
  b.shadow:SetPoint("CENTER")
  SetAtlas(b.shadow, "talents-node-square-shadow", true)
  b.icon = b:CreateTexture(nil, "BORDER")
  b.icon:SetSize(36, 36)
  b.icon:SetPoint("CENTER")
  b.dim = b:CreateTexture(nil, "BORDER", nil, 1)
  b.dim:SetAllPoints(b.icon)
  b.dim:SetColorTexture(0, 0, 0, 1)
  b.border = b:CreateTexture(nil, "ARTWORK")
  b.border:SetPoint("CENTER")
  b.glow = b:CreateTexture(nil, "OVERLAY")
  b.glow:SetSize(62, 62)
  b.glow:SetPoint("CENTER")
  SetAtlas(b.glow, "talents-node-square-greenglow")
  pcall(b.glow.SetBlendMode, b.glow, "ADD")
  b.glow:Hide()
  -- you've learned it already: the game's check mark, in the green of the level
  -- list and with a black edge (it's yellow, and so is the frame it sits on)
  b.check = {}
  for i, at in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { 0, 0 } }) do
    local tex = b:CreateTexture(nil, "OVERLAY", nil, i < 5 and 2 or 3)
    tex:SetSize(20, 15)
    tex:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", at[1] - 6, at[2] - 5)
    SetAtlas(tex, "Talents-Checkmark-c60")
    tex:SetDesaturated(true)
    if i < 5 then tex:SetVertexColor(0, 0, 0) else tex:SetVertexColor(0.25, 1, 0.25) end
    tex:Hide()
    b.check[i] = tex
  end
  b.rank = Text(b, "OVERLAY", "SystemFont16_Shadow_ThickOutline", 2)
  b.rank:SetPoint("BOTTOM", b, "BOTTOM", 11, 4)
  b.first = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  b.first:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
  b.change = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  b.change:SetPoint("TOPRIGHT", b, "TOPRIGHT", 6, 6)
end

-- kind: "max" (every point in the build), "part" (some of them), "later" (in
-- the build, after the slider's level) or "none". change: what an update of
-- the build does to it, "more" or "less". next: the point to take next.
local FRAMES = { max = "yellow", part = "green", later = "gray", none = "locked" }
local DIM = { later = 0.30, none = 0.60 }
function TP.SetNode(b, kind, change, next, learned)
  local color = change == "more" and "green" or change == "less" and "red" or FRAMES[kind]
  SetAtlas(b.border, "talents-node-square-" .. color, true)
  b.kind = kind
  b.icon:SetDesaturated(DIM[kind] ~= nil and not change)
  b.dim:SetAlpha(DIM[kind] or 0)
  b.dim:SetShown(DIM[kind] ~= nil and not change and not next)
  b.glow:SetShown(next and true or false)
  for _, tex in ipairs(b.check) do tex:SetShown(learned and true or false) end
end

function TP.Arrow(parent)
  local a = {}
  local ok, line = pcall(function() return parent:CreateLine(nil, "OVERLAY", nil, -2) end)
  if ok and line then
    a.line = line
    pcall(line.SetThickness, line, 6)
  end
  a.head = parent:CreateTexture(nil, "OVERLAY", nil, 1)
  function a:Hide() if self.line then self.line:Hide() end self.head:Hide() end
  function a:Show() if self.line then self.line:Show() end self.head:Show() end
  return a
end

-- From one talent's button to another's: "yellow" when the build has both,
-- "gray" when it has one, "locked" when it has neither.
function TP.SetArrow(a, from, to, color)
  local fx, fy = from.at.x, from.at.y
  local tx, ty = to.at.x, to.at.y
  local angle = math.atan2 and math.atan2(fy - ty, fx - tx) or math.atan(fy - ty, fx - tx)
  local x, y = 18 * 1.2 * math.cos(angle), 18 * 1.2 * math.sin(angle)
  if a.line then
    SetAtlas(a.line, "talents-arrow-line-" .. color)
    a.line:SetStartPoint("CENTER", from)
    a.line:SetEndPoint("CENTER", to, x, y)
  end
  SetAtlas(a.head, "talents-arrow-head-" .. color, true)
  a.head:ClearAllPoints()
  a.head:SetPoint("CENTER", to, "CENTER", x, y)
  pcall(a.head.SetRotation, a.head, angle - math.pi / 2)
  a:Show()
end
