-- Checks the retail download's built-in rotations against the game:
--   lua5.4 tests/retail_rotations.lua build/retail/Tactara
-- (build it first: python3 .github/scripts/package.py --out build)
--
-- * every rotation parses without warnings, says "game: retail" and has the
--   spec: ID of a specialization of its class;
-- * every spell it names (casts and @if/@unless/@ifmissing/@lit) is one the
--   game listed for /tac probe spells (tests/retail_spells, made into
--   Retail/SpellIDs.lua): no guessed names;
-- * buff and debuff checks (@missing, @nodebuff) only with names a /tac
--   probe auras from the game has shown (tests/retail_spells/combat);
-- * played with the spells and talents of the characters the dumps came
--   from, the opener, the key and the AoE button each have something to do.
local root = arg[1] or "build/retail/Tactara"
local ns = {}
local function loadAddonFile(f)
  local fn = assert(loadfile(root .. "/" .. f))
  fn("Tactara", ns)
end
loadAddonFile("SpellIDs.lua")
loadAddonFile("Parser.lua")
ns.builtin, ns.builtinOrder = {}, {}
function ns.RegisterBuiltin(text)
  local rot = ns.Parse(text)
  assert(rot and rot.name, "builtin without name")
  ns.builtinOrder[#ns.builtinOrder + 1] = rot.name
  ns.builtin[rot.name] = text
end
function ns.RegisterTalentBuild() end
for line in io.open(root .. "/Tactara.toc"):read("a"):gmatch("[^\r\n]+") do
  if line:find("^Rotations") then loadAddonFile((line:gsub("\\", "/"))) end
end

local fails = 0
local function check(cond, msg)
  if not cond then fails = fails + 1; print("  FAIL: " .. msg) end
end

-- the dumps: specs per class, and what each character knew
local DUMPS = "tests/retail_spells"
local specs, knownBySpec = {}, {}
for fn in io.popen('ls "' .. DUMPS .. '"'):lines() do
  if fn:match("%.txt$") then
    local text = io.open(DUMPS .. "/" .. fn):read("a")
    local class, specName, specID = text:match(", (%u+) level %S+, specialization (.-) (%d+) %(")
    assert(class, fn .. ": no class/spec in the header")
    specID = tonumber(specID)
    specs[class] = specs[class] or {}
    specs[class][specID] = specName
    local known, inTalents, otherHero = {}, false, false
    for l in text:gmatch("[^\n]+") do
      if l:find("^====") then inTalents = true
      elseif l:find("^==") then
        -- the hero tree you didn't pick still reports its first talent as taken
        otherHero = l:find("^== Hero talents:") ~= nil and not l:find("(yours)", 1, true)
      elseif not otherHero then
        if inTalents then
          -- "Name (id) ... - taken 1/1", "choice: A (id) OR B (id) - took B"
          local took = l:match(" %- took (.+)$")
          if took then known[(took:gsub(" %(%d+%)$", ""))] = true
          elseif l:find(" %- taken ") then
            local name = l:match("^(.-) %(%d+%)")
            if name then known[name] = true end
          end
        elseif not l:find("other spec") and not l:find("not learned yet") then
          local name = l:match("^(.-) %(%d+%)")
          if name then known[name] = true end
        end
      end
    end
    knownBySpec[specID] = known
  end
end

-- buff and debuff names the game showed (/tac probe auras dumps)
local auras = {}   -- [class] = { player = {name=true}, target = {...} }
for fn in io.popen('ls "' .. DUMPS .. '/combat"'):lines() do
  if fn:match("%-auras%.txt$") then
    local text = io.open(DUMPS .. "/combat/" .. fn):read("a")
    local class = text:match(", (%u+) level")
    auras[class] = auras[class] or { player = {}, target = {} }
    local unit
    for l in text:gmatch("[^\n]+") do
      if l:find("^== On you") then unit = "player"
      elseif l:find("^== Yours on the target") then unit = "target"
      elseif unit then
        local name = l:match("^(.-) %(%d+%)")
        if name then auras[class][unit][name] = true end
      end
    end
  end
end

local SPELL_KIND = { ["if"] = true, ["unless"] = true, ["ifmissing"] = true, ["lit"] = true }
-- Out of a fight the key repeats its first step until the fight starts, so
-- that step has to reach the target: a buff on yourself or a spell placed
-- at your feet would never start it (Stormkeeper alone did, test 109).
local NO_PULL = { ["Stormkeeper"] = true, ["Soul Immolation"] = true, ["Consecration"] = true,
  ["Immolation Aura"] = true, ["Sigil of Flame"] = true, ["Sigil of Spite"] = true,
  ["Death and Decay"] = true, ["Ebon Might"] = true, ["Prescience"] = true, ["Shadowform"] = true,
  ["Moonkin Form"] = true, ["Bear Form"] = true, ["Cat Form"] = true }
local AURA_KIND = { ["missing"] = true, ["nodebuff"] = true }

print(("retail rotations: %d"):format(#ns.builtinOrder))
check(#ns.builtinOrder > 0, "no retail rotations found")
for _, name in ipairs(ns.builtinOrder) do
  local rot = ns.Parse(ns.builtin[name])
  local class = rot.meta.class
  check(#rot.warnings == 0, name .. ": parse warnings: " .. table.concat(rot.warnings, "; "))
  check(rot.meta.game == "retail", name .. ": needs 'game: retail'")
  check(rot.spec and specs[class] and specs[class][rot.spec],
    name .. ": spec " .. tostring(rot.spec) .. " isn't a " .. tostring(class) .. " specialization in the dumps")
  local ids = ns.SPELL_IDS[class] or {}
  local function known(n) return ids[n] ~= nil end
  for sec, list in pairs(rot.sections) do
    for _, item in ipairs(list) do
      for _, line in ipairs(item.lines or { item }) do
        for _, sp in ipairs(line.spells or {}) do
          check(known(sp), ("%s [%s] line %d: '%s' isn't in the game's list for %s"):format(name, sec, line.lineNo, sp, class))
        end
        for _, c in ipairs(line.conds or {}) do
          if SPELL_KIND[c.kind] and c.arg ~= "" then
            check(known(c.arg), ("%s line %d: @%s '%s' isn't in the game's list"):format(name, line.lineNo, c.kind, c.arg))
          end
          if AURA_KIND[c.kind] then
            local unit = c.kind == "missing" and "player" or "target"
            local seen = auras[class] and auras[class][unit][c.arg]
            check(seen, ("%s line %d: @%s %s: not a %s the game showed (/tac probe auras)")
              :format(name, line.lineNo, c.kind, c.arg, unit == "player" and "buff on you" or "debuff of yours"))
          end
        end
      end
    end
  end
  local open = rot.sections.opener and rot.sections.opener[1]
  local lead = open and open.lines[1]
  if lead then
    local sp = lead.spells and lead.spells[1]
    check(not NO_PULL[sp] and not lead.cmd:find("@player") and not lead.cmd:find("@cursor"),
      ("%s line %d: the opener starts with '%s', which doesn't reach your target, so the key would"
        .. " repeat it and never start the fight"):format(name, lead.lineNo, lead.cmd))
  end
  -- played by the dumps' characters
  local have = knownBySpec[rot.spec]
  if have then
    local comp = ns.Compile(rot, "main", { isKnown = function(n) return have[n] == true end })
    local aoe = ns.Compile(rot, "aoe", { isKnown = function(n) return have[n] == true end })
    check(#comp.steps > 0, name .. ": the key has nothing to do for the dump's character")
    check(#aoe.steps > 0, name .. ": the AoE button has nothing to do for the dump's character")
    local function show(c, label)
      local out = {}
      for i = 1, math.min(#c.steps, 24) do
        local s = c.steps[i]
        local spells = {}
        for _, sp in ipairs(s.spells or {}) do spells[#spells + 1] = sp end
        out[#out + 1] = table.concat(spells, " > ")
      end
      print(("  %s %s (%d steps): %s"):format(name, label, #c.steps, table.concat(out, " | ")))
    end
    show(comp, "key")
    show(aoe, "AoE")
  end
end

print(fails == 0 and "RETAIL ROTATIONS PASSED" or (fails .. " FAILURE(S)"))
os.exit(fails == 0 and 0 or 1)
