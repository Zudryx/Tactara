-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Level coverage: every built-in rotation at every level from 1 to 60, with
-- the trainer spells of its class and the talents of its spec (test data in
-- tests/class_data.lua). At each level the main key, the AoE key and the
-- helper must have something to do:
--   * a step with at least one spell that works any time (not only on a
--     proc, low health, combo points...: D.CONDITIONAL), or
--   * at least a pull (a [keypress] "/cast [nocombat,harm] ..." line), which
--     the key fires and the displays show out of combat (ns.PullOnly).
-- Reported December 2026: Enhancement Shaman had nothing at levels 1-3
-- (Lightning Bolt was its only damage spell and the rotation didn't use it).
--
-- Usage: lua5.4 tests/level_coverage.lua Tactara

local dir = arg[1] or "Tactara"
local ns = { builtins = {} }
ns.RegisterBuiltin = function(text) ns.builtins[#ns.builtins + 1] = text end
local function load(path) assert(loadfile(dir .. "/" .. path))("Tactara", ns) end
load("Parser.lua")
local toc = assert(io.open(dir .. "/Tactara.toc")):read("a")
local files = 0
for path in toc:gmatch("(Rotations[\\/][%w_]+%.lua)") do
  load((path:gsub("\\", "/")))
  files = files + 1
end
assert(files > 0, "no rotation files in Tactara.toc")
local D = dofile("tests/class_data.lua")

local function HasRealSpell(step, cond)
  for _, s in ipairs(step.spells or {}) do if not cond[s] then return true end end
  return false
end

-- "ok", "pull only", "nothing", or "only situational spells"
local function KeyStatus(comp, cond)
  if #comp.steps == 0 then return ns.PullOnly(comp) and "pull only" or "nothing" end
  for _, st in ipairs(comp.steps) do if HasRealSpell(st, cond) then return "ok" end end
  return "only situational spells"
end

local fails, rotations, pullOnly = 0, 0, {}
for _, text in ipairs(ns.builtins) do
  local rot = ns.Parse(text)
  local name, class = text:match("name:%s*([^\n]+)"), text:match("class:%s*(%u+)")
  local spec = D.SPEC_OF[name]
  rotations = rotations + 1
  if not spec then
    print(("FAIL: %s has no spec in tests/class_data.lua (D.SPEC_OF)"):format(tostring(name)))
    fails = fails + 1
  else
    local cond = D.CONDITIONAL[class] or {}
    local bad = {}
    for level = 1, 60 do
      local known = {}
      for _, e in ipairs(D.BY_LEVEL[class] or {}) do if e[1] <= level then known[e[2]] = true end end
      for _, e in ipairs(D.TALENTS[spec] or {}) do if e[1] <= level then known[e[2]] = true end end
      for s in pairs(D.ANY_CLASS) do known[s] = true end
      local env = { isKnown = function(s) return known[s] == true end, hasBuff = function() return false end,
        level = level }
      local main, aoe = ns.Compile(rot, "main", env), ns.Compile(rot, "aoe", env)
      local m, a = KeyStatus(main, cond), KeyStatus(aoe, cond)
      local prio = 0
      for _, e in ipairs(main.priority or {}) do if not cond[e.spell] then prio = prio + 1 end end
      local h = (#main.steps > 0 or prio > 0) and "ok" or (ns.PullOnly(main) and "pull only" or "nothing")
      local okM, okA, okH = m == "ok" or m == "pull only", a == "ok" or a == "pull only", h ~= "nothing"
      if not (okM and okA and okH) then
        bad[#bad + 1] = ("level %d: main key %s, AoE key %s, helper %s"):format(level, m, a, h)
      elseif m == "pull only" then
        pullOnly[name] = pullOnly[name] or { first = level }
        pullOnly[name].last = level
      end
    end
    for i, b in ipairs(bad) do
      if i > 5 then print(("      ... and %d more levels"):format(#bad - 5)) break end
      print(("FAIL: %s %s"):format(name, b))
    end
    if #bad > 0 then fails = fails + 1 end
  end
end

for name, r in pairs(pullOnly) do
  print(("note: %s, levels %d-%d: nothing to cast yet, the key pulls and auto-attacks"):format(name, r.first, r.last))
end
if fails == 0 then
  print(("LEVEL COVERAGE PASSED: %d rotations, levels 1-60"):format(rotations))
  os.exit(0)
end
print(("LEVEL COVERAGE: %d rotation(s) with nothing to do at some level"):format(fails))
os.exit(1)
