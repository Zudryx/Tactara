-- The /tac window in WoW Forever: the checks tests/builder_test.lua runs with
-- "forever", as every class, with the spells of tests/class_data.lua.
local D = dofile("tests/class_data.lua")
local F = {}

-- A character's spellbook: General, then one tab with what the class and its
-- talents have at this level (the names count, not which tab they're on).
local nextID, idOf = 900000, {}
local function ID(name)
  if not idOf[name] then nextID = nextID + 1; idOf[name] = nextID end
  return idOf[name]
end
function F.character(class, spec, level)
  local d = { class = class, spec = spec, specID = nil, level = level, lines = {}, items = {}, names = {}, ids = {} }
  local function tab(name) d.lines[#d.lines + 1] = { name = name, itemIndexOffset = #d.items, numSpellBookItems = 0 } end
  local function add(name, passive, id)
    id = id or ID(name)
    d.items[#d.items + 1] = { name = name, spellID = id, actionID = id, iconID = 100000 + id, itemType = 1, isPassive = passive or false, isOffSpec = false }
    d.lines[#d.lines].numSpellBookItems = d.lines[#d.lines].numSpellBookItems + 1
    d.ids[id] = name
    if name ~= "Attack" then d.names[name] = id end
  end
  tab("General")
  add("Attack", false, 6603); add("Shoot"); add("Dodge", true); add("Berserking")
  tab(class)
  for _, e in ipairs(D.BY_LEVEL[class]) do if e[1] <= level then add(e[2]) end end
  for _, e in ipairs(D.TALENTS[spec] or {}) do if e[1] <= level then add(e[2]) end end
  d.add = add
  return d
end

function F.run(T)
  local ns, B, Doc, check, visible, click, layout = T.ns, T.B, T.Doc, T.check, T.visible, T.click, T.layout
  local E = ns.Editor
  local other = T.BOOK and "Plain look" or nil

  -- opening it, as an Arms Warrior
  SlashCmdList.TACTARA(""); T.runTimers()
  check(T.win() and visible(T.win()), "the window opens")
  check(ns.Book.On() == T.BOOK, "the open book when Forever's pages are there, the plain window when not")
  check(ns.activeName == "Warrior - Arms", "the Arms rotation is in use: " .. tostring(ns.activeName))
  check(visible(B.panel) and not visible(T.textBox()), "it opens in the builder")
  check(T.editText() == ns.builtin["Warrior - Arms"], "opening it changes nothing")
  layout()
  if T.BOOK then
    local names = {}
    for _, t in ipairs(ns.Book.Tabs()) do names[#names + 1] = t[2] end
    check(table.concat(names, " ") == "Builder Rotations Talents Settings", "the book's tabs: " .. table.concat(names, " "))
  else
    check(visible(E.buttons.talents) and visible(E.buttons.view) and visible(E.buttons.settings), "the plain window has Talents, the view button and Settings")
  end

  -- your spells: the General tab's at the end, Attack and passives not, one per name with its highest rank
  local function turn(by) B.palette._scripts.OnMouseWheel(B.palette, -by) end   -- a page in the book, a row in the plain window
  local function all()                                     -- every spell in the list, in order, with its ID
    local list = {}
    for _ = 1, 9 do turn(-1) end
    for _ = 1, 9 do
      for _, c in ipairs(B.cells) do
        if c._shown and c.spell then list[#list + 1] = c.spell end
      end
      turn(1)
    end
    for _ = 1, 9 do turn(-1) end
    local out, had = {}, {}
    for _, s in ipairs(list) do if not had[s] then had[s] = true; out[#out + 1] = s end end
    return out
  end
  local function spell(name)                               -- its icon, after turning to it
    for _ = 1, 9 do turn(-1) end
    for _ = 1, 9 do if T.cell(name) then return T.cell(name) end turn(1) end
  end
  local list = all()
  check(#list > 30 and list[#list].name == "Berserking" and list[#list - 1].name == "Shoot", "the General tab's spells come last: " .. list[#list].name)
  check(spell("Mortal Strike") and spell("Heroic Strike") and not spell("Attack") and not spell("Dodge"), "Warrior spells, without Attack and passives")
  local who = F.character("WARRIOR", "arms", 60)
  who.add("Heroic Strike", false, 78123)
  T.play(who); ns.Rebuild("test"); E.OnRebuilt()
  local count = 0
  for _, s in ipairs(all()) do if s.name == "Heroic Strike" then count = count + 1; check(s.id == 78123, "the highest rank") end end
  check(count == 1, "a spell with ranks is listed once: " .. count)

  -- a new rotation, like the one in use
  if T.BOOK then T.view("text") end
  click(E.buttons.new)
  check(B.nameBox._text == "My Arms", "New is named after the rotation in use: " .. B.nameBox._text)
  local fresh = ns.Parse(T.editText())
  check(fresh.meta.class == "WARRIOR" and not fresh.meta.spec and #fresh.sections.loop == 0, "New: the class and an empty loop")
  check(#fresh.sections.keypress > 0 and #fresh.sections.interrupt > 0, "New: attack and interrupts are filled in")
  click(B.tabs.loop)
  click(spell("Mortal Strike")); click(spell("Overpower")); click(spell("Slam"))
  T.drag(B.rows[3], B.rows[1], 0.5, 0.1)
  check(table.concat(T.steps("loop"), ", ") == "1x Slam, 1x Mortal Strike, 1x Overpower", "clicking and dragging: " .. table.concat(T.steps("loop"), ", "))
  click(E.buttons.save); T.runTimers(); click(E.buttons.use); T.runTimers()
  check(ns.activeName == "My Arms" and #ns.compiled.main.steps == 3, "saved and in use: " .. tostring(ns.activeName))

  -- the other look, with something unsaved
  click(B.rows[1].plus)
  local text = T.editText()
  if T.BOOK then
    check(E.buttons.look._text == other, "the book offers the plain window")
    click(E.buttons.look); T.runTimers()
    check(not ns.Book.On() and visible(T.win()) and T.editText() == text and visible(B.panel), "the plain window, with the same unsaved text")
    layout()
    check(visible(E.buttons.talents), "with its Talents button")
    T.view("text"); check(visible(T.textBox()), "and its text view"); T.view("builder")
    click(E.buttons.look); T.runTimers()
    check(ns.Book.On() and T.editText() == text, "and back to the book")
  else
    check(not E.buttons.look, "no button for a look the game has no art for")
  end
  E.Select("Warrior - Arms")
  local shows = 0
  for _, f in ipairs(T.allFrames) do if f._kind == "FontString" and visible(f) and tostring(f._text):find("may not start a fight", 1, true) then shows = shows + 1 end end
  check(shows == 0, "no retail warnings")

  -- the talent planner, one click away
  local opened, was = 0, ns.TalentPlanner.Show
  ns.TalentPlanner.Show = function() opened = opened + 1 end
  click(T.BOOK and ns.Book.views.talents or E.buttons.talents)
  check(opened == 1 and not visible(T.win()), "Talents closes the window and opens the planner")
  ns.TalentPlanner.Show = was
  E.Show(); T.runTimers()
  check(visible(T.win()), "and its Rotations button brings the window back")

  F.planner(T)

  if T.writeLayout then
    E.Select("Warrior - Arms"); click(B.tabs.loop); click(B.rows[3].main); T.runTimers()
    if os.getenv("LOOK") == "plain" then click(E.buttons.look); T.runTimers() end
    if os.getenv("VIEW") == "text" then T.view("text") end
    T.writeLayout()
    if os.getenv("VIEW") == "text" then T.view("builder") end
    if os.getenv("LOOK") == "plain" then click(E.buttons.look) end
  end

  -- every rotation of every class, at a few levels: it opens, every list shows, nothing changes
  TactaraCharDB.active = "auto"
  local rotations = 0
  for class in pairs(D.BY_LEVEL) do
    for _, level in ipairs({ 1, 20, 60 }) do
      for _, name in ipairs(ns.builtinOrder) do
        if ns.Parse(ns.builtin[name]).meta.class == class then
          rotations = rotations + 1
          T.play(F.character(class, D.SPEC_OF[name], level))
          local ok, err = pcall(ns.Rebuild, "test")
          check(ok, name .. " at " .. level .. ": " .. tostring(err))
          E.Select(name)
          for _, t in ipairs({ "opener", "loop", "aoe", "interrupt", "defensive" }) do
            local okC, errC = pcall(click, B.tabs[t])
            check(okC, name .. " " .. t .. ": " .. tostring(errC))
            local n = #Doc.New(ns.builtin[name]):Steps(t)
            check(visible(B.rows[1]) and (n == 0 or B.rows[1].name._text ~= ""), name .. " " .. t .. " is listed")
          end
          check(T.editText() == ns.builtin[name], name .. ": looking at it changes nothing")
          check(B.cells[1].spell, name .. " at " .. level .. ": has spells")
          local new = ns.Parse(ns.Builder.NewText())
          check(new.meta.class == class and #new.sections.keypress > 0 and new.name:find("^My "), name .. ": New works: " .. tostring(new.name))
        end
      end
    end
  end
  check(rotations == 28 * 3, "rotations looked at: " .. rotations)
end

---------------------------------------------------------------------------
-- The talent planner, in both looks, on every class's real trees
---------------------------------------------------------------------------
function F.planner(T)
  local ns, check, visible, click, rect = T.ns, T.check, T.visible, T.click, T.rect
  local P, TT, E = ns.TalentPlanner, ns.Talents, ns.Editor
  local install = dofile("tests/talent_api.lua")
  local function ui() return P.debug.ui end
  local function planner() return ns.Book.On() and TactaraTalentPlannerBook or TactaraTalentPlanner end
  local function talent(name) for _, b in ipairs(P.debug.buttons) do if visible(b) and b.node.name == name then return b end end end

  -- how many lines a text takes at this width: 6 pixels a letter at size 12
  local function Lines(text, w, size)
    local n = 0
    for line in (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "\n"):gmatch("(.-)\n") do n = n + math.max(1, math.ceil(#line * 5.9 * (size or 12) / 12 / w)) end
    return n
  end
  -- nothing leaves the window or lies on something else
  local function layout(what)
    local u, win = ui(), planner()
    local wl, wb, wr, wt = rect(win)
    local list = {}
    local function add(name, f) if f and visible(f) then list[#list + 1] = { name, f } end end
    for k, f in pairs(u) do
      if type(f) == "table" and f._kind and k ~= "treeArea" and k ~= "orderChild" and k ~= "orderText" and k ~= "noTree" and k ~= "autoLabel" and k ~= "glowLabel" then add(k, f) end
    end
    for _, b in ipairs(P.debug.buttons) do if visible(b) then add(b.node.name, b) end end
    for k, tab in pairs(u.tabs or {}) do add("tab " .. k, tab) end
    for i, a in ipairs(list) do
      local al, ab, ar, at = rect(a[2])
      if not a[1]:find("^tab ") then check(al >= wl and ar <= wr and ab >= wb and at <= wt, what .. ": " .. a[1] .. " is inside the window") end
      for j = i + 1, #list do
        local bl, bb, br, bt = rect(list[j][2])
        check(not (al < br - 0.5 and bl < ar - 0.5 and ab < bt - 0.5 and bb < at - 0.5), what .. ": " .. a[1] .. " lies on " .. list[j][1])
      end
    end
    if ns.Book.On() then
      -- no tree crosses the fold, or leaves its page
      local pl = rect(win.pages)
      local fold = pl + ns.Book.PAGES_W / 2
      for _, b in ipairs(P.debug.buttons) do
        if visible(b) then
          local l, _, r = rect(b)
          check(r < fold - 24 and l > pl + 240 or l > fold + 24 and r < pl + ns.Book.PAGES_W - 24, what .. ": " .. b.node.name .. " is on its page")
        end
      end
      check(Lines(u.info._text or "", ns.Book.RIGHT_W) * 12.5 <= P.BOOK.INFO_HEIGHT, what .. ": the text about the build fits: " .. tostring(u.info._text))
    end
  end

  install("warrior", 20)
  T.play(F.character("WARRIOR", "arms", 30)); ns.Rebuild("test")
  E.Show(); T.runTimers()
  local before = T.win()
  if ns.Book.On() then before:ClearAllPoints(); before:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 640, 392) end
  click(ns.Book.On() and ns.Book.views.talents or E.buttons.talents)
  check(visible(planner()) and not visible(before), "Talents opens the planner and closes the rotations")
  layout("Warrior")
  local shown = 0
  for _, b in ipairs(P.debug.buttons) do if visible(b) then shown = shown + 1 end end
  check(shown == 53, "all 53 Warrior talents: " .. shown)
  check(P.Selected().name == "Warrior - Arms", "on the build for the rotation: " .. P.Selected().name)

  -- your own build, a talent at a time
  click(ui().new); click(talent("Improved Rend")); click(talent("Improved Rend")); click(talent("Improved Rend"), "RightButton")
  check(#P.Selected().picks == 1 and P.Selected().name == "My build", "click adds a point, right-click takes it back")
  click(talent("Mortal Strike"))
  check((P.debug.status() or ""):find("Can't add"), "and says why a talent can't be taken yet: " .. tostring(P.debug.status()))
  P.Select("Warrior - Arms")
  P.SetViewLevel(25)

  if ns.Book.On() then
    local x, y = planner():GetCenter()
    check(x == 640 and y == 392, "it opens where the rotations were: " .. x .. ", " .. y)
    -- its two lists
    check(visible(ui().list) and visible(ui().new) and not visible(ui().orderScroll), "it starts with the builds")
    click(ui().orderTab)
    check(visible(ui().orderScroll) and visible(ui().orderTitle) and not visible(ui().list) and not visible(ui().new), "Level by level shows the points instead")
    layout("Warrior, level by level")
    check(not (ui().orderText._text or ""):find("|cffffffff") and not (ui().info._text or ""):find("|cffffd100"), "written in ink, not in light colors")
    click(ui().buildsTab)
    -- the other look, with the same build and level
    click(ui().look)
    check(not ns.Book.On() and visible(TactaraTalentPlanner) and not visible(TactaraTalentPlannerBook), "one click: the plain planner")
    check(P.Selected().name == "Warrior - Arms" and P.ViewLevel() == 25 and ui().level._value == 25, "with the same build and level: " .. tostring(P.ViewLevel()) .. ", " .. tostring(ui().level._value))
    x, y = TactaraTalentPlanner:GetCenter(); check(x == 640 and y == 392, "in the same place")
    layout("plain Warrior"); check((ui().orderText._text or ""):find("|cffffffff") or (ui().orderText._text or ""):find("|cff777777"), "in light colors again: " .. tostring(ui().orderText._text):sub(1, 60))
    click(ui().rotations); check(visible(TactaraEditor) and not visible(TactaraTalentPlanner), "the plain planner goes to the plain rotation window")
    click(E.buttons.talents)
    local made = #T.allFrames
    click(ui().look); check(ns.Book.On() and visible(TactaraTalentPlannerBook), "and back to the book")
    for _ = 1, 4 do click(ui().look) end
    check(#T.allFrames == made and ns.Book.On(), "back and forth makes nothing new")
    -- the tabs below
    click(ui().tabs.text); T.runTimers()
    check(visible(TactaraEditorBook) and visible(TactaraEditorBookText) and not visible(planner()), "Rotations: the rotation's text")
    x, y = TactaraEditorBook:GetCenter(); check(x == 640 and y == 392, "in the same place: " .. x .. ", " .. y)
    click(ns.Book.views.talents); click(ui().tabs.talents); check(visible(planner()), "Talents, twice, stays on the talents")
    click(ui().tabs.builder); T.runTimers()
    check(visible(TactaraEditorBook) and visible(T.B.panel), "Builder: the builder")
    click(ns.Book.views.talents)
  else
    check(not ui().look, "no button for a look the game has no art for")
    click(ui().rotations); check(visible(T.win()), "Rotations opens the rotation window"); click(E.buttons.talents)
  end

  -- more builds than fit: the mouse wheel moves through them
  for i = 1, 20 do TT.SaveCustom({ name = "Extra " .. i, class = "WARRIOR", picks = {} }) end
  P.Select("Extra 20"); layout("a long list")
  local function listed(name) for _, f in ipairs(T.allFrames) do if f.build and visible(f) and f.build.name == name then return f end end end
  check(listed("Extra 20") and not listed("Warrior - Arms"), "the build you picked is in sight")
  for _ = 1, 30 do ui().list._scripts.OnMouseWheel(ui().list, 1) end
  check(listed("Warrior - Arms") and not listed("Extra 20"), "scrolled up: Tactara's builds")
  for i = 1, 20 do TT.DeleteCustom("Extra " .. i) end
  P.Select("Warrior - Arms")

  if T.writeLayout and os.getenv("VIEW") == "talents" then
    P.SetViewLevel(tonumber(os.getenv("LEVEL"))); if os.getenv("PAGE") == "order" then click(ui().orderTab) end
    if os.getenv("LOOK") == "plain" then click(ui().look) end
    T.writeLayout(planner()); os.exit(0)
  end

  -- every class, every build of Tactara's, whole and halfway
  local looked = 0
  for class in pairs(D.BY_LEVEL) do
    install(class:lower(), 51)
    T.play(F.character(class, nil, 60)); ns.Rebuild("test")
    for _, b in ipairs(TT.BuildsForClass(class)) do
      if b.builtin then
        looked = looked + 1
        P.Select(b.name); layout(b.name)
        P.SetViewLevel(30); P.SetViewLevel(nil)
      end
    end
  end
  check(looked >= 55, "builds looked at: " .. looked)
  -- the longest text it can have: an updated level 60 build, for the longest notes
  if ns.Book.On() then
    local notices = "Tactara has updated this build. You're still following your version. On the trees, + and - show what the update changes.\n"
      .. "For level 60. Your talents don't fit it: unlearn them at your class trainer (it costs gold), then use this build and click Learn all.\n"
    local leveling = "Tactara has updated this build. You're still following your version. On the trees, + and - show what the update changes.\n"
    for class in pairs(D.BY_LEVEL) do
      for _, b in ipairs(TT.BuildsForClass(class)) do
        local n = Lines((TT.IsLevel60(b) and notices or leveling) .. "51 points (31/19/1)  |  " .. (b.source or "") .. "\n" .. (b.notes or ""), ns.Book.RIGHT_W, 11)
        check(n * 11.5 <= P.BOOK.INFO_HEIGHT, b.name .. " with an update: " .. n .. " lines")
      end
    end
  end
  planner():Hide()
  install("warrior", 0); T.play(F.character("WARRIOR", "arms", 60)); ns.Rebuild("test")
  if ns.Book.On() then TactaraDB.editorView = "builder" end
  E.Show(); T.runTimers()
end

return F
