-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: buff/debuff timers from your own casts.
--
-- WoW Forever often won't tell addons which buffs and debuffs are up
-- (the lookup just comes back empty, in combat or even out of it). So when
-- you cast a spell the rotation checks with @missing / @nodebuff / @ifmissing
-- (Battle Shout, Rend, Thunder Clap, ...), Tactara starts its own countdown.
-- If the game does answer, its answer wins and teaches Tactara the real
-- duration for next time.

local ADDON, ns = ...

-- Durations by level, from the Classic ranks. Learned from the game when it shows them.
local function ByLevel(steps)
  return function(level)
    local d = steps[1][2]
    for _, s in ipairs(steps) do
      if level >= s[1] then d = s[2] end
    end
    return d
  end
end

local DEFAULT_DURATIONS = {
  ["Battle Shout"] = 120,
  ["Commanding Shout"] = 120,
  ["Demoralizing Shout"] = 30,
  ["Sunder Armor"] = 30,
  ["Rend"] = ByLevel({ { 1, 9 }, { 10, 12 }, { 20, 15 }, { 30, 18 }, { 40, 21 } }),
  ["Thunder Clap"] = ByLevel({ { 1, 10 }, { 18, 14 }, { 28, 18 }, { 38, 22 }, { 48, 26 }, { 58, 30 } }),
  ["Hamstring"] = 15,
  -- Paladin (Seals last 30 sec; Judgement no longer ends them in Forever)
  ["Seal of Righteousness"] = 30, ["Seal of Command"] = 30, ["Seal of Fury"] = 30,
  ["Seal of the Crusader"] = 30, ["Seal of Light"] = 30, ["Seal of Wisdom"] = 30, ["Seal of Justice"] = 30,
  ["Blessing of Kings"] = 3600, ["Blessing of Might"] = 3600, ["Blessing of Wisdom"] = 3600,
  ["Blessing of Light"] = 3600, ["Blessing of Sanctuary"] = 3600,
  ["Righteous Fury"] = 1800,
  ["Devotion Aura"] = 7200, ["Retribution Aura"] = 7200, ["Concentration Aura"] = 7200,
  -- Hunter (aspects and Trueshot Aura stay until you change them)
  ["Aspect of the Hawk"] = 7200, ["Aspect of the Monkey"] = 7200, ["Aspect of the Beast"] = 7200,
  ["Aspect of the Wild"] = 7200, ["Trueshot Aura"] = 7200,
  ["Hunter's Mark"] = 120, ["Serpent Sting"] = 15, ["Scorpid Sting"] = 20, ["Viper Sting"] = 8,
  -- Rogue (finishers: average length, since combo points are hidden)
  ["Slice and Dice"] = 15, ["Rupture"] = 12, ["Expose Armor"] = 30,
  -- Priest
  ["Power Word: Fortitude"] = 1800, ["Inner Fire"] = 600, ["Divine Spirit"] = 1800, ["Shadowform"] = 7200,
  ["Shadow Word: Pain"] = 18, ["Devouring Plague"] = 24, ["Holy Fire"] = 10, ["Vampiric Embrace"] = 30,
  -- Shaman (shields lose charges as you're hit, so these are rough; totems
  -- are timed from when you drop them)
  ["Lightning Shield"] = 90, ["Water Shield"] = 90, ["Flame Shock"] = 12, ["Lightning Mastery"] = 15,
  ["Searing Totem"] = 30, ["Magma Totem"] = 20, ["Strength of Earth Totem"] = 300, ["Stoneskin Totem"] = 300,
  ["Windfury Totem"] = 300, ["Grace of Air Totem"] = 300, ["Mana Spring Totem"] = 300, ["Healing Stream Totem"] = 300,
  -- Mage
  ["Arcane Intellect"] = 1800, ["Frost Armor"] = 1800, ["Ice Armor"] = 1800, ["Mage Armor"] = 1800,
  ["Ice Barrier"] = 60, ["Mana Shield"] = 60,
  -- Warlock
  ["Demon Armor"] = 1800, ["Demon Skin"] = 1800, ["Corruption"] = 18, ["Bane of Agony"] = 24,
  ["Immolate"] = 15, ["Siphon Life"] = 30, ["Searing Pain"] = 8,
  -- Druid
  ["Mark of the Wild"] = 1800, ["Thorns"] = 600, ["Omen of Clarity"] = 600, ["Moonkin Form"] = 7200,
  ["Moonfire"] = 12, ["Insect Swarm"] = 12, ["Faerie Fire"] = 40,
  ["Rake"] = 9, ["Rip"] = 12, ["Demoralizing Roar"] = 30,
}
-- Retail Death Knight, from the game (/tac probe auras, 12.1.7). Blood
-- Plague showed 31.2 seconds after a refresh, which carries up to 30% of
-- the old one over; it's 24 when first put on.
DEFAULT_DURATIONS["Bone Shield"] = 30
DEFAULT_DURATIONS["Blood Plague"] = 24
DEFAULT_DURATIONS["Coagulopathy"] = 15

-- Buffs and debuffs put up by a spell with another name (Marrowrend gives
-- Bone Shield): casting the spell starts the timer for each of them.
local APPLIED_BY = {
  ["Marrowrend"] = { "Bone Shield" },
  ["Death's Caress"] = { "Bone Shield", "Blood Plague" },
  ["Blood Boil"] = { "Blood Plague" },
  ["Death Strike"] = { "Coagulopathy" },
}
ns.APPLIED_BY = APPLIED_BY

local FALLBACK = { player = 60, target = 15 }

local tracked = { player = {}, target = {} }   -- [key][spell] = expires (GetTime)
local learned = {}                              -- [spell] = seconds
local watch = {}                                -- [spell] = "player" / "target"

-- Which spells to time: anything the rotation checks as a buff or debuff.
function ns.SetTrackedSpells(rot)
  for k in pairs(watch) do watch[k] = nil end
  if not rot then return end
  for _, list in pairs(rot.sections) do
    for _, item in ipairs(list) do
      local lines = item.lines or { item }
      for _, line in ipairs(lines) do
        for _, c in ipairs(line.conds or {}) do
          if c.kind == "missing" or c.kind == "ifmissing" then watch[c.arg] = "player" end
          if c.kind == "nodebuff" then watch[c.arg] = "target" end
        end
      end
    end
  end
end

local function TargetKey()
  local ok, key = pcall(function()
    local guid = UnitGUID("target")
    if ns.IsSecret(guid) or guid == nil then return nil end   -- hidden in some fights
    local key = tostring(guid)
    if ns.IsSecret(key) then return nil end
    return key
  end)
  if ok and key then return key end
  return "current target"
end

local function Duration(spell, unitKind)
  if learned[spell] then return learned[spell] end
  local d = DEFAULT_DURATIONS[spell] or DEFAULT_DURATIONS[ns.Locale.English(spell)]
  if type(d) == "function" then
    local okL, level = pcall(UnitLevel, "player")
    d = d(okL and tonumber(level) or 60)
  end
  return d or FALLBACK[unitKind] or 15
end

-- A buff's full length in seconds (math.huge for auras, aspects and forms,
-- which stay until you change them).
function ns.BuffDuration(spell)
  local d = Duration(spell, "player")
  if d >= 7200 then return math.huge end
  return d
end

function ns.LearnDuration(spell, seconds)
  if ns.IsSecret(seconds) then return end
  local ok, valid = pcall(function() return type(seconds) == "number" and seconds > 1 and seconds < 3600 end)
  if ok and valid then learned[spell] = seconds end
end

---------------------------------------------------------------------------
-- Combo points (Rogue, Druid in Cat Form). If the game shows them, that
-- number is used; otherwise Tactara counts your builders since the last
-- finisher (an estimate: extra points from crits and procs aren't seen).
---------------------------------------------------------------------------

local BUILDERS = {
  ["Sinister Strike"] = 1, ["Backstab"] = 1, ["Hemorrhage"] = 1, ["Ghostly Strike"] = 1, ["Gouge"] = 1,
  ["Garrote"] = 1, ["Ambush"] = 1, ["Shank"] = 1, ["Mutilate"] = 2, ["Cheap Shot"] = 2,
  ["Claw"] = 1, ["Shred"] = 1, ["Rake"] = 1, ["Pounce"] = 1, ["Ravage"] = 1, ["Mangle"] = 1,
}
local FINISHERS = {
  ["Eviscerate"] = true, ["Slice and Dice"] = true, ["Rupture"] = true, ["Kidney Shot"] = true,
  ["Expose Armor"] = true, ["Death Mark"] = true, ["Ferocious Bite"] = true, ["Rip"] = true,
}
local counted = 0

-- Your combo points on your target, and true as a second value when that's
-- Tactara's own count because the game hides the number.
function ns.ComboPoints()
  local ok, n = pcall(function()
    local v
    if GetComboPoints then v = GetComboPoints("player", "target") end
    if not ns.IsSecret(v) and v == nil and UnitPower then v = UnitPower("player", 4) end   -- Enum.PowerType.ComboPoints
    if ns.IsSecret(v) or v == nil then return nil end   -- hidden: count from your casts
    return tonumber(v)
  end)
  if ok and n then return n, false end
  return counted, true
end

-- The most combo points you can have (5 unless the game says otherwise).
function ns.ComboMax()
  local ok, m = pcall(function()
    local v = UnitPowerMax and UnitPowerMax("player", 4)
    if ns.IsSecret(v) or type(v) ~= "number" or v <= 0 then return nil end
    return v
  end)
  return (ok and m) or 5
end

-- Does this spell spend your combo points?
function ns.IsFinisher(spellName)
  if not spellName then return false end
  if FINISHERS[spellName] then return true end
  local english = ns.Locale and ns.Locale.English(spellName)
  return english ~= nil and FINISHERS[english] == true
end

local function CountCombo(spellName)
  if not (BUILDERS[spellName] or FINISHERS[spellName]) then spellName = ns.Locale.English(spellName) end
  if BUILDERS[spellName] then
    counted = math.min(5, counted + BUILDERS[spellName])
  elseif FINISHERS[spellName] then
    counted = 0
  end
end

-- Buffs that replace each other: casting one ends the others, so their
-- timers go too (otherwise Tactara would think your old aspect is still up).
local EXCLUSIVE = {
  { "Devotion Aura", "Retribution Aura", "Concentration Aura", "Sanctity Aura", "Crusader Aura",
    "Shadow Resistance Aura", "Frost Resistance Aura", "Fire Resistance Aura" },
  { "Seal of Righteousness", "Seal of Command", "Seal of Fury", "Seal of the Crusader", "Seal of Light",
    "Seal of Wisdom", "Seal of Justice" },
  { "Blessing of Kings", "Blessing of Might", "Blessing of Wisdom", "Blessing of Light", "Blessing of Sanctuary",
    "Blessing of Salvation" },
  { "Aspect of the Hawk", "Aspect of the Monkey", "Aspect of the Cheetah", "Aspect of the Pack",
    "Aspect of the Beast", "Aspect of the Wild" },
  { "Frost Armor", "Ice Armor", "Mage Armor" },
  { "Demon Skin", "Demon Armor" },
  { "Lightning Shield", "Water Shield" },
}
local groupOf = {}
for _, g in ipairs(EXCLUSIVE) do
  for _, name in ipairs(g) do groupOf[name] = g end
end
ns.EXCLUSIVE_BUFFS = EXCLUSIVE

local function EndOthers(spellName)
  local english = ns.Locale and ns.Locale.English(spellName) or spellName
  local g = groupOf[english]
  local bucket = tracked.player.me
  if not (g and bucket) then return end
  for _, name in ipairs(g) do
    if name ~= english then
      bucket[name] = nil
      if ns.Locale then bucket[ns.Locale.Spell(name)] = nil end
    end
  end
end

local function StartTimer(timers, aura, kind)
  local bucket
  if kind == "player" then
    timers.player.me = timers.player.me or {}
    bucket = timers.player.me
  else
    local key = TargetKey()
    if ns.IsSecret(key) then key = "current target" end
    timers.target[key] = timers.target[key] or {}
    bucket = timers.target[key]
  end
  local d = Duration(aura, kind)
  bucket[aura] = GetTime() + d
  ns.Debug(("tracking %s for %ds"):format(aura, d))
end

-- Called for every successful cast of yours.
function ns.TrackCast(spellName)
  if not spellName then return end
  CountCombo(spellName)
  pcall(EndOthers, spellName)
  local ok, kind = pcall(function() return watch[spellName] end)
  if ok and kind then StartTimer(tracked, spellName, kind) end
  local english = ns.Locale and ns.Locale.English(spellName) or spellName
  for _, aura in ipairs(APPLIED_BY[english] or {}) do
    local local_ = ns.Locale and ns.Locale.Spell(aura) or aura
    local w = watch[local_] or watch[aura]
    if w then StartTimer(tracked, watch[local_] and local_ or aura, w) end
  end
end

-- Seconds left on our own timer, or nil if we haven't seen it cast.
function ns.TrackedRemaining(unit, spell)
  local bucket
  if unit == "player" then
    bucket = tracked.player.me
  else
    bucket = tracked.target[TargetKey()]
  end
  local exp = bucket and bucket[spell]
  if not exp then return nil end
  local left = exp - GetTime()
  if left <= 0 then
    bucket[spell] = nil
    return nil
  end
  return left
end

-- The game says it's gone (you clicked it off, it was dispelled): drop our timer.
function ns.ForgetTracked(unit, spell)
  local bucket
  if unit == "player" then bucket = tracked.player.me else bucket = tracked.target[TargetKey()] end
  if bucket then bucket[spell] = nil end
end

-- If we can't tell targets apart, a new target means unknown debuffs.
local f = CreateFrame("Frame")
ns.trackerFrame = f
pcall(f.RegisterEvent, f, "PLAYER_TARGET_CHANGED")
pcall(f.RegisterEvent, f, "PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_ENABLED" then counted = 0 return end   -- points fade after the fight
  tracked.target["current target"] = nil
end)

function ns.TrackerSummary()
  local parts = {}
  for spell, exp in pairs(tracked.player.me or {}) do
    local left = exp - GetTime()
    if left > 0 then parts[#parts + 1] = ("%s %ds"):format(spell, math.floor(left)) end
  end
  for spell in pairs(watch) do
    local left = ns.TrackedRemaining("target", spell)
    if left and watch[spell] == "target" then parts[#parts + 1] = ("%s on target %ds"):format(spell, math.floor(left)) end
  end
  table.sort(parts)
  return #parts > 0 and table.concat(parts, ", ") or "none"
end
