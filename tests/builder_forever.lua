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

return F
