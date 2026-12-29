-- Whole fights through the real key: every built-in rotation, pressed at
-- different speeds, with WoW's /castsequence counted the way Blizzard's
-- CastSequenceManager.lua does. Skills to keep up (seals, DoTs, totems) must
-- stay up and not be cast over and over.
--   lua tests/key_fight.lua Tactara [v]
-- Cooldowns and cast times are rough (the level 60 ones, no talents).
local dir, verbose = arg[1] or "Tactara", arg[2] == "v"
local D = dofile("tests/class_data.lua")
local ns = { builtins = {} }
ns.RegisterBuiltin = function(t) ns.builtins[#ns.builtins + 1] = t end
ns.Locale = { English = function(s) return s end, Spell = function(s) return s end }
local wrapped = {}
local now, inCombat, enemy = 1000, false, true
local function frame()
  local f = { a = {} }
  function f:SetAttribute(k, v) self.a[k] = v end
  function f:GetAttribute(k) return self.a[k] end
  function f:GetFrameRef(k) return self.a["frameref-" .. k] end
  return setmetatable(f, { __index = function() return function() end end })
end
function CreateFrame() return frame() end
function SecureHandlerWrapScript(b, _, _, pre) wrapped[b] = assert(load("local self, button, down = ...\n" .. pre)) end
function SecureHandlerSetFrameRef(f, name, to) f.a["frameref-" .. name] = to end
function InCombatLockdown() return inCombat end
function GetTime() return now end
function GetCVarBool() return false end
function UnitLevel() return 60 end
function SecureCmdOptionParse(o)
  if o:find("%[combat%]") then return inCombat and "1" or "0" end
  if o:find("%[harm") then return enemy and "1" or "0" end
end
UIParent, TactaraCharDB = frame(), {}
local function load_(p) assert(loadfile(dir .. "/" .. p))("Tactara", ns) end
ns.IsSecret = function() return false end
load_("Parser.lua"); load_("Tracker.lua"); load_("Engine.lua")
for _, c in ipairs({ "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }) do load_("Rotations/" .. c .. ".lua") end
ns.NextStepIdx = function(comp, i) return i + 1 > #comp.steps and (comp.loopStart or 1) or i + 1 end
ns.HelperReset, ns.HelperSync, ns.HelperRefresh, ns.CheckLive, ns.InFight = function() end, function() end, function() end, function() return true end, function() return inCombat end
ns.useKeyDown = true
ns.Debug, ns.Print, ns.PullOnly = function() end, function() end, ns.PullOnly

local CD = { ["Holy Strike"] = 6, ["Judgement"] = 10, ["Swift Judgement"] = 10, ["Exorcism"] = 15, ["Holy Shock"] = 15, ["Light's Vigil"] = 30,
  ["Holy Shield"] = 10, ["Consecration"] = 8, ["Stormstrike"] = 10, ["Earth Shock"] = 6, ["Flame Shock"] = 6, ["Rage of the Farseer"] = 60,
  ["Lightning Mastery"] = 30, ["Chain Lightning"] = 6, ["Bestial Wrath"] = 120, ["Intimidation"] = 60, ["Rapid Fire"] = 300, ["Summon Hawk"] = 6,
  ["Arcane Shot"] = 6, ["Aimed Shot"] = 6, ["Multi-Shot"] = 10, ["Sniper Shot"] = 15, ["Mortal Strike"] = 6, ["Whirlwind"] = 10, ["Bloodthirst"] = 6,
  ["Shield Slam"] = 6, ["Thunder Clap"] = 4, ["Spearing Strike"] = 15, ["Primal Bite"] = 6, ["Faerie Fire"] = 6, ["Enrage"] = 60, ["Fire Blast"] = 8, ["Combustion"] = 180,
  ["Cold Snap"] = 600, ["Presence of Mind"] = 180, ["Arcane Wrath"] = 20, ["Mind Blast"] = 8, ["Devouring Plague"] = 180, ["Vampiric Embrace"] = 10,
  ["Penance"] = 10, ["Holy Fire"] = 10, ["Conflagrate"] = 10, ["Shadowburn"] = 15, ["Shank"] = 10, ["Cold Blood"] = 180, ["Adrenaline Rush"] = 300,
  ["Ghostly Strike"] = 20, ["Death Mark"] = 60, ["Shifting Power"] = 60, ["Bloodrage"] = 60, ["Righteous Fury"] = 1.5 }
local SHARED = { ["Earth Shock"] = "shock", ["Flame Shock"] = "shock", ["Summon Hawk"] = "arcane", ["Arcane Shot"] = "arcane" }
local CAST = { ["Wrath"] = 2, ["Starfire"] = 3, ["Lightning Bolt"] = 2.5, ["Chain Lightning"] = 2.5, ["Frostbolt"] = 2.5, ["Fireball"] = 3, ["Frostfire Bolt"] = 3,
  ["Pyroblast"] = 5, ["Arcane Blast"] = 2.5, ["Arcane Missiles"] = 4, ["Smite"] = 2.5, ["Mind Flay"] = 3, ["Holy Fire"] = 3, ["Penance"] = 2,
  ["Shadow Bolt"] = 2.5, ["Wrack"] = 2, ["Drain Life"] = 5, ["Immolate"] = 2, ["Incinerate"] = 2.5, ["Aimed Shot"] = 2.5, ["Sniper Shot"] = 3 }
local NEVER = { ["Hammer of Wrath"] = true, ["Raptor Strike"] = true, ["Mongoose Bite"] = true, ["Counterattack"] = true, ["Execute"] = true,
  ["Victory Rush"] = true, ["Riposte"] = true, ["Overpower"] = true, ["Revenge"] = true }     -- not up, or out of reach
local OFF_GCD = { ["Heroic Strike"] = true, ["Maul"] = true, ["Bloodrage"] = true, ["Judgement"] = true, ["Swift Judgement"] = true }
local QUEUE = 0.4

local failed, checked = 0, 0
local function check(ok, msg) checked = checked + 1; if not ok then failed = failed + 1; print("  FAIL: " .. msg) end end

-- one fight; returns casts = { { t, spell }, ... }, the compiled rotation
local seqs, free, cds, casts, going
local function trySpell(s)            -- "cast", "no" (ends the press) or nil: not a skill
  if s == "null" then return nil end
  if NEVER[s] then return "no" end
  if OFF_GCD[s] then                  -- never ends the press, and is tried behind one that did (recorded: Judgement)
    if (cds[s] or 0) <= now then cds[s] = now + (CD[s] or 0); casts[#casts + 1] = { t = now, spell = s, started = now, lands = now } end
    return nil
  end
  if now < free - QUEUE then return "no" end
  local at = math.max(now, free)
  local key = SHARED[s] or s
  if (cds[key] or 0) > at + 0.01 then return "no" end
  free = at + math.max(1.5, CAST[s] or 0)
  cds[key] = at + (CAST[s] or 0) + (CD[s] or 0)
  casts[#casts + 1] = { t = at, spell = s, started = at, lands = at + (CAST[s] or 0) }
  going[#going + 1] = casts[#casts]
  return "cast"
end
local function settle()                -- what has landed by now
  for i = #going, 1, -1 do
    if going[i].lands <= now then
      for _, e in pairs(seqs) do if e.spells[e.index] == going[i].spell then e.index = e.index + 1 end end
      table.remove(going, i)
    end
  end
  for k, e in pairs(seqs) do if now - e.used >= e.reset then seqs[k] = nil end end
end
local function newTarget() for k in pairs(seqs) do if k:find("target") then seqs[k] = nil end end end
local function press(b, comp)
  if wrapped[b](b, "LeftButton", true) == false then return end
  ns.OnSequenceClick(b, true)
  local text = b:GetAttribute("macrotext")
  local skip, ended = #comp.prefix, false
  for line in text:gmatch("[^\n]+") do
    if skip > 0 then skip = skip - 1
    else
      local r
      local reset, list = line:match("^/castsequence .-reset=(%S+) (.+)$")
      if reset then
        local key = line
        local e = seqs[key]
        if not e then
          e = { index = 1, spells = {}, reset = tonumber(reset:match("%d+")) }
          for s in list:gmatch("[^,]+") do e.spells[#e.spells + 1] = s:match("^%s*(.-)%s*$") end
          seqs[key] = e
        end
        e.used = now
        local pending = false
        for _, c in ipairs(going) do if c.spell == e.spells[e.index] then pending = true end end
        if not pending and not (ended and not OFF_GCD[e.spells[e.index]]) then r = trySpell(e.spells[e.index]) end
      else
        local s = line:match("^/cast%s+(.-)%s*$")
        s = s and s:gsub("%b[]", ""):gsub("^%s*!?", "")
        if s and not (ended and not OFF_GCD[s]) then r = trySpell(s) end
      end
      if r then ended = true end
    end
  end
end

-- upFor: a Seal cast before the fight has this many seconds left at its
-- start; switchAt: from the main key to the AoE key
local function fight(name, level, every, seconds, swapAt, upFor, switchAt)
  local class = ns.Parse(ns.byName[name]).meta.class
  local known = {}
  for _, e in ipairs(D.BY_LEVEL[class]) do if e[1] <= level then known[e[2]] = true end end
  for _, e in ipairs(D.TALENTS[D.SPEC_OF[name]] or {}) do if e[1] <= level then known[e[2]] = true end end
  UnitLevel = function() return level end
  TactaraCharDB.pressEvery = every
  local comp = ns.Compile(ns.Parse(ns.byName[name]), "main", { isKnown = function(s) return known[s] == true end, hasBuff = function() return true end, level = level })
  local groups = ns.Compile(ns.Parse(ns.byName[name]), "aoe", { isKnown = function(s) return known[s] == true end, hasBuff = function() return true end, level = level })
  ns.compiled = { main = comp, aoe = groups }
  now, inCombat, seqs, free, cds, casts, going = now + 10000, false, {}, 0, {}, {}, {}
  ns.LoadButton(ns.mainButton, comp); ns.LoadButton(ns.aoeButton, groups)
  if upFor then
    local real = ns.TrackedRemaining
    ns.TrackedRemaining = function() return upFor end
    ns.FightStarts()
    ns.TrackedRemaining = real
  end
  inCombat = true
  local start = now
  while now < start + seconds do
    if swapAt and now - start >= swapAt then newTarget(); swapAt = nil end
    local second = switchAt and now - start >= switchAt
    settle(); press(second and ns.aoeButton or ns.mainButton, second and groups or comp)
    now = now + every * (0.9 + 0.2 * math.random())
  end
  return casts, comp, start
end

ns.byName = {}
for _, text in ipairs(ns.builtins) do ns.byName[text:match("name:%s*([^\n]+)")] = text end
local names = {}
for n in pairs(ns.byName) do names[#names + 1] = n end
table.sort(names)
math.randomseed(7)

-- how often a skill was cast, and how much of the fight it was up
local function measure(list, start, spell, lasts)
  local n, up, till = 0, 0, start
  for _, c in ipairs(list) do
    if c.spell == spell then
      n = n + 1
      local from = math.max(c.lands, till)
      till = c.lands + lasts
      up = up + math.max(0, math.min(till, start + 240) - from)
    end
  end
  return n > 0 and 240 / n or 999, math.floor(up / 2.4)
end

-- each fight twice: with the skills cast on every turn of the loop, and kept up
local kept = 0
for _, name in ipairs(names) do
  for _, level in ipairs({ 12, 20, 40, 60 }) do
    for _, every in ipairs({ 0.2, 0.31, 0.6 }) do
      local list, comp, start = fight(name, level, every, 240)
      local keep, any = {}, false
      for i = comp.loopStart, #comp.steps do local u = comp.steps[i].upkeep; if u then keep[u.spell], any = u.seconds, true end end
      if any then
        local real = ns.SpellDuration
        ns.SpellDuration = nil
        local plain, _, start0 = fight(name, level, every, 240)
        ns.SpellDuration = real
        for spell, lasts in pairs(keep) do
          kept = kept + 1
          local each0, up0 = measure(plain, start0, spell, lasts)
          local each, up = measure(list, start, spell, lasts)
          if verbose then print(("%-26s L%-2d %.2fs  %-22s lasts %2d: every %5.1fs up %3d%%, before %5.1fs up %3d%%"):format(name, level, every, spell, lasts, each, up, each0, up0)) end
          local around = comp.loopCount * every          -- pressing slowly, once around the loop is all it takes
          check(each >= math.min(lasts * 0.62, around * 0.9), ("%s %d at %.2f: %s (%d sec) cast every %.1f sec"):format(name, level, every, spell, lasts, each))
          check(up >= up0 - 22, ("%s %d at %.2f: %s up only %d%%, %d%% before"):format(name, level, every, spell, up, up0))
        end
      end
    end
  end
end
check(kept > 100, "the skills to keep up are found: " .. kept)

-- fast or slow, a new target gets its own Serpent Sting and Rend soon
for _, w in ipairs({ { "Hunter - Beast Mastery", "Serpent Sting" }, { "Warrior - Arms", "Rend" } }) do
  local late = 0
  for i = 1, 40 do
    local list, _, start = fight(w[1], 30, 0.31, 40, 12)
    local first
    for _, c in ipairs(list) do if c.spell == w[2] and c.t - start >= 12 and not first then first = c.t - start - 12 end end
    late = late + (first or 28)
  end
  if verbose then print(("%s on a new target after %.1f sec"):format(w[2], late / 40)) end
  check(late / 40 <= 7, w[2] .. " on a new target, on average after " .. late / 40 .. " sec")
end

-- a Seal cast on the way in counts: not again right away, and no long gap
-- when it runs out; the same when you switch to the AoE key
for _, name in ipairs({ "Paladin - Retribution", "Paladin - Protection", "Paladin - Holy" }) do
  for _, level in ipairs({ 17, 60 }) do
    for _, every in ipairs({ 0.2, 0.31, 0.6 }) do
      for _, upFor in ipairs({ 28, 14 }) do
        for _, switchAt in ipairs({ 999, 10, 40 }) do
          local early, gap = 0, 0
          for i = 1, 10 do
            local list, comp, start = fight(name, level, every, 120, nil, upFor, switchAt)
            local seal
            for _, st in ipairs(comp.steps) do seal = seal or st.bareText and st.upkeep.spell end
            if seal then
              local till, first = start + upFor, true
              for _, c in ipairs(list) do
                if c.spell == seal then
                  if first then early = math.max(early, till - c.t); first = false end
                  gap = gap + math.max(0, c.t - till); till = c.t + 30
                end
              end
              gap = gap + math.max(0, start + 120 - till)
            end
          end
          gap = gap / 10
          local tag = ("%s %d at %.2f, %d sec left%s"):format(name, level, every, upFor, switchAt < 999 and ", AoE key after " .. switchAt or "")
          if verbose then print(("%s: first recast %.1f sec before it runs out, without it for %.1f of 120 sec"):format(tag, early, gap)) end
          check(early <= 14, tag .. ": cast again " .. early .. " sec too early")
          check(gap <= 14, tag .. ": without it for " .. gap .. " of 120 sec")
        end
      end
    end
  end
end

-- a Druid with a form never gets a caster spell, which could end the form
for _, name in ipairs({ "Druid - Feral (Bear)", "Druid - Feral (Cat)" }) do
  for _, level in ipairs({ 9, 10, 20, 40, 60 }) do
    local _, comp = fight(name, level, 0.31, 5)
    local caster = false
    for _, c in ipairs({ comp, ns.compiled.aoe }) do
      for _, st in ipairs(c.steps) do if (st.text .. (st.altText or "")):find("Wrath", 1, true) or st.text:find("Moonfire", 1, true) then caster = true end end
      for _, e in ipairs(c.priority) do if e.spell == "Wrath" or e.spell == "Moonfire" then caster = true end end
      check(#c.steps > 0 or level < 10, name .. " " .. level .. ": the key has something to cast")
    end
    check(caster == (level < 10), ("%s %d: caster spells: %s"):format(name, level, tostring(caster)))
  end
end

-- the opener: a second Pyroblast isn't started before the first has landed
do
  local comp = ns.Compile(ns.Parse(ns.byName["Mage - Fire"]), "main", { isKnown = function() return true end, hasBuff = function() return true end, level = 60 })
  ns.compiled = { main = comp, aoe = comp }; inCombat = false
  ns.LoadButton(ns.mainButton, comp); ns.LoadButton(ns.aoeButton, comp)
  local b = ns.mainButton
  local function key() wrapped[b](b, "LeftButton", true); return comp.steps[b:GetAttribute("lastIdx")].spells[1] end
  check(key() == "Pyroblast" and key() == "Pyroblast", "until it starts casting: Pyroblast")
  ns.OpenerCast("Pyroblast", "started")
  local after = key()
  check(after ~= "Pyroblast" and key() == after, "while it's casting: the next step, and it waits there: " .. tostring(after))
  ns.OpenerCast("Pyroblast", "stopped"); check(key() == "Pyroblast", "you moved: Pyroblast again")
  ns.OpenerCast("Pyroblast", "started"); ns.OpenerCast("Pyroblast", "done"); check(key() ~= "Pyroblast", "it's on its way: not again")
  ns.AimKey(true); check(key() == "Pyroblast", "another target: from the start")
  ns.OpenerCast("Fireball", "started"); check(key() == "Pyroblast", "some other cast changes nothing")
end

print(failed == 0 and ("KEY FIGHT TEST PASSED (" .. checked .. " checks)") or ("KEY FIGHT TEST FAILED (" .. failed .. " of " .. checked .. ")"))
os.exit(failed == 0 and 0 or 1)
