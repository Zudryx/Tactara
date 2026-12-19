-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the talent planner window (/tac talents).
--
-- Left: Tactara's builds for your class and your own. Middle: your three
-- talent trees, drawn from the game, with the build's points on them.
-- Right: the build point by point, level 10 to 60.
-- Click a talent to add a point to the end of the build, right-click to take
-- its last point back. Changing a built-in build makes your own copy first.

local ADDON, ns = ...
local T = ns.Talents
local P = {}
ns.TalentPlanner = P

local ICON, GAP = 34, 10
local CELL = ICON + GAP
local QUESTION_MARK = 134400

-- Top to bottom in the 600-high window: the trees (a title and 7 rows), the
-- text about the build, then the talent points line (its top is at -508).
P.TREES_TOP = -66
P.INFO_TOP = P.TREES_TOP - 20 - 7 * CELL - 4
P.INFO_HEIGHT = 504 + P.INFO_TOP

local frame, selected, statusText
local treePanels, talentButtons, lines = {}, {}, {}
local listButtons, orderLines = {}, {}
local ui = {}
local clearArmed, deleteArmed = false, false
local viewLevel            -- the level slider; nil = the whole build

local function SafeFrame(ftype, name, parent, template)
  if template then
    local ok, f = pcall(CreateFrame, ftype, name, parent, template)
    if ok and f then return f, true end
  end
  return CreateFrame(ftype, name, parent), false
end

local function Button(parent, text, width)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width or 90, 22)
  b:SetText(text)
  return b
end

-- Where a step is in its build: the level you take it at, or for a level 60
-- build (learned all at once after a respec) which point it is.
local function StepNumber(step)
  return T.IsLevel60(selected) and step.index or step.level
end

local function StepWord()
  return T.IsLevel60(selected) and "point" or "level"
end

-- How many of the build's picks the trees show: all, or the ones you'd have
-- at the slider's level (the first point comes at level 10).
local function ViewSteps()
  if not viewLevel or not selected or T.IsLevel60(selected) then return nil end
  return viewLevel - T.FIRST_LEVEL + 1
end

-- The build to show for a name: the version you're following if it's the
-- build you use (it can be older than Tactara's updated one), else the build.
local function Resolve(name)
  local active = T.ActiveBuild()
  if active and active.name == name then return active end
  return T.GetBuild(name)
end

local function Status(msg, bad)
  if statusText then statusText:SetText((bad and "|cffff7070" or "") .. (msg or "") .. (bad and "|r" or "")) end
end

local function SpellIcon(id)
  local tex = id and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
  return tex or QUESTION_MARK
end

---------------------------------------------------------------------------
-- Changing the selected build
---------------------------------------------------------------------------

-- Built-in builds are read-only: make your own copy before changing one.
local function Editable()
  if not selected then return nil end
  if selected.builtin then
    local copy = {
      name = T.UniqueName("My " .. (selected.tree or "talent") .. (T.IsLevel60(selected) and " level 60" or "") .. " build"),
      class = selected.class or ns.GetClassToken(),
      tree = selected.tree, notes = selected.notes, level = selected.level,
      source = "based on " .. selected.name, picks = {},
    }
    for i, p in ipairs(selected.picks) do copy.picks[i] = p end
    T.SaveCustom(copy)
    selected = T.GetBuild(copy.name)
    Status(("Made your own copy, \"%s\", to change. Tactara's build stays as it was."):format(copy.name))
  end
  return selected
end

local function Save(b)
  T.SaveCustom(b)
  selected = T.GetBuild(b.name)
  P.Refresh()
end

function P.AddPoint(node)
  local tree = P.tree
  if not (tree and selected) then return end
  local picks = {}
  for i, p in ipairs(selected.picks) do picks[i] = p end
  picks[#picks + 1] = node.name
  local sim = T.Simulate(picks, tree)
  local last = sim.steps[#picks]
  if last.err then
    Status(("Can't add %s at %s %d: %s."):format(node.name, StepWord(), StepNumber(last), last.err), true)
    return false
  end
  local b = Editable()
  b.picks = picks
  P.SetViewLevel(nil)      -- the new point goes at the end: show it
  Save(b)
  Status(("%s %d: %s %d/%d."):format(T.IsLevel60(selected) and "Point" or "Level", StepNumber(last), node.name, last.rank, node.max))
  return true
end

function P.RemovePoint(node)
  if not selected then return end
  local found
  for i = #selected.picks, 1, -1 do
    if selected.picks[i]:lower() == node.name:lower() then found = i break end
  end
  if not found then return false end
  local b = Editable()
  table.remove(b.picks, found)
  P.SetViewLevel(nil)
  Save(b)
  local sim = P.tree and T.Simulate(b.picks, P.tree)
  if sim and sim.firstError then
    Status(("Took a point out of %s. %s %d no longer works: %s."):format(node.name, T.IsLevel60(selected) and "Point" or "Level",
      StepNumber(sim.firstError), sim.firstError.err), true)
  else
    Status(("Took a point out of %s."):format(node.name))
  end
  return true
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function TalentTooltip(btn)
  local node = btn.node
  if not (node and GameTooltip) then return end
  GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
  if node.spellID and GameTooltip.SetSpellByID then
    pcall(GameTooltip.SetSpellByID, GameTooltip, node.spellID)
  else
    GameTooltip:AddLine(node.name)
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine(("Learned: %d/%d"):format(node.rank, node.max), 1, 1, 1)
  local levels = btn.levels or {}
  if #levels > 0 then
    GameTooltip:AddLine(("In this build: %d/%d, at %s %s"):format(#levels, node.max, StepWord(), table.concat(levels, ", ")), 0.4, 0.8, 1)
  else
    GameTooltip:AddLine("Not in this build", 0.6, 0.6, 0.6)
  end
  if btn.inView and btn.inView < #levels then
    GameTooltip:AddLine(("At level %d: %d/%d"):format(viewLevel, btn.inView, node.max), 1, 1, 1)
  end
  if btn.newPoints then
    GameTooltip:AddLine(("Tactara's update: %d/%d (yours: %d/%d)"):format(btn.newPoints, node.max, btn.inView or #levels, node.max), 0.4, 1, 0.4)
  end
  GameTooltip:AddLine("Click: add a point   Right-click: take one back", 0.6, 0.8, 1)
  GameTooltip:Show()
end

local function MakeTalentButton(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(ICON, ICON)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.border = b:CreateTexture(nil, "BACKGROUND")
  b.border:SetPoint("TOPLEFT", -2, 2)
  b.border:SetPoint("BOTTOMRIGHT", 2, -2)
  b.border:SetColorTexture(0, 0, 0, 0.8)
  b.rank = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  b.rank:SetPoint("BOTTOMRIGHT", 3, -3)
  b.first = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.first:SetPoint("TOPLEFT", 1, -1)
  b.change = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")   -- +2 / -3: what an update changes
  b.change:SetPoint("TOPRIGHT", 5, 5)
  b:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then P.RemovePoint(self.node) else P.AddPoint(self.node) end
  end)
  b:SetScript("OnEnter", TalentTooltip)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  return b
end

local function Line(parent)
  local t = parent:CreateTexture(nil, "BORDER")
  t:SetColorTexture(0.5, 0.5, 0.5, 0.8)
  return t
end

local function DrawTrees()
  for _, b in ipairs(talentButtons) do b:Hide() end
  for _, l in ipairs(lines) do l:Hide() end
  for _, p in ipairs(treePanels) do p:Hide() end
  local tree = P.tree
  if not tree then
    ui.noTree:Show()
    ui.noTree:SetText("Tactara can't read your talents right now" .. (P.treeError and (": " .. P.treeError) or "") .. ".")
    return
  end
  ui.noTree:Hide()
  local sim = selected and T.Simulate(selected.picks, tree)
  local levels, steps = {}, ViewSteps()
  local now = selected and T.PointsAt(selected, tree, steps) or {}
  -- your build has an update: what it would change on the trees
  local new = selected and selected.outdated and selected.newer and T.PointsAt(selected.newer, tree, steps)
  if sim then
    for _, step in ipairs(sim.steps) do
      if step.node and not step.err then
        levels[step.node.id] = levels[step.node.id] or {}
        table.insert(levels[step.node.id], StepNumber(step))   -- same numbers as the list
      end
    end
  end
  -- the highlighted talent: with the slider, the one taken at its level;
  -- otherwise your next point, on the build you follow
  local marked
  if steps then
    marked = sim.steps[steps]
    if marked and marked.err then marked = nil end
  elseif selected and T.ActiveBuild() and T.ActiveBuild().name == selected.name then
    marked = T.Progress(selected, tree).next
  end
  local bi, li = 0, 0
  for t, tr in ipairs(tree.trees) do
    local panel = treePanels[t]
    if not panel then
      panel = CreateFrame("Frame", nil, ui.treeArea)
      panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      panel.title:SetPoint("TOP", panel, "TOP", 0, 0)
      treePanels[t] = panel
    end
    local width = math.max(4, tr.cols) * CELL
    panel:SetSize(width, 20 + tr.rows * CELL)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", ui.treeArea, "TOPLEFT", (t - 1) * (4 * CELL + 16), 0)
    panel:Show()
    local planned = 0
    for _, node in ipairs(tr.nodes) do planned = planned + (now[node.id] or 0) end
    panel.title:SetText(("%s  %d"):format(tr.name, planned))
    local pos = {}
    for _, node in ipairs(tr.nodes) do
      bi = bi + 1
      local b = talentButtons[bi] or MakeTalentButton(ui.treeArea)
      talentButtons[bi] = b
      b:SetParent(panel)
      b:ClearAllPoints()
      local x, y = (node.col - 1) * CELL + GAP / 2, -(20 + (node.row - 1) * CELL)
      b:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
      pos[node.id] = { x = x + ICON / 2, y = y - ICON / 2 }
      b.node = node
      b.levels = levels[node.id] or {}
      b.icon:SetTexture(SpellIcon(node.spellID))
      local inBuild = now[node.id] or 0            -- at the slider's level
      local later = inBuild == 0 and #b.levels > 0  -- in the build, but not yet
      b.inView = inBuild
      b.icon:SetDesaturated(inBuild == 0)
      b.icon:SetAlpha(inBuild == 0 and 0.45 or 1)
      if later then
        b.rank:SetText("")
        b.first:SetText(("|cff999999%d|r"):format(b.levels[1]))
      elseif inBuild > 0 then
        local color = node.rank >= inBuild and "|cff40ff40" or (inBuild >= node.max and "|cffffd100" or "|cffffffff")
        b.rank:SetText(("%s%d/%d|r"):format(color, inBuild, node.max))
        b.first:SetText(tostring(b.levels[1]))
      else
        b.rank:SetText(node.rank > 0 and ("|cffff7070%d/%d|r"):format(node.rank, node.max) or "")
        b.first:SetText("")
      end
      b.marked = marked ~= nil and marked.node == node
      if b.marked then
        b.border:SetColorTexture(0.3, 0.75, 1, 1)
        b.icon:SetAlpha(1)      -- solid, so the color only shows around it
      else
        b.border:SetColorTexture(0, 0, 0, 0.8)
      end
      local change = new and (new[node.id] or 0) - inBuild or 0
      b.newPoints = change ~= 0 and (new[node.id] or 0) or nil
      if change > 0 then
        b.change:SetText(("|cff40ff40+%d|r"):format(change))
        b.border:SetColorTexture(0.2, 0.9, 0.2, 1)
        b.icon:SetAlpha(1)
      elseif change < 0 then
        b.change:SetText(("|cffff5050%d|r"):format(change))
        b.border:SetColorTexture(0.95, 0.2, 0.2, 1)
      else
        b.change:SetText("")
      end
      b:Show()
    end
    -- arrows: straight down, or across then down
    for _, node in ipairs(tr.nodes) do
      for _, to in ipairs(node.to) do
        local a, z = pos[node.id], pos[to]
        if a and z then
          if math.abs(a.x - z.x) > 1 then
            li = li + 1
            local h = lines[li] or Line(ui.treeArea); lines[li] = h
            h:SetParent(panel); h:ClearAllPoints()
            h:SetPoint("TOPLEFT", panel, "TOPLEFT", math.min(a.x, z.x), a.y + 1)
            h:SetSize(math.abs(a.x - z.x), 3)
            h:Show()
          end
          li = li + 1
          local v = lines[li] or Line(ui.treeArea); lines[li] = v
          v:SetParent(panel); v:ClearAllPoints()
          v:SetPoint("TOPLEFT", panel, "TOPLEFT", z.x - 1, a.y)
          v:SetSize(3, math.max(1, a.y - z.y))
          v:Show()
        end
      end
    end
  end
end

local function DrawOrder()
  local tree = P.tree
  local text = {}
  if selected and tree then
    local prog = T.ActiveBuild() and T.ActiveBuild().name == selected.name and T.Progress(selected, tree)
    local nextIndex = prog and prog.next and prog.next.index
    local sim = T.Simulate(selected.picks, tree)
    local have = {}
    -- level 60 builds are learned all at once after a respec: number the points
    local at60 = T.IsLevel60(selected)
    local shown = ViewSteps() or math.huge
    for _, step in ipairs(sim.steps) do
      local line
      local n = StepNumber(step)
      if step.err then
        line = ("|cffff7070%d  %s - %s|r"):format(n, step.name, step.err)
      else
        have[step.node.id] = (have[step.node.id] or 0) + 1
        local learned = step.node.rank >= have[step.node.id]
        local color = learned and "|cff40ff40" or (step.index == nextIndex and "|cff4dc0ff" or "|cffffffff")
        local tag = step.index == nextIndex and "  < next" or ""
        if ViewSteps() then                                       -- the slider's level, and what comes after it
          tag = step.index == shown and "  <" or ""
          if step.index == shown then color = "|cff4dc0ff" elseif step.index > shown then color = "|cff777777" end
        end
        line = ("%s%d  %s %d/%d%s|r"):format(color, n, step.node.name, step.rank, step.node.max, tag)
      end
      text[#text + 1] = line
    end
    if #sim.steps < T.MAX_POINTS then
      local n = at60 and (#sim.steps + 1) or (T.FIRST_LEVEL + #sim.steps)
      text[#text + 1] = ("|cff888888%d  (click a talent to add %s %d)|r"):format(n, at60 and "point" or "level", n)
    end
  end
  ui.orderTitle:SetText((selected and T.IsLevel60(selected)) and "Point by point (level 60)" or "Level by level")
  ui.orderText:SetText(table.concat(text, "\n"))
  local h = math.max(1, #text * 14 + 8)
  ui.orderChild:SetHeight(h)
end

local listHeaders = {}

-- Built-in builds without the class in front (the list only shows your
-- class), grouped: leveling, level 60, then yours.
local function ListName(b)
  local name = b.name
  if b.builtin and b.class then
    local short = name:match("^[^%-]+%s%-%s(.+)$")
    if short then name = short end
  end
  return name
end

local function Group(b)
  if not b.builtin then return "Yours" end
  return T.IsLevel60(b) and "Level 60" or "Leveling"
end

local GROUP_ORDER = { Leveling = 1, ["Level 60"] = 2, Yours = 3 }

local function DrawList()
  local builds = {}
  for i, b in ipairs(T.BuildsForClass(ns.GetClassToken())) do builds[i] = b end
  local pos = {}
  for i, b in ipairs(builds) do pos[b] = i end
  table.sort(builds, function(a, b)
    local ga, gb = GROUP_ORDER[Group(a)], GROUP_ORDER[Group(b)]
    if ga ~= gb then return ga < gb end
    return pos[a] < pos[b]
  end)
  for _, b in ipairs(listButtons) do b:Hide() end
  for _, h in ipairs(listHeaders) do h:Hide() end
  local active = T.ActiveBuild()
  local row, lastGroup, headers = 0, nil, 0
  P.listText = {}
  for i, b in ipairs(builds) do
    local group = Group(b)
    if group ~= lastGroup then
      lastGroup = group
      headers = headers + 1
      local h = listHeaders[headers]
      if not h then
        h = ui.list:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h:SetJustifyH("LEFT")
        listHeaders[headers] = h
      end
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", ui.list, "TOPLEFT", 2, -row * 22 - 6)
      h:SetText(group)
      h:Show()
      P.listText[#P.listText + 1] = "[" .. group .. "]"
      row = row + 1
    end
    local btn = listButtons[i]
    if not btn then
      btn = CreateFrame("Button", nil, ui.list)
      btn:SetSize(170, 20)
      btn.text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      btn.text:SetPoint("LEFT", 4, 0)
      btn.text:SetJustifyH("LEFT")
      btn.text:SetWidth(166)
      btn.bg = btn:CreateTexture(nil, "BACKGROUND")
      btn.bg:SetAllPoints()
      btn:SetScript("OnClick", function(self) P.Select(self.build.name) end)
      listButtons[i] = btn
    end
    btn:ClearAllPoints()
    btn:SetPoint("TOPLEFT", ui.list, "TOPLEFT", 0, -row * 22)
    row = row + 1
    btn.build = b
    local mark = (active and active.name == b.name) and "|cff40ff40> |r" or ""
    btn.text:SetText(mark .. ListName(b))
    P.listText[#P.listText + 1] = ListName(b)
    if selected and selected.name == b.name then
      btn.bg:SetColorTexture(0.3, 0.5, 0.9, 0.35)
    else
      btn.bg:SetColorTexture(0, 0, 0, 0)
    end
    btn:Show()
  end
end

local function DrawHeader()
  if not selected then
    ui.name:SetText("")
    ui.info:SetText("Pick a build on the left, or click New to make your own.")
    return
  end
  ui.name:SetText(selected.name)
  ui.name:SetTextColor(selected.builtin and 0.7 or 1, selected.builtin and 0.7 or 1, selected.builtin and 0.7 or 1)
  local split = P.tree and T.Split(selected, P.tree) or "?"
  local parts = { ("%s points (%s)"):format(#selected.picks, split) }
  if selected.outdated then
    local what = "Same talents, in a different order."
    if P.tree then
      local old, new = T.PointsAt(selected, P.tree), T.PointsAt(selected.newer, P.tree)
      for _, node in ipairs(P.tree.list) do
        if (old[node.id] or 0) ~= (new[node.id] or 0) then
          what = "On the trees, |r|cff40ff40+|r|cffffd100 and |r|cffff5050-|r|cffffd100 show what the update changes."
          break
        end
      end
    end
    table.insert(parts, 1, "|cffffd100Tactara has updated this build. You're still following your version. " .. what .. "|r")
  end
  if T.IsLevel60(selected) then
    local fits = P.tree and #T.Progress(selected, P.tree).offPlan == 0
    table.insert(parts, 1, fits and "|cffffd100For level 60.|r"
      or "|cffffd100For level 60. Your talents don't fit it: unlearn them at your class trainer (it costs gold), then use this build and click Learn all.|r")
  end
  if selected.source then
    local source = selected.source
    local s, e = source:find(" (" .. split .. ")", 1, true)      -- the split is already in front of it
    if s then source = source:sub(1, s - 1) .. source:sub(e + 1) end
    parts[#parts] = parts[#parts] .. "  |cff888888|||r  " .. source
  end
  if selected.notes then parts[#parts + 1] = selected.notes end
  ui.info:SetText(table.concat(parts, "\n"))
end

local function DrawSlider()
  local use = selected ~= nil and not T.IsLevel60(selected) and P.tree ~= nil
  if use then ui.level:Show(); ui.levelLabel:Show() else ui.level:Hide(); ui.levelLabel:Hide() end
  ui.levelLabel:SetText(viewLevel and ("At level |cffffd100%d|r"):format(viewLevel) or "Whole build")
end

-- Show the build as it is at this level (nil, or 60: the whole build).
function P.SetViewLevel(level)
  level = tonumber(level)
  if level then level = math.max(T.FIRST_LEVEL, math.floor(level + 0.5)) end
  if level and level >= T.MAX_LEVEL then level = nil end
  if level == viewLevel then return end
  viewLevel = level
  if ui.level then ui.level:SetValue(level or T.MAX_LEVEL) end
  P.Refresh()
end
function P.ViewLevel() return viewLevel end

local function DrawButtons()
  local active = T.ActiveBuild()
  local isActive = selected and active and active.name == selected.name
  if selected and selected.outdated then
    ui.use:SetText("Switch to update")
    ui.use:SetEnabled(true)
    ui.keep:Show()
    ui.points:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 308, 76)   -- beside "Keep mine"
  else
    ui.use:SetText(isActive and "Using this build" or "Use this build")
    ui.use:SetEnabled(selected ~= nil and not isActive)
    ui.keep:Hide()
    ui.points:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 210, 76)
  end
  local unspent = P.tree and P.tree.unspent or 0
  local canLearn = isActive and unspent > 0 and not T.blocked
  ui.learn:SetEnabled(canLearn)
  ui.learnAll:SetText(("Learn all (%d)"):format(unspent))
  ui.learnAll:SetEnabled(canLearn and unspent > 1)
  local mine = selected and not selected.builtin
  ui.undo:SetEnabled(selected ~= nil and #selected.picks > 0)
  ui.clear:SetEnabled(selected ~= nil and #selected.picks > 0)
  ui.delete:SetEnabled(mine and true or false)
  ui.share:SetEnabled(selected ~= nil)
  ui.copy:SetEnabled(selected ~= nil)
  ui.auto:SetChecked(TactaraCharDB.talentAutoLearn and true or false)
  ui.glow:SetChecked(TactaraCharDB.talentGlow ~= false)
  if T.blocked then
    ui.points:SetText(("%d to spend. WoW doesn't let addons learn talents: click the glowing talent in your talent window."):format(unspent))
  elseif P.tree then
    local spec = TactaraCharDB.specs and TactaraCharDB.specs[2] ~= nil or (TactaraCharDB.specGroup or 1) == 2
    ui.points:SetText(("%sTalent points: %d to spend, %d of %d earned."):format(
      spec and (((TactaraCharDB.specGroup or 1) == 2 and "Secondary" or "Primary") .. " spec.  ") or "",
      unspent, P.tree.earned, T.MAX_POINTS))
  else
    ui.points:SetText("")
  end
end

function P.Refresh()
  if not frame or not frame:IsShown() then return end
  P.tree, P.treeError = T.ReadTree()
  if selected then selected = Resolve(selected.name) end
  DrawList()
  DrawHeader()
  DrawSlider()
  DrawTrees()
  DrawOrder()
  DrawButtons()
end

function P.Select(name)
  selected = Resolve(name)
  clearArmed, deleteArmed = false, false
  if ui.clear then ui.clear:SetText("Clear") end
  if ui.delete then ui.delete:SetText("Delete") end
  Status("")
  P.Refresh()
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function Build()
  local templated
  frame, templated = SafeFrame("Frame", "TactaraTalentPlanner", UIParent, "BasicFrameTemplateWithInset")
  if not templated then
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
  end
  frame:SetSize(1010, 600)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:SetScript("OnShow", function() P.Refresh() end)
  if UISpecialFrames then table.insert(UISpecialFrames, "TactaraTalentPlanner") end

  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", frame, "TOP", 0, -6)
  ns.Style.Title(frame, title, "Tactara " .. ns.VersionText() .. " - talent planner")

  -- builds list
  local listTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  listTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -34)
  listTitle:SetText("Builds")
  ui.list = CreateFrame("Frame", nil, frame)
  ui.list:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -56)
  ui.list:SetSize(172, 380)
  ui.new = Button(frame, "New", 84)
  ui.new:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -446)
  ui.copy = Button(frame, "Copy", 84)
  ui.copy:SetPoint("LEFT", ui.new, "RIGHT", 4, 0)
  ui.import = Button(frame, "Import", 84)
  ui.import:SetPoint("TOPLEFT", ui.new, "BOTTOMLEFT", 0, -4)
  ui.delete = Button(frame, "Delete", 84)
  ui.delete:SetPoint("LEFT", ui.import, "RIGHT", 4, 0)
  ui.fromMine = Button(frame, "Start from my talents", 172)
  ui.fromMine:SetPoint("TOPLEFT", ui.import, "BOTTOMLEFT", 0, -4)

  -- build name and info
  ui.name = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
  ui.name:SetSize(260, 22)
  ui.name:SetPoint("TOPLEFT", frame, "TOPLEFT", 210, -32)
  ui.name:SetAutoFocus(false)
  ui.name:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    if selected and not selected.builtin then
      local new = self:GetText()
      if T.RenameCustom(selected.name, new) then
        Status("Renamed to \"" .. new .. "\".")
        P.Select(new)
      else
        Status("That name is taken (or empty).", true)
        self:SetText(selected.name)
      end
    end
  end)
  ui.name:SetScript("OnEditFocusGained", function(self)
    if selected and selected.builtin then
      self:ClearFocus()
      Status("Tactara's builds can't be renamed. Click Copy to make your own.")
    end
  end)
  ui.name:SetScript("OnEscapePressed", function(self) self:ClearFocus(); if selected then self:SetText(selected.name) end end)

  -- the level slider: your talents at that level, for leveling builds. Drawn
  -- here rather than from a game template, so it looks the same whatever the
  -- client has.
  ui.levelLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.levelLabel:SetPoint("TOP", frame, "TOPLEFT", 582, -30)
  ui.level = CreateFrame("Slider", nil, frame)
  ui.level:SetOrientation("HORIZONTAL")
  ui.level:SetSize(180, 16)
  ui.level:SetPoint("TOPLEFT", frame, "TOPLEFT", 492, -43)
  ui.level:SetHitRectInsets(0, 0, -4, -2)
  local track = ui.level:CreateTexture(nil, "BACKGROUND")
  track:SetPoint("LEFT", 2, 0)
  track:SetPoint("RIGHT", -2, 0)
  track:SetHeight(4)
  track:SetColorTexture(0.35, 0.35, 0.35, 0.9)
  ui.level:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
  ui.level:SetMinMaxValues(T.FIRST_LEVEL, T.MAX_LEVEL)
  ui.level:SetValueStep(1)
  ui.level:SetObeyStepOnDrag(true)
  ui.level:SetValue(T.MAX_LEVEL)
  ui.level:EnableMouseWheel(true)
  ui.level:SetScript("OnValueChanged", function(_, value) P.SetViewLevel(value) end)
  ui.level:SetScript("OnMouseWheel", function(_, delta) P.SetViewLevel((viewLevel or T.MAX_LEVEL) + delta) end)
  ui.level:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Your talents at a level")
    GameTooltip:AddLine("Drag to see which talents this build has at any level from 10 to 60. The mouse wheel moves one level at a time.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  ui.level:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- to the rotation window, the way its Talents button comes here
  ui.rotations = Button(frame, "Rotations", 90)
  ui.rotations:SetPoint("TOPLEFT", frame, "TOPLEFT", 690, -32)
  ui.rotations:SetScript("OnClick", function()
    frame:Hide()
    ns.Editor.Show()
  end)
  ui.rotations:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Rotations")
    GameTooltip:AddLine("Your rotation as text: see it, pick another one, edit it or write your own (/tac).", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  ui.rotations:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- trees
  ui.treeArea = CreateFrame("Frame", nil, frame)
  ui.treeArea:SetPoint("TOPLEFT", frame, "TOPLEFT", 210, P.TREES_TOP)
  ui.treeArea:SetSize(3 * (4 * CELL + 16), 7 * CELL + 30)
  ui.noTree = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  ui.noTree:SetPoint("CENTER", ui.treeArea, "CENTER")

  -- about the build: under the trees, where a long text has room. The fixed
  -- height cuts off anything longer instead of running into the line below.
  ui.info = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.info:SetPoint("TOPLEFT", frame, "TOPLEFT", 212, P.INFO_TOP)
  ui.info:SetWidth(560)
  ui.info:SetHeight(P.INFO_HEIGHT)
  ui.info:SetJustifyH("LEFT")
  ui.info:SetJustifyV("TOP")

  -- the build point by point
  local orderTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  orderTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", 796, -34)
  orderTitle:SetText("Level by level")
  ui.orderTitle = orderTitle
  local okS, scroll = pcall(CreateFrame, "ScrollFrame", "TactaraTalentOrderScroll", frame, "UIPanelScrollFrameTemplate")
  if not okS or not scroll then scroll = CreateFrame("ScrollFrame", "TactaraTalentOrderScroll", frame) end
  scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 794, -56)
  scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -30, 104)
  ui.orderChild = CreateFrame("Frame", nil, scroll)
  ui.orderChild:SetSize(180, 10)
  scroll:SetScrollChild(ui.orderChild)
  ui.orderText = ui.orderChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.orderText:SetPoint("TOPLEFT", 2, -2)
  ui.orderText:SetWidth(176)
  ui.orderText:SetJustifyH("LEFT")
  ui.orderText:SetSpacing(2)

  -- bottom: using and learning
  ui.points = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  ui.points:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 210, 76)
  ui.use = Button(frame, "Use this build", 130)
  ui.use:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 210, 44)
  ui.keep = Button(frame, "Keep mine", 90)
  ui.keep:SetPoint("BOTTOMLEFT", ui.use, "TOPLEFT", 0, 4)
  ui.keep:Hide()
  ui.learn = Button(frame, "Learn next", 100)
  ui.learn:SetPoint("LEFT", ui.use, "RIGHT", 6, 0)
  ui.learnAll = Button(frame, "Learn all", 110)
  ui.learnAll:SetPoint("LEFT", ui.learn, "RIGHT", 6, 0)
  ui.undo = Button(frame, "Undo", 70)
  ui.undo:SetPoint("LEFT", ui.learnAll, "RIGHT", 22, 0)
  ui.clear = Button(frame, "Clear", 70)
  ui.clear:SetPoint("LEFT", ui.undo, "RIGHT", 6, 0)
  ui.share = Button(frame, "Share", 70)
  ui.share:SetPoint("LEFT", ui.clear, "RIGHT", 6, 0)

  ui.auto = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
  ui.auto:SetSize(24, 24)
  ui.auto:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 206, 14)
  ui.autoLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.autoLabel:SetPoint("LEFT", ui.auto, "RIGHT", 2, 0)
  ui.autoLabel:SetText("Learn the next points automatically when I level up")
  ui.glow = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
  ui.glow:SetSize(24, 24)
  ui.glow:SetPoint("LEFT", ui.autoLabel, "RIGHT", 16, 0)
  ui.glowLabel = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  ui.glowLabel:SetPoint("LEFT", ui.glow, "RIGHT", 2, 0)
  ui.glowLabel:SetText("Glow the next talent in my talent window")

  statusText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  statusText:SetPoint("TOPLEFT", frame, "TOPLEFT", 796, -502)
  statusText:SetWidth(196)
  statusText:SetJustifyH("LEFT")

  -- actions
  ui.new:SetScript("OnClick", function()
    local b = T.SaveCustom({ name = T.UniqueName("My build"), class = ns.GetClassToken(), picks = {} })
    Status("New build. Click talents in the order you want them, starting at level 10.")
    P.Select(b.name)
  end)
  ui.fromMine:SetScript("OnClick", function() P.FromMyTalents() end)
  ui.copy:SetScript("OnClick", function()
    if not selected then return end
    local copy = { name = T.UniqueName(selected.name), class = selected.class or ns.GetClassToken(),
      tree = selected.tree, notes = selected.notes, level = selected.level,
      source = selected.builtin and ("based on " .. selected.name) or selected.source, picks = {} }
    for i, p in ipairs(selected.picks) do copy.picks[i] = p end
    T.SaveCustom(copy)
    P.Select(copy.name)
    Status("Copied. This one is yours to change.")
  end)
  ui.delete:SetScript("OnClick", function(self)
    if not selected or selected.builtin then return end
    if not deleteArmed then deleteArmed = true; self:SetText("Sure?") return end
    local name = selected.name
    T.DeleteCustom(name)
    deleteArmed = false
    self:SetText("Delete")
    selected = nil
    Status("Deleted \"" .. name .. "\".")
    P.Refresh()
  end)
  ui.import:SetScript("OnClick", function()
    ns.ShowCopyText("Import a talent build", "", {
      editable = true, button = "Import",
      hint = "Paste a build (Ctrl+V), then click Import.",
      onAccept = function(text)
        local b = T.Parse(text)
        if #b.picks == 0 then Status("That doesn't look like a talent build.", true) return false end
        b.class = b.class or ns.GetClassToken()
        b.name = T.UniqueName(b.name or "Imported build")
        T.SaveCustom(b)
        P.Select(b.name)
        Status(("Imported \"%s\" (%d points)."):format(b.name, #b.picks))
        return true
      end,
    })
  end)
  ui.share:SetScript("OnClick", function()
    if selected then ns.ShowCopyText("Share \"" .. selected.name .. "\"", T.Export(selected)) end
  end)
  ui.keep:SetScript("OnClick", function()
    local name = T.KeepMine()
    if name then P.Select(name); Status(("Saved as \"%s\". It's yours now and won't change."):format(name)) end
  end)
  ui.use:SetScript("OnClick", function()
    if not selected then return end
    if selected.outdated then
      local name = selected.name
      T.AcceptUpdate()
      P.Select(name)
      Status("Now following Tactara's updated build.")
      return
    end
    T.SetActive(selected.name)
    Status(("Using \"%s\". Learn next, Learn all, the reminders and the glow follow it."):format(selected.name))
    P.Refresh()
  end)
  local function DoLearn(count)
    local learned, why = T.Learn(count)
    if learned then
      Status(("Learning %d point%s..."):format(#learned, #learned == 1 and "" or "s"))
    else
      Status("Couldn't learn: " .. tostring(why), true)
    end
  end
  ui.learn:SetScript("OnClick", function() DoLearn(1) end)
  ui.learnAll:SetScript("OnClick", function() DoLearn("all") end)
  ui.undo:SetScript("OnClick", function()
    if not selected or #selected.picks == 0 then return end
    local b = Editable()
    local removed = table.remove(b.picks)
    Save(b)
    Status("Took back " .. tostring(removed) .. ".")
  end)
  ui.clear:SetScript("OnClick", function(self)
    if not selected or #selected.picks == 0 then return end
    if not clearArmed then clearArmed = true; self:SetText("Sure?") return end
    clearArmed = false
    self:SetText("Clear")
    local b = Editable()
    b.picks = {}
    Save(b)
    Status("Cleared. Click talents in the order you want them.")
  end)
  ui.auto:SetScript("OnClick", function(self)
    TactaraCharDB.talentAutoLearn = self:GetChecked() and true or false
    Status(TactaraCharDB.talentAutoLearn
      and "When you level up, Tactara learns the next points of the build you're using (never in combat)."
      or "Tactara will remind you instead when you have points to spend.")
  end)
  ui.glow:SetScript("OnClick", function(self)
    TactaraCharDB.talentGlow = self:GetChecked() and true or false
    T.Refresh()
  end)
end

-- A new build of your own that starts with the talents you have now.
function P.FromMyTalents()
  local tree = T.ReadTree()
  if not tree then Status("Tactara can't read your talents right now.", true) return end
  local picks = T.FromCurrent(tree)
  if #picks == 0 then Status("You haven't learned any talents yet. Click New to plan from scratch.", true) return end
  local b = T.SaveCustom({ name = T.UniqueName("My talents"), class = ns.GetClassToken(),
    notes = "Started from the talents I had at level " .. tostring(UnitLevel and UnitLevel("player") or "?") .. ".", picks = picks })
  P.Select(b.name)
  Status(("Your %d point%s are in. Click talents to plan the rest, then Use this build."):format(#picks, #picks == 1 and "" or "s"))
  return b
end

function P.Show()
  if ns.IS_RETAIL then ns.Print(T.RETAIL_NOTE) return end
  if not frame then Build() end
  if not selected then
    local active = T.ActiveBuild()
    local pick = active and active.name
    if not pick and ns.activeName and T.GetBuild(ns.activeName) then pick = ns.activeName end
    if not pick then
      local list = T.BuildsForClass(ns.GetClassToken())
      pick = list[1] and list[1].name
    end
    selected = pick and Resolve(pick)
  end
  P.SetViewLevel(nil)
  frame:Show()
  P.Refresh()
end

function P.Toggle()
  if frame and frame:IsShown() then frame:Hide() else P.Show() end
end

function P.Selected() return selected end
P.debug = { buttons = talentButtons, ui = ui, status = function() return statusText and statusText:GetText() end }

T.OnChange(function() P.Refresh() end)
