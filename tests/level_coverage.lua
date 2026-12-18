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

-- Hold until cast: at every level the macro fits the game's limit, uses only
-- spells you know, and never gets stuck in a simulated fight.
local Sim, holdLevels = dofile("tests/hold_sim.lua"), 0
math.randomseed(1)
local function HoldProblem(main, known)
  if not main.hold then return main.holdTooLong and "hold macro too long" or "no hold macro" end
  for _, text in ipairs(main.hold.turns) do
    if #text > 255 then return "hold macro over 255 characters" end
    local _, casts = text:gsub("/cast", "")
    if casts ~= 1 then return "a hold press tries more than one skill: one that isn't ready would block the rest" end
  end
  for _, list in ipairs({ main.hold.first, main.hold.seq }) do
    for _, s in ipairs(list) do if not known[s] then return "hold macro casts " .. s .. ", which you don't have" end end
  end
  for _, keep in ipairs({ true, false }) do
    for _, miss in ipairs({ 0, 0.1, 0.3 }) do
      local short = Sim(main, true, { miss = miss, keep = keep, seconds = 1200, enemy = 20, pull = 2 })
      local r = Sim(main, true, { miss = miss, keep = keep, seconds = 1200, enemy = 180, pull = 1 })
      r.gap = math.max(r.gap, short.gap)
      if r.gap > 15 then return ("hold key stuck for %d seconds (miss %d%%)"):format(r.gap, miss * 100) end
      local opened = Sim(main, true, { miss = miss, keep = keep, seconds = 1200, enemy = 20, pull = 1, opener = 4 })
      if opened.gap > 15 then return "hold key stuck after an opener" end
      if not short.finishers.Eviscerate then return "hold key never gets to Eviscerate in short fights" end
      for _, s in ipairs(main.hold.first) do
        if s ~= "Riposte" and not short.uses[s] then return "hold key never casts " .. s end
      end
      for _, s in ipairs(main.hold.seq) do
        if not r.finishers[s] and (s == "Eviscerate" or s == "Slice and Dice" or s == "Rupture" or s == "Death Mark") then
          return "hold key never gets to " .. s
        end
      end
    end
  end
  holdLevels = holdLevels + 1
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
      local hp = #rot.sections.hold > 0 and HoldProblem(main, known)
      if hp then bad[#bad + 1] = ("level %d: %s"):format(level, hp) end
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
  print(("hold until cast: %d rotation levels never stuck in simulated fights"):format(holdLevels))
  print(("LEVEL COVERAGE PASSED: %d rotations, levels 1-60"):format(rotations))
  os.exit(0)
end
print(("LEVEL COVERAGE: %d rotation(s) with nothing to do at some level"):format(fails))
os.exit(1)
