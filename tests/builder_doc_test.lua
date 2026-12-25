-- RotationDoc.lua: the line-based edits behind the builder view.
-- For every built-in rotation of both games: reading and writing changes
-- nothing, the steps are exactly the ones the parser sees, and thousands of
-- random edits give the same rotation as the same edits on a plain list,
-- without touching a comment, another section or a check.
--   lua tests/builder_doc_test.lua Tactara
local root = arg[1]
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; print("  FAIL: " .. msg) end end

local ns = {}
local texts = {}
function ns.RegisterBuiltin(text) texts[#texts + 1] = text end
assert(loadfile(root .. "/Parser.lua"))("Tactara", ns)
assert(loadfile(root .. "/RotationDoc.lua"))("Tactara", ns)
local function loadRotations(list, dir)
  for line in io.open(list):read("a"):gmatch("[^\r\n]+") do
    if not line:find("^#") and line:find("^Rotations\\") then
      assert(loadfile(dir .. "/" .. line:gsub("\\", "/")))("Tactara", ns)
    end
  end
end
loadRotations(root .. "/Tactara.toc", root)
local forever = #texts
local retail = io.open(root .. "/Retail/Retail.toc")         -- not on WoW Forever's own branch
if retail then retail:close(); loadRotations(root .. "/Retail/Retail.toc", root .. "/Retail") end
check(forever == 28 and #texts == (retail and 68 or 28), ("rotations of both games: %d + %d"):format(forever, #texts - forever))

local Doc = ns.RotationDoc
local SECTIONS = { "keypress", "opener", "loop", "aoe", "aoeopener", "priority", "interrupt", "defensive" }
local STEPPED = { opener = true, loop = true, aoe = true, aoeopener = true }

-- what the parser makes of a text, as plain strings to compare
local function view(text, skip)
  local rot = ns.Parse(text)
  local out = {}
  local function conds(line)
    local c = {}
    for _, x in ipairs(line.conds) do c[#c + 1] = "@" .. x.kind .. " " .. x.arg end
    return line.cmd .. " " .. table.concat(c, " ")
  end
  for _, sec in ipairs(SECTIONS) do
    if sec ~= skip then
      for _, st in ipairs(rot.sections[sec]) do
        if STEPPED[sec] then
          local l = {}
          for _, line in ipairs(st.lines) do l[#l + 1] = conds(line) end
          out[#out + 1] = sec .. " " .. st.weight .. "x " .. table.concat(l, " > ")
        else
          out[#out + 1] = sec .. " " .. conds(st)
        end
      end
    end
  end
  return table.concat(out, "\n"), rot
end
local function comments(text)
  local c = {}
  for raw in (text .. "\n"):gmatch("(.-)\n") do
    if raw:match("^%s*#") then c[#c + 1] = raw end
  end
  return table.concat(c, "\n")
end
local function docView(doc, sec)
  local out = {}
  for _, st in ipairs(doc:Steps(sec)) do
    local l = {}
    for _, line in ipairs(st.lines) do l[#l + 1] = line.cmd .. "|" .. (line.tail or "") end
    out[#out + 1] = st.weight .. "x " .. table.concat(l, " > ")
  end
  return table.concat(out, "\n")
end
local function modelView(model)
  local out = {}
  for _, st in ipairs(model) do
    local l = {}
    for _, line in ipairs(st.lines) do l[#l + 1] = line.cmd .. "|" .. line.tail end
    out[#out + 1] = st.weight .. "x " .. table.concat(l, " > ")
  end
  return table.concat(out, "\n")
end

-- 1) reading changes nothing, and the steps are the parser's
for _, text in ipairs(texts) do
  local doc = Doc.New(text)
  local name = doc:Meta("name")
  check(doc:Text() == text, name .. ": read and written back is the same text")
  local rot = ns.Parse(text)
  for _, sec in ipairs(SECTIONS) do
    local want, got = rot.sections[sec], doc:Steps(sec)
    check(#want == #got, ("%s [%s]: %d steps, the parser has %d"):format(name, sec, #got, #want))
    for i, st in ipairs(got) do
      local w = want[i]
      if w and STEPPED[sec] then
        check(st.weight == w.weight and #st.lines == #w.lines, ("%s [%s] step %d"):format(name, sec, i))
        for k, line in ipairs(st.lines) do check(w.lines[k] and line.cmd == w.lines[k].cmd, ("%s [%s] step %d line %d"):format(name, sec, i, k)) end
      elseif w then
        check(st.lines[1].cmd == w.cmd, ("%s [%s] line %d"):format(name, sec, i))
      end
    end
  end
end

-- 2) random edits, next to the same edits on a plain list
local seed = 20261224
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return math.floor(seed / 65536) % n + 1 end
local edits = 0
local function fuzz(text, sec, rounds)
  local doc = Doc.New(text)
  local others, notes = view(text, sec), comments(text)
  local model = {}
  for _, st in ipairs(doc:Steps(sec)) do
    local s = { weight = st.weight, lines = {} }
    for _, l in ipairs(st.lines) do s.lines[#s.lines + 1] = { cmd = l.cmd, tail = l.tail or "" } end
    model[#model + 1] = s
  end
  local weighted = Doc.HasWeights(sec)
  for r = 1, rounds do
    local op, what = rnd(8), nil
    local n = #model > 0 and rnd(#model) or nil
    local k = n and rnd(#model[n].lines) or nil
    local new = { cmd = "/cast Test " .. r, tail = rnd(3) == 1 and "@if Something" or "" }
    if op == 1 or not n then
      local pos = rnd(#model + 1)
      what = "add step at " .. pos
      doc:AddStep(sec, pos, new.cmd, new.tail)
      table.insert(model, pos, { weight = 1, lines = { new } })
    elseif op == 2 and STEPPED[sec] then
      local pos = rnd(#model[n].lines + 1)
      what = ("add line at %d.%d"):format(n, pos)
      doc:AddLine(sec, n, pos, new.cmd, new.tail)
      table.insert(model[n].lines, pos, new)
    elseif op == 3 then
      what = ("remove line %d.%d"):format(n, k)
      doc:RemoveLine(sec, n, k)
      table.remove(model[n].lines, k)
      if #model[n].lines == 0 then table.remove(model, n) end
    elseif op == 4 then
      local to = rnd(#model)
      what = ("move step %d to %d"):format(n, to)
      doc:MoveStep(sec, n, to)
      table.insert(model, to, table.remove(model, n))
    elseif op == 5 and STEPPED[sec] then
      local m = rnd(#model)
      local pos = rnd(#model[m].lines + 1)
      what = ("move line %d.%d to %d.%d"):format(n, k, m, pos)
      local gotStep, gotPos = doc:MoveLine(sec, n, k, m, pos)
      local target, line = model[m], model[n].lines[k]
      if m == n and pos > k then pos = pos - 1 end
      table.remove(model[n].lines, k)
      table.insert(target.lines, pos, line)
      if #model[n].lines == 0 then table.remove(model, n) end
      if gotStep then
        check(model[gotStep] == target and target.lines[gotPos] == line, what .. ": says where the line went")
      end
    elseif op == 6 and STEPPED[sec] then
      local pos = rnd(#model + 1)
      what = ("split line %d.%d to %d"):format(n, k, pos)
      doc:SplitLine(sec, n, k, pos)
      if #model[n].lines == 1 then
        local st = table.remove(model, n)
        table.insert(model, pos > n and pos - 1 or pos, st)
      else
        local line = table.remove(model[n].lines, k)
        table.insert(model, pos, { weight = 1, lines = { line } })
      end
    elseif op == 7 and weighted then
      local w = rnd(9)
      what = ("weight %d of step %d"):format(w, n)
      doc:SetWeight(sec, n, w)
      model[n].weight = w
    elseif op == 8 then
      what = "remove step " .. n
      doc:RemoveStep(sec, n)
      table.remove(model, n)
    end
    if what then
      edits = edits + 1
      local got, want = docView(doc, sec), modelView(model)
      if got ~= want then
        check(false, ("%s [%s] %s:\n got\n%s\n want\n%s"):format(doc:Meta("name"), sec, what, got, want))
        return
      end
      -- the parser reads the new text the same way, and nothing else moved
      local after = doc:Text()
      if #ns.Parse(after).sections[sec] ~= #model or view(after, sec) ~= others or comments(after) ~= notes then
        check(false, ("%s [%s] %s: the text around it changed"):format(doc:Meta("name"), sec, what))
        return
      end
    end
  end
end
for _, text in ipairs(texts) do
  for _, sec in ipairs({ "opener", "loop", "aoe", "interrupt", "defensive" }) do fuzz(text, sec, 60) end
end

-- 3) texts that are written differently
fuzz("name: Odd\n[loop]\n    /cast A\n\t/cast B\n# note\n\t/cast C @health 50\n/cast D\n[opener]\n/cast E\n[loop]\n   /cast F\n   3x /cast G\n", "loop", 400)
fuzz("name: Empty\n[loop]", "loop", 200)
fuzz("name: None\nclass: WARRIOR\n\n\n", "opener", 200)
do
  local doc = Doc.New("name: X\r\n[loop]\r\n/cast A\r\n")
  check(doc:Text() == "name: X\n[loop]\n/cast A\n", "Windows line ends read like the parser does")
end

-- 4) where ground spells land, health checks, weights, names, copying
do
  local doc = Doc.New("name: X\n[loop]\n2x /cast Blizzard\n    /cast [mod] A; B\n    /cast [harm,nodead] Penance\n    /startattack\n[defensive]\n/cast Blur\n/cast Darkness @health 35 @enemies 2\n/cast Third @health above 60\n")
  local function line(k) return doc:Steps("loop")[1].lines[k] end
  check(Doc.Aim(line(1)) == "normal" and Doc.Aim(line(2)) == "custom" and Doc.Aim(line(3)) == "custom" and Doc.Aim(line(4)) == "custom", "aim of each kind of line")
  doc:SetAim("loop", 1, 1, "cursor")
  check(line(1).cmd == "/cast [@cursor] Blizzard" and Doc.Aim(line(1)) == "cursor" and line(1).weight == 2, "aim at the mouse: " .. line(1).cmd)
  doc:SetAim("loop", 1, 1, "player"); check(line(1).cmd == "/cast [@player] Blizzard", "aim at your feet")
  doc:SetAim("loop", 1, 1, "normal"); check(line(1).cmd == "/cast Blizzard", "aim back to normal")
  check(doc:SetAim("loop", 1, 3, "cursor") == nil and line(3).cmd == "/cast [harm,nodead] Penance", "other conditions are left alone")
  doc:SetHealth("defensive", 1, 1, 50); doc:SetHealth("defensive", 2, 1, 40)
  check(doc:Text():find("/cast Blur @health 50\n/cast Darkness @health 40 @enemies 2\n", 1, true), "health checks: " .. doc:Text())
  check(doc:SetHealth("defensive", 3, 1, 40) == nil and doc:Text():find("@health above 60", 1, true), "'above' is left to the text view")
  doc:SetHealth("defensive", 1, 1, 500); check(Doc.Health(doc:Steps("defensive")[1].lines[1]) == 95, "health is capped")
  doc:SetWeight("loop", 1, 99); check(doc:Steps("loop")[1].weight == ns.MAX_WEIGHT, "weight is capped")
  doc:SetMeta("name", "New name"); check(ns.Parse(doc:Text()).name == "New name", "rename")
  check(doc:CopySteps("loop", "aoe") == 1, "copy the loop")
  local rot = ns.Parse(doc:Text())
  check(#rot.sections.aoe == 1 and #rot.sections.aoe[1].lines == 4 and rot.sections.aoe[1].weight == ns.MAX_WEIGHT, "the AoE key starts from the loop")
  check(Doc.New("[loop]\n/cast A"):SetMeta("name", "Y") == "Y", "a text without a name gets one")
end

if fails == 0 then print(("BUILDER DOC TEST PASSED: %d rotations, %d random edits"):format(#texts, edits)) os.exit(0) end
print(fails .. " FAILURE(S)"); os.exit(1)
