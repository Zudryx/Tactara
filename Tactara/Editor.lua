-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: in-game rotation editor (/tac)
-- Left: rotations for your class. Right: the rotation text.
-- Import = click New, paste, Save. Export = Select All, Ctrl+C.

local ADDON, ns = ...

local Editor = {}
ns.Editor = Editor

local frame, editBox, scrollFrame, header, status, listTitle
local listItems = {}
local buttons = {}
local selectedName   -- rotation currently loaded in the editor (nil = new / unsaved)
local dirty = false
local deleteArmed = false
local statusTimer = false
local textParts = {}         -- what only the text view shows
local kits = {}              -- the window in the look you're not using, once made: "book" or "plain"
local switching = false      -- the window is being shown in its other look

local MAX_LIST = 10

local HELP_LINES = {
  "Rotation format",
  "name: My Rotation    class: WARRIOR",
  "detect: Mortal Strike   (auto-pick when you know this spell)",
  " ",
  "[keypress]  lines added to every press (stance, /startattack)",
  "[opener]  steps played once at the start of each fight",
  "[loop]  steps repeated for the rest of the fight",
  "[aoe]  steps for the AoE button (optional)",
  "[priority]  rotation helper: best ready spell first",
  "[interrupt] / [defensive]  helper suggestions (red / orange)",
  " ",
  "3x /cast Spell   = this step comes up 3 times per loop",
  "Indented /cast lines = fallbacks: used while you don't have the spell",
  "  above, or its [condition] isn't met (not when it's on cooldown)",
  "@ifmissing Buff   only cast if that buff is missing",
  "@if Spell / @unless Spell   only if you do / don't know a spell",
  "@missing Buff  @nodebuff Debuff  @enemies 3  @health 35  (live checks)",
  "@creature Undead, Demon  @nopet  @combo 4  (live checks)",
  "tree: Arms   weapon: two-hand / dual / shield   (auto-pick)",
  "prefer: Talent, Talent   (pick between rotations on the same tree)",
  "# comment",
  " ",
  "Spells you haven't learned are skipped automatically.",
}

local function SafeFrame(ftype, name, parent, template)
  if template then
    local ok, f = pcall(CreateFrame, ftype, name, parent, template)
    if ok and f then return f, true end
  end
  return CreateFrame(ftype, name, parent), false
end

local function MakeButton(parent, text, width)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width or 90, 22)
  b:SetText(text)
  return b
end

local function InBuilder() return TactaraDB.editorView ~= "text" end

local function NewTemplate()
  if InBuilder() then return ns.Builder.NewText() end
  local class = ns.GetClassToken() or "ANY"
  return table.concat({
    "name: My Rotation",
    "class: " .. class,
    (ns.IS_RETAIL and ns.RetailSpec()) and ("spec: " .. ns.RetailSpec()) or "# detect: Some Talent Spell",
    "",
    "[keypress]",
    "/startattack [harm,nodead]",
    "",
    "[opener]",
    "/cast First Spell",
    "",
    "[loop]",
    "2x /cast Main Spell",
    "    /cast Fallback Spell",
    "1x /cast Other Spell",
    "",
    "# Or delete all of this and paste a rotation someone shared, then click Save.",
  }, "\n")
end

---------------------------------------------------------------------------
-- Status line (live check of the text being edited)
---------------------------------------------------------------------------

local function Say(fs, text) fs:SetText(ns.Book.Ink(text)) end   -- colors that read on paper, too

local function UpdateStatus()
  if not frame or not frame:IsShown() then return end
  local text = editBox:GetText()
  local rot = ns.Parse(text)
  if not rot then
    Say(status, "|cffff5555Nothing to read.|r")
    return
  end
  local env = ns.MakeEnv()
  local main = ns.Compile(rot, "main", env)
  local aoe = ns.Compile(rot, "aoe", env)
  local parts = {}
  if not rot.name then parts[#parts + 1] = "|cffff5555Needs a 'name:' line.|r" end
  local cls = rot.meta.class
  local mine = ns.GetClassToken()
  if cls and cls ~= "ANY" and mine and cls ~= mine then
    parts[#parts + 1] = ("|cffffaa00For %s, not your class.|r"):format(cls)
  end
  parts[#parts + 1] = ("At your level: main %d opener + %d loop steps, AoE %d + %d%s%s.")
    :format(main.openerCount, main.loopCount, aoe.openerCount, aoe.loopCount,
      aoe.aoeFallback and " (copies [loop])" or "", main.pull and (", pull: " .. main.pull) or "")
  local stuck = ns.IS_RETAIL and ns.StuckFirstStep(main)
  if stuck then
    parts[#parts + 1] = ("|cffffaa00%s may not start a fight: the key repeats step 1 until one does. Put an attack first.|r"):format(stuck)
  end
  local warns = {}
  for _, w in ipairs(rot.warnings) do warns[#warns + 1] = w end
  for _, w in ipairs(main.warnings) do warns[#warns + 1] = w end
  if #warns > 0 then
    parts[#parts + 1] = "|cffffaa00" .. warns[1] .. (#warns > 1 and (" (+" .. (#warns - 1) .. " more)") or "") .. "|r"
  end
  if dirty then parts[#parts + 1] = "|cffffd100Unsaved changes.|r" end
  Say(status, table.concat(parts, "  "))
end

local function QueueStatus()
  if statusTimer then return end
  statusTimer = true
  C_Timer.After(0.3, function()
    statusTimer = false
    UpdateStatus()
  end)
end

---------------------------------------------------------------------------
-- List + selection
---------------------------------------------------------------------------

local function UpdateHeader()
  local label
  if not selectedName then
    label = "New rotation (not saved yet)"
  else
    local tag = ""
    if ns.IsEdited(selectedName) then tag = "  |cffaaaaaa[built-in, edited]|r"
    elseif ns.IsBuiltin(selectedName) then tag = "  |cffaaaaaa[built-in]|r"
    else tag = "  |cffaaaaaa[yours]|r" end
    if selectedName == ns.activeName then tag = tag .. "  |cff00ff00ACTIVE|r" end
    label = selectedName .. tag
  end
  Say(header, label)

  deleteArmed = false
  if selectedName and ns.IsBuiltin(selectedName) then
    buttons.delete:SetText("Revert")
    if ns.IsEdited(selectedName) then buttons.delete:Enable() else buttons.delete:Disable() end
  else
    buttons.delete:SetText("Delete")
    if selectedName then buttons.delete:Enable() else buttons.delete:Disable() end
  end
  if selectedName then buttons.use:Enable() else buttons.use:Disable() end
  local auto = TactaraCharDB.active == "auto"
  buttons.auto:SetText(auto and "Auto-pick: ON" or "Auto-pick: OFF")
  buttons.highlight:SetText("Bar highlight: " .. (TactaraCharDB.highlight and "ON" or "OFF"))
  buttons.keyMain:SetText("Main key: " .. ns.KeyLabel("main"))
  buttons.keyAoE:SetText("AoE key: " .. ns.KeyLabel("aoe"))
  buttons.keyInt:SetText("Interrupt key: " .. ns.KeyLabel("interrupt"))
end

local function RefreshList()
  local class = ns.GetClassToken()
  local list = ns.ListRotations(class)
  listTitle:SetText(ns.Book.On() and "Your rotations" or ("Rotations (" .. (class or "?") .. ")"))
  for i = 1, MAX_LIST do
    local item = listItems[i]
    local r = list[i]
    if r then
      local label = r.name
      if r.edited then label = label .. " *" end
      if not r.builtin then label = label .. " |cff88ccff(yours)|r" end
      if r.name == ns.activeName then label = "|cff00ff00>|r " .. label end
      Say(item.text, label)
      item.name = r.name
      if r.name == selectedName then item.sel:Show() else item.sel:Hide() end
      item:Show()
    else
      item.name = nil
      item:Hide()
    end
  end
end

-- Put a rotation's text in the window, whichever view is up.
local function LoadText(text)
  editBox:SetText(text)
  editBox:SetCursorPosition(0)
  ns.Builder.Load(text, true)
end

-- Switch between the builder (spell icons) and the text. Same rotation:
-- each view opens with what the other one has right now, saved or not.
function Editor.SetView(view)
  TactaraDB.editorView = view
  local builder = InBuilder()
  if builder then
    editBox:ClearFocus()
    ns.Builder.Load(editBox:GetText())
  end
  if ns.Book.On() then ns.Book.ShowView(builder and "builder" or "text")
  else for _, part in ipairs(textParts) do part:SetShown(not builder) end end
  ns.Builder.SetShown(builder)
  buttons.view:SetText(builder and "Text view" or "Builder")
  buttons.selectall:SetEnabled(not builder)
end

function Editor.Select(name)
  if dirty and name ~= selectedName then
    ns.Print("Unsaved changes in the editor were discarded.")
  end
  selectedName = name
  LoadText(ns.GetRotationText(name) or "")
  dirty = false
  RefreshList()
  UpdateHeader()
  UpdateStatus()
end

---------------------------------------------------------------------------
-- Button actions
---------------------------------------------------------------------------

local function DoNew()
  if ns.Book.On() then Editor.SetView("builder") end       -- the book starts a new one with your spells
  selectedName = nil
  LoadText(NewTemplate())
  if not InBuilder() then editBox:SetFocus() end
  dirty = true
  RefreshList()
  UpdateHeader()
  UpdateStatus()
end

-- An empty page to paste a shared rotation into (the book's own button; the
-- plain window does it with New and Select All).
local function DoImport()
  selectedName = nil
  LoadText("")
  editBox:SetFocus()
  dirty = true
  RefreshList()
  UpdateHeader()
  Say(status, "Paste a rotation someone shared on the right page (Ctrl+V), then click Save.")
end

local function DoSave()
  local ok, res = ns.SaveRotation(editBox:GetText())
  if not ok then
    Say(status, "|cffff5555" .. tostring(res) .. "|r")
    return
  end
  selectedName = res
  dirty = false
  ns.Print("Saved '" .. res .. "'.")
  ns.RequestRebuild("editor save", 0.05)
  RefreshList()
  UpdateHeader()
  UpdateStatus()
end

local function DoUse()
  if not selectedName then return end
  if dirty then DoSave() end
  TactaraCharDB.active = selectedName
  ns.RequestRebuild("editor use", 0.05)
end

local function DoAuto()
  if TactaraCharDB.active == "auto" then
    TactaraCharDB.active = ns.activeName or "auto"
  else
    TactaraCharDB.active = "auto"
  end
  ns.RequestRebuild("editor auto", 0.05)
  UpdateHeader()
end

local function DoDelete()
  if not selectedName then return end
  if not deleteArmed then
    deleteArmed = true
    buttons.delete:SetText("Sure?")
    return
  end
  local name = selectedName
  local wasBuiltin = ns.IsBuiltin(name)
  ns.DeleteRotation(name)
  ns.Print((wasBuiltin and "Reverted '" or "Deleted '") .. name .. "'.")
  ns.RequestRebuild("editor delete", 0.05)
  if wasBuiltin then
    Editor.Select(name)
  else
    Editor.Select(ns.activeName)
  end
end

local function DoSelectAll()
  editBox:SetFocus()
  editBox:HighlightText()
  status:SetText("Text selected. Press Ctrl+C to copy it, then paste it anywhere to share.")
end

local function DoPreview()
  local rot = ns.Parse(editBox:GetText())
  if not rot then return end
  local env = ns.MakeEnv()
  local saved = ns.activeName
  ns.activeName = (rot.name or "unsaved") .. " (preview)"
  ns.PrintSequence(ns.Compile(rot, "main", env), "Main button")
  ns.PrintSequence(ns.Compile(rot, "aoe", env), "AoE button", true)
  ns.activeName = saved
end

---------------------------------------------------------------------------
-- Build the window
---------------------------------------------------------------------------

local function Build()
  local templated
  listItems, buttons = {}, {}
  local book = ns.Book.On() and ns.Book.CreateWindow("TactaraEditorBook") or nil
  if not book then ns.Book.Use(false) end
  local name = book and "TactaraEditorBook" or "TactaraEditor"
  if book then frame, templated = book, true
  else frame, templated = SafeFrame("Frame", "TactaraEditor", UIParent, "BasicFrameTemplateWithInset") end
  if not templated then
    frame:Hide()
    frame = nil
    frame = SafeFrame("Frame", "TactaraEditorPlain", UIParent, "BackdropTemplate")
    if frame.SetBackdrop then
      frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 8, right = 8, top = 8, bottom = 8 },
      })
    end
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
  end
  if not book then frame:SetSize(780, 500) end
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:SetScript("OnShow", function() Editor.OnShow() end)
  table.insert(UISpecialFrames, frame:GetName())

  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", frame, "TOP", 0, -6)
  if not book then ns.Style.Title(frame, title, "Tactara " .. ns.VersionText() .. " - one-button rotations") end

  -- left: rotation list
  listTitle = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  listTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -34)
  for i = 1, MAX_LIST do
    local item = CreateFrame("Button", nil, frame)
    item:SetSize(176, 18)
    item:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -52 - (i - 1) * 19)
    item.sel = item:CreateTexture(nil, "BACKGROUND")
    item.sel:SetAllPoints()
    item.sel:SetColorTexture(1, 0.82, 0, 0.18)
    item.sel:Hide()
    item.hl = item:CreateTexture(nil, "HIGHLIGHT")
    item.hl:SetAllPoints()
    item.hl:SetColorTexture(1, 1, 1, 0.08)
    item.text = item:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    item.text:SetPoint("LEFT", 4, 0)
    item.text:SetPoint("RIGHT", -2, 0)
    item.text:SetJustifyH("LEFT")
    item:SetScript("OnClick", function(self) if self.name then Editor.Select(self.name) end end)
    listItems[i] = item
  end

  local function KeyButton(which, y)
    local b = MakeButton(frame, "", 176)
    b:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, y)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, mouse)
      if mouse == "RightButton" then ns.Unbind(which) else ns.StartKeyCapture(which) end
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(({ aoe = "AoE rotation key", interrupt = "Interrupt key (best interrupt for your stance and gear)" })[which] or "Main rotation key")
      GameTooltip:AddLine("Left-click, then press any key (even one on your action bar).", 1, 1, 1, true)
      GameTooltip:AddLine("Your normal keybinds aren't changed. Right-click gives the key back.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  buttons.highlight = MakeButton(frame, "Bar highlight", 176)
  buttons.highlight:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 144)
  buttons.highlight:SetScript("OnClick", function() ns.HandleSlash("highlight") end)
  buttons.highlight:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Bar highlight")
    GameTooltip:AddLine("A pulsing blue border on the next spell on your action bars.", 1, 1, 1, true)
    GameTooltip:AddLine("Use it with the Tactara key, or on its own as a rotation helper: press the glowing spell and Tactara moves to the next one.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  buttons.highlight:SetScript("OnLeave", function() GameTooltip:Hide() end)
  buttons.keyMain = KeyButton("main", 118)
  buttons.keyAoE = KeyButton("aoe", 92)
  buttons.keyInt = KeyButton("interrupt", 66)

  buttons.new = MakeButton(frame, "New / Import", 176)
  buttons.new:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 40)
  buttons.new:SetScript("OnClick", DoNew)

  buttons.auto = MakeButton(frame, "Auto-pick", 176)
  buttons.auto:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 14)
  buttons.auto:SetScript("OnClick", DoAuto)
  buttons.auto:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Auto-pick")
    GameTooltip:AddLine("ON: Tactara switches rotation based on the talents you have (detect: line).", 1, 1, 1, true)
    GameTooltip:AddLine("OFF: it keeps using the one you chose with Use This.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  buttons.auto:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- right: header, text box, status, buttons
  header = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  header:SetPoint("TOPLEFT", frame, "TOPLEFT", 206, -34)
  header:SetJustifyH("LEFT")

  local help = MakeButton(frame, "?", 24)
  help:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -14, -30)

  local headW = ns.IS_RETAIL and 80 or 70                  -- WoW Forever has one more: Talents
  buttons.settings = MakeButton(frame, "Settings", headW)
  buttons.settings:SetPoint("RIGHT", help, "LEFT", -6, 0)
  buttons.settings:SetScript("OnClick", function()
    frame:Hide()
    ns.Options.Open()
  end)
  buttons.settings:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Settings")
    GameTooltip:AddLine("Displays, sizes, the bar glow, suggestions and keys, all on one page (Esc > Options > AddOns > Tactara).", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  buttons.settings:SetScript("OnLeave", function() GameTooltip:Hide() end)

  buttons.talents = MakeButton(frame, "Talents", headW)
  buttons.talents:SetPoint("RIGHT", buttons.settings, "LEFT", -6, 0)
  buttons.talents:SetScript("OnClick", function()
    frame:Hide()
    ns.TalentPlanner.Show()
  end)
  buttons.talents:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Talent planner")
    GameTooltip:AddLine("Your talent trees with Tactara's builds and your own, level 10 to 60, and a button to learn the next point.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  buttons.talents:SetScript("OnLeave", function() GameTooltip:Hide() end)
  if ns.IS_RETAIL then buttons.talents:Hide() end   -- the planner is WoW Forever's for now (T.RETAIL_NOTE)

  buttons.view = MakeButton(frame, "Text view", headW)
  buttons.view:SetPoint("RIGHT", ns.IS_RETAIL and buttons.settings or buttons.talents, "LEFT", -6, 0)
  buttons.view:SetScript("OnClick", function() Editor.SetView(InBuilder() and "text" or "builder") end)
  buttons.view:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Two views of the same rotation")
    GameTooltip:AddLine("Builder: your spells as icons. Click to add, drag to put in order, right-click to remove.", 1, 1, 1, true)
    GameTooltip:AddLine("Text: every detail, like checks, macro conditions and the helper's priorities.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  buttons.view:SetScript("OnLeave", function() GameTooltip:Hide() end)
  header:SetPoint("RIGHT", buttons.view, "LEFT", -8, 0)
  header:SetWordWrap(false)
  ns.Builder.Build(frame, { Changed = function(text)
    editBox:SetText(text)
    dirty = true
    UpdateHeader()
    UpdateStatus()
  end })
  help:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    for i, l in ipairs(HELP_LINES) do
      if i == 1 then GameTooltip:AddLine(l) else GameTooltip:AddLine(l, 1, 1, 1) end
    end
    GameTooltip:Show()
  end)
  help:SetScript("OnLeave", function() GameTooltip:Hide() end)

  local box = frame:CreateTexture(nil, "BACKGROUND")
  box:SetPoint("TOPLEFT", frame, "TOPLEFT", 200, -54)
  box:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 72)
  box:SetColorTexture(0, 0, 0, 0.45)

  local okScroll
  okScroll, scrollFrame = pcall(CreateFrame, "ScrollFrame", name .. "Scroll", frame, "UIPanelScrollFrameTemplate")
  if not okScroll or not scrollFrame then
    scrollFrame = CreateFrame("ScrollFrame", name .. "Scroll", frame)
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
      local cur, max = self:GetVerticalScroll(), self:GetVerticalScrollRange()
      self:SetVerticalScroll(math.max(0, math.min(max, cur - delta * 40)))
    end)
  end
  scrollFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 206, -58)
  scrollFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -34, 76)

  editBox = CreateFrame("EditBox", name .. "Text", scrollFrame)
  editBox:SetMultiLine(true)
  editBox:SetAutoFocus(false)
  editBox:SetFontObject(ChatFontNormal)
  editBox:SetWidth(530)
  editBox:SetHeight(360)
  editBox:SetMaxLetters(0)
  editBox:SetTextInsets(2, 2, 2, 2)
  editBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  editBox:SetScript("OnTextChanged", function(self, userInput)
    if userInput then
      dirty = true
      deleteArmed = false
    end
    if ScrollingEdit_OnTextChanged then pcall(ScrollingEdit_OnTextChanged, self, scrollFrame) end
    QueueStatus()
  end)
  if ScrollingEdit_OnCursorChanged then
    editBox:SetScript("OnCursorChanged", ScrollingEdit_OnCursorChanged)
  end
  if ScrollingEdit_OnUpdate then
    editBox:SetScript("OnUpdate", function(self, elapsed) ScrollingEdit_OnUpdate(self, elapsed, scrollFrame) end)
  end
  scrollFrame:SetScrollChild(editBox)
  textParts = { box, scrollFrame }
  scrollFrame:EnableMouse(true)
  scrollFrame:SetScript("OnMouseDown", function() editBox:SetFocus() end)

  status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 206, 50)
  status:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
  status:SetJustifyH("LEFT")
  status:SetWordWrap(true)

  local row = {
    { "save", "Save", DoSave, 80 },
    { "use", "Use This", DoUse, 90 },
    { "delete", "Delete", DoDelete, 80 },
    { "selectall", "Select All", DoSelectAll, 90 },
    { "preview", "Show Steps", DoPreview, 100 },
  }
  local prev
  for _, def in ipairs(row) do
    local b = MakeButton(frame, def[2], def[4])
    if prev then
      b:SetPoint("LEFT", prev, "RIGHT", 6, 0)
    else
      b:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 206, 14)
    end
    b:SetScript("OnClick", def[3])
    buttons[def[1]] = b
    prev = b
  end
  buttons.preview:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Show Steps")
    GameTooltip:AddLine("Prints the steps this text builds at your current level to chat, without saving.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  buttons.preview:SetScript("OnLeave", function() GameTooltip:Hide() end)

  if ns.Book.Available() then                              -- the other look, one click away
    buttons.look = MakeButton(frame, book and "Plain look" or "Book look", 90)
    buttons.look:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -14, 14)
    buttons.look:SetScript("OnClick", function() Editor.SetLook(book and "plain" or "book") end)
    buttons.look:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(book and "Switch to the plain window" or "Switch to the open book")
      GameTooltip:AddLine(book and "The simple dark window." or "The pages of the game's own spellbook.", 1, 1, 1, true)
      GameTooltip:AddLine("It has the same rotations and buttons, and keeps changes you haven't saved. Also in Settings: Rotation window.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    buttons.look:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end

  if book then
    ns.Book.ArrangeEditor({ frame = frame, header = header, status = status, listTitle = listTitle, listItems = listItems,
      buttons = buttons, help = help, box = box, scrollFrame = scrollFrame, editBox = editBox, import = DoImport,
      view = Editor.SetView, settings = function() frame:Hide(); ns.Options.Open() end,
      talents = function() frame:Hide(); ns.TalentPlanner.Show() end })
  end
  Editor.buttons = buttons
  Editor.listItems = listItems
  frame:Hide()
end

function Editor.OnShow()
  if not dirty and not (selectedName and ns.GetRotationText(selectedName)) then   -- a new one you haven't saved has no name yet
    selectedName = ns.activeName
  end
  if not dirty and not switching then
    LoadText(ns.GetRotationText(selectedName) or "")
  end
  Editor.SetView(TactaraDB.editorView)
  RefreshList()
  UpdateHeader()
  UpdateStatus()
end

-- Switch between the open book and the plain window on the spot: the same
-- rotation, saved or not, where the window was on the screen. Each look's
-- window is made the first time you use it, and kept.
function Editor.SetLook(look)
  local book = look ~= "plain"
  TactaraDB.windowLook = book and "book" or "plain"
  if not ns.Book.Available() or book == ns.Book.On() then return end
  if not frame then ns.Book.Use(book) return end
  local shown, text, cursor = frame:IsShown(), editBox:GetText(), editBox:GetCursorPosition()
  local x, y = frame:GetCenter()
  editBox:ClearFocus()
  GameTooltip:Hide()
  frame:Hide()
  kits[ns.Book.On() and "book" or "plain"] = { frame = frame, editBox = editBox, scrollFrame = scrollFrame, header = header,
    status = status, listTitle = listTitle, listItems = listItems, buttons = buttons, textParts = textParts }
  ns.Book.Use(book)
  ns.Builder.SwitchLook()
  local k = kits[TactaraDB.windowLook]
  if k then
    frame, editBox, scrollFrame, header, status = k.frame, k.editBox, k.scrollFrame, k.header, k.status
    listTitle, listItems, buttons, textParts = k.listTitle, k.listItems, k.buttons, k.textParts
    Editor.buttons, Editor.listItems = buttons, listItems
  else
    Build()
  end
  if x and y then
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
  end
  editBox:SetText(text)
  if cursor then editBox:SetCursorPosition(cursor) end
  switching = true
  frame:SetShown(shown)
  switching = false
end

function Editor.Toggle()
  if not frame then Build() end
  if frame:IsShown() then frame:Hide() else frame:Show() end
end

function Editor.Show()
  if not frame then Build() end
  frame:Show()
end

-- Called after every rebuild so the list shows the right active rotation.
function Editor.OnRebuilt()
  if frame and frame:IsShown() then
    RefreshList()
    UpdateHeader()
    UpdateStatus()
    if InBuilder() then ns.Builder.OnRebuilt() end
  end
end
