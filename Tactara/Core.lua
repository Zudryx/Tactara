-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: core (namespace, saved variables, rotation storage, spell checks, events, slash commands)

local ADDON, ns = ...

ns.VERSION = "0.22.0"
ns.TEST_BUILD = nil   -- the release workflow puts the number here in test builds
-- "0.20.0", or "0.20.0 (test 85)" so you can tell test builds apart
function ns.VersionText()
  return ns.TEST_BUILD and ("%s (test %d)"):format(ns.VERSION, ns.TEST_BUILD) or ns.VERSION
end
-- Which game Tactara is running in. One download works in both: WoW Forever
-- (Interface 1.60.x, 16001) and retail (12.x and later, 120107). Built-in
-- rotations and talent builds say which game they're for ("game:" line,
-- WoW Forever when there's none) and only that game's are used.
do
  local ok, _, _, _, interface = pcall(GetBuildInfo)
  ns.INTERFACE = (ok and tonumber(interface)) or 0
  ns.IS_RETAIL = ns.INTERFACE >= 100000
  ns.GAME = ns.IS_RETAIL and "retail" or "forever"
end

ns.builtin = {}        -- [name] = rotation text shipped with the addon
ns.builtinOrder = {}   -- names in load order
ns.compiled = {}       -- .main / .aoe compiled sequences

local PREFIX = "|cff4fc3f7Tactara|r: "

-- Is this something the game hides from addons (a "secret" value)? Ask the
-- game: using a hidden value doesn't always fail (joining it into text just
-- gives more hidden text), but using that as a table key or in a comparison
-- is a Lua error.
function ns.IsSecret(v)
  if not issecretvalue then return false end
  local ok, secret = pcall(issecretvalue, v)
  return not ok or secret == true
end

-- Text for chat. Something the game hides from addons (in dungeon fights, for
-- example your target's name) can't be joined into a message, so it shows as
-- "(hidden)" instead of causing a Lua error.
local function Printable(v)
  if ns.IsSecret(v) then return "(hidden)" end
  local ok, text = pcall(tostring, v)
  if not ok or ns.IsSecret(text) then return "(hidden)" end
  if not pcall(table.concat, { text }) then return "(hidden)" end
  return text
end

function ns.Print(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = Printable((select(i, ...))) end
  DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. table.concat(parts, " "))
end

function ns.Debug(...)
  if TactaraDB and TactaraDB.debug then ns.Print("|cff888888[debug]|r", ...) end
end

-- Key binding labels (Esc > Options > Keybindings > AddOns > Tactara)
BINDING_HEADER_TACTARA = "Tactara"
_G["BINDING_NAME_CLICK TactaraMainButton:LeftButton"] = "Main rotation button"
_G["BINDING_NAME_CLICK TactaraAoEButton:LeftButton"] = "AoE rotation button"
_G["BINDING_NAME_CLICK TactaraInterruptButton:LeftButton"] = "Interrupt (best for your stance/gear)"

---------------------------------------------------------------------------
-- Rotation storage
---------------------------------------------------------------------------

function ns.RegisterBuiltin(text)
  local rot = ns.Parse(text)
  if not rot or not rot.name then error("Tactara: built-in rotation is missing a name: line") end
  if not ns.ForThisGame(rot.meta.game) then return end
  if not ns.builtin[rot.name] then table.insert(ns.builtinOrder, rot.name) end
  ns.builtin[rot.name] = text
end

-- Is a built-in rotation or talent build for the game you're playing?
-- (its "game:" value: forever, retail or any; no value means WoW Forever)
function ns.ForThisGame(game)
  game = game and tostring(game):lower():match("^%s*(.-)%s*$") or ""
  if game == "" then game = "forever" end
  return game == "any" or game == ns.GAME
end

local function Saved()
  return (TactaraDB and TactaraDB.rotations) or {}
end

function ns.GetRotationText(name)
  if not name then return nil end
  return Saved()[name] or ns.builtin[name]
end

function ns.IsBuiltin(name) return name ~= nil and ns.builtin[name] ~= nil end
function ns.IsEdited(name) return ns.IsBuiltin(name) and Saved()[name] ~= nil end

-- Save rotation text under its "name:" line. Returns ok, nameOrError.
function ns.SaveRotation(text)
  local rot, err = ns.Parse(text)
  if not rot then return false, err end
  if not rot.name then return false, "Add a 'name:' line so the rotation can be saved." end
  if ns.builtin[rot.name] == text then
    TactaraDB.rotations[rot.name] = nil        -- identical to built-in: nothing to store
  else
    TactaraDB.rotations[rot.name] = text
  end
  return true, rot.name
end

-- Deletes a custom rotation, or reverts an edited built-in to the shipped version.
function ns.DeleteRotation(name)
  if not name or not TactaraDB then return end
  TactaraDB.rotations[name] = nil
  if TactaraCharDB and TactaraCharDB.active == name and not ns.IsBuiltin(name) then
    TactaraCharDB.active = "auto"
  end
end

-- Rotations usable by a class, built-ins first, then your own (alphabetical).
function ns.ListRotations(classToken)
  local seen, out = {}, {}
  local function add(name)
    if seen[name] then return end
    seen[name] = true
    local rot = ns.Parse(ns.GetRotationText(name))
    if not rot then return end
    local cls = rot.meta.class
    if classToken and cls and cls ~= "" and cls ~= "ANY" and cls ~= classToken then return end
    out[#out + 1] = {
      name = name, class = cls, detect = rot.meta.detect, default = rot.isDefault,
      tree = rot.meta.tree, weapon = rot.meta.weapon, prefer = rot.meta.prefer, spec = rot.spec,
      builtin = ns.IsBuiltin(name), edited = ns.IsEdited(name),
    }
  end
  for _, n in ipairs(ns.builtinOrder) do add(n) end
  local custom = {}
  for n in pairs(Saved()) do
    if not ns.builtin[n] then custom[#custom + 1] = n end
  end
  table.sort(custom)
  for _, n in ipairs(custom) do add(n) end
  return out
end

-- Case-insensitive lookup: exact name first, then partial match.
function ns.FindRotation(query, classToken)
  if not query or query == "" then return nil end
  local q = query:lower()
  local list = ns.ListRotations(classToken)
  for _, r in ipairs(list) do if r.name:lower() == q then return r.name end end
  for _, r in ipairs(list) do if r.name:lower():find(q, 1, true) then return r.name end end
  return nil
end

function ns.GetClassToken()
  local _, token = UnitClass("player")
  return token
end

---------------------------------------------------------------------------
-- Spell / buff checks (only used out of combat, when building sequences)
---------------------------------------------------------------------------

local knownCache = {}
local bookCache                  -- the spells in your spellbook you can press, by name and ID

function ns.ClearKnownCache()
  for k in pairs(knownCache) do knownCache[k] = nil end
  bookCache = nil
end

local function CleanName(name)
  name = name:gsub("^!", "")
  name = name:gsub("%s*%(.-%)%s*$", "")
  return name
end

local function SpellIDFromName(name)
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, name)
    if ok and type(info) == "table" then return info.spellID end
  end
  if GetSpellInfo then
    local ok, _, _, _, _, _, _, id = pcall(GetSpellInfo, name)
    if ok then return id end
  end
  return nil
end

-- Retail: the game can say you know a spell you can't press. The Radiant
-- Glory talent makes Avenging Wrath part of Wake of Ashes: it still counts as
-- a talent you took, but its place in the spellbook holds a passive now. The
-- first talent of a hero tree you didn't choose shows as taken, too. A spell
-- you can press is in your spellbook, under its own name or the one it turned
-- into. slot, bank: where the game found it, if it did.
local function CantPress(clean, slot, bank)
  if not (C_SpellBook and C_SpellBook.GetSpellBookItemInfo) then return false end
  if slot then
    local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, slot, bank)
    return ok and type(info) == "table" and info.isPassive == true and info.name ~= clean
  end
  if not (C_Spell and C_Spell.IsSpellPassive and ns.EachBookSpell and ns.Locale) then return false end
  if not bookCache then
    bookCache = { count = 0 }
    ns.EachBookSpell(function(info)
      bookCache.count = bookCache.count + 1
      if not info.isPassive then
        for _, key in ipairs({ info.name, info.spellID, info.actionID }) do bookCache[key] = true end
      end
    end)
  end
  if bookCache.count == 0 then return false end            -- the spellbook isn't loaded yet
  if bookCache[clean] then return false end
  local function Ask(fn, ...)
    local ok, r = pcall(fn, ...)
    return ok and r or nil
  end
  local english = ns.Locale.English(clean)
  local ids, more = { ns.Locale.IdFor(english) }, (ns.SPELL_IDS_MORE or {})[ns.GetClassToken() or ""]
  for _, id in ipairs(more and more[english] or {}) do ids[#ids + 1] = id end
  if #ids == 0 then return false end
  for _, id in ipairs(ids) do
    if bookCache[id] then return false end
    if Ask(C_Spell.IsSpellPassive, id) then return false end   -- a passive talent, asked for by name (@if, prefer:)
    local now = C_Spell.GetOverrideSpell and Ask(C_Spell.GetOverrideSpell, id)
    if now and now ~= id and not Ask(C_Spell.IsSpellPassive, now) then return false end
    if IsSpellKnown and Ask(IsSpellKnown, id, true) then return false end      -- your pet's
  end
  return true
end

function ns.IsKnown(name)
  if type(name) ~= "string" or name == "" then return false end
  local cached = knownCache[name]
  if cached ~= nil then return cached end

  local clean = CleanName(name)
  local known = false
  local foundAt, foundBank

  -- Modern spellbook API
  if C_SpellBook and C_SpellBook.FindSpellBookSlotForSpell then
    local ok, slot, bank = pcall(C_SpellBook.FindSpellBookSlotForSpell, clean, false, true, false, false)
    if ok and slot then
      known = true
      foundAt, foundBank = slot, bank
      if C_SpellBook.GetSpellBookItemInfo and Enum and Enum.SpellBookItemType then
        local ok2, info = pcall(C_SpellBook.GetSpellBookItemInfo, slot, bank)
        if ok2 and type(info) == "table" and info.itemType == Enum.SpellBookItemType.FutureSpell then
          known = false
        end
      end
    end
  end

  -- Fallbacks by spell ID
  if not known then
    local id = SpellIDFromName(clean)
    if id then
      if IsPlayerSpell then
        local ok, r = pcall(IsPlayerSpell, id)
        if ok and r then known = true end
      end
      if not known and C_SpellBook and C_SpellBook.IsSpellKnown then
        local ok, r = pcall(C_SpellBook.IsSpellKnown, id)
        if ok and r then known = true end
      end
      if not known and IsSpellKnown then
        local ok, r = pcall(IsSpellKnown, id)
        if ok and r then known = true end
      end
      if not known and IsSpellKnown then   -- pet abilities (Spell Lock, Growl, ...)
        local ok, r = pcall(IsSpellKnown, id, true)
        if ok and r then known = true end
      end
    end
  end

  -- Retail: talents you've taken that aren't in the spellbook (most passive
  -- ones), by the IDs the game listed for /tac probe spells (Retail/SpellIDs.lua)
  if not known and ns.IS_RETAIL and IsPlayerSpell and ns.Locale and ns.Locale.IdFor then
    local english = ns.Locale.English and ns.Locale.English(clean) or clean
    local ids = { ns.Locale.IdFor(english) }
    local class = ns.GetClassToken and ns.GetClassToken()
    local more = class and ns.SPELL_IDS_MORE and ns.SPELL_IDS_MORE[class]
    for _, id in ipairs(more and more[english] or {}) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do
      local ok, r = pcall(IsPlayerSpell, id)
      if ok and r then known = true break end
    end
  end
  if known and ns.IS_RETAIL and CantPress(clean, foundAt, foundBank) then known = false end

  knownCache[name] = known
  return known
end

ns.BUFF_REFRESH_SECONDS = 30

-- Spells on your stance bar: Paladin auras (Forever's "Aura" bar), Warrior
-- stances, Druid forms, Shadowform... The game tells addons which one is on
-- even when it hides your buffs, and it's right after a reload too.
-- true = this one is on, false = it's on the bar but not on, nil = not a
-- stance bar spell (or the game won't say).
function ns.FormActive(name)
  if not (name and GetNumShapeshiftForms and GetShapeshiftFormInfo) then return nil end
  local okN, n = pcall(function() return tonumber(GetNumShapeshiftForms()) end)
  if not (okN and n) then return nil end
  local english = ns.Locale and ns.Locale.English(name) or name
  local wantId = ns.Locale and ns.Locale.IdFor and ns.Locale.IdFor(english)
  for i = 1, n do
    local ok, _, active, _, spellID = pcall(GetShapeshiftFormInfo, i)
    if ok and spellID then
      local okId, id = pcall(function() return tonumber(spellID) end)
      local fname = okId and id and ns.Locale and ns.Locale.NameOf(id)
      local match = (fname and (fname == name or ns.Locale.English(fname) == english)) or (okId and id and id == wantId)
      if match then
        local okA, on = pcall(function() return active and true or false end)
        if okA then return on end
        return nil
      end
    end
  end
  return nil
end

-- Does "not there" from the game really mean the buff is gone (you clicked it
-- off, it was dispelled, you died)? Forever hides buffs in combat, and at
-- times even out of it, so Tactara keeps its own timer from your cast. That
-- timer can't see a buff you took off, so the game's answer wins when:
-- you're out of combat, the game doesn't say it hides this buff, and it has
-- shown Tactara one of your buffs this session (lookups work right now).
-- true = trust "not there", false = the game hides it, nil = can't tell.
function ns.NoteAuraSeen(aura)
  if ns.auraLookupsWork or InCombatLockdown() or aura == nil then return end
  local ok, name = pcall(function() return aura.name end)
  if ok and not ns.IsSecret(name) and type(name) == "string" then ns.auraLookupsWork = true end
end

local function SeesAnyBuff()
  if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return false end
  local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", 1, "HELPFUL")
  if not ok or a == nil then return false end
  local okN, name = pcall(function() return a.name end)
  return okN and not ns.IsSecret(name) and type(name) == "string"
end

function ns.AuraReadable(name)
  if InCombatLockdown() then return false end
  if C_Secrets and C_Secrets.ShouldSpellAuraBeSecret then
    local english = ns.Locale and ns.Locale.English(name) or name
    local id = ns.Locale and ns.Locale.IdFor(english)
    local ok, secret = pcall(C_Secrets.ShouldSpellAuraBeSecret, id or name)
    if ok and secret == true then return false end
  end
  if ns.auraLookupsWork then return true end
  if SeesAnyBuff() then
    ns.auraLookupsWork = true
    return true
  end
  return nil
end

-- true = buff is up with plenty of time left, false = missing/expiring, nil = can't tell.
-- Only called out of combat; if the game hides the value, we treat it as "can't tell".
function ns.HasBuff(name)
  if InCombatLockdown() then return nil end
  local form = ns.FormActive(name)
  if form ~= nil then return form end
  local mine = ns.TrackedRemaining and ns.TrackedRemaining("player", name)
  local ok, aura = false, nil
  if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
  end
  if ok and aura ~= nil then
    ns.NoteAuraSeen(aura)
    local ok2, longEnough = pcall(function()
      local exp = aura.expirationTime
      if not exp or exp == 0 then return true end
      return (exp - GetTime()) >= ns.BUFF_REFRESH_SECONDS
    end)
    if ok2 then return longEnough and true or false end
  end
  if ok and ns.AuraReadable(name) then     -- the game shows buffs right now: it's gone
    if ns.ForgetTracked then ns.ForgetTracked("player", name) end
    return false
  end
  if mine then return mine >= ns.BUFF_REFRESH_SECONDS end   -- our own timer from your cast
  if ok then return false end
  return nil
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------

local function InitDB()
  ns.freshInstall = TactaraDB == nil
  TactaraDB = TactaraDB or {}
  ns.previousVersion = TactaraDB.version   -- the version you last played with
  TactaraDB.rotations = TactaraDB.rotations or {}
  TactaraDB.version = ns.VERSION
  if TactaraDB.hideErrors == nil then TactaraDB.hideErrors = true end
  TactaraDB.glowStyle = TactaraDB.glowStyle or "strong"
  local fresh = TactaraCharDB == nil
  TactaraCharDB = TactaraCharDB or {}
  -- a character Tactara hasn't seen starts from your saved default settings
  ns.startedFromDefault = fresh and ns.Profiles and ns.Profiles.StartFromDefault() or false
  TactaraCharDB.active = TactaraCharDB.active or "auto"
  if TactaraCharDB.showDisplay == nil then TactaraCharDB.showDisplay = true end
  if TactaraCharDB.locked == nil then TactaraCharDB.locked = false end
  if TactaraCharDB.highlight == nil then TactaraCharDB.highlight = true end
  TactaraCharDB.helperMode = TactaraCharDB.helperMode or "auto"
  if TactaraCharDB.showHelper == nil then TactaraCharDB.showHelper = true end
  if TactaraCharDB.interrupts == nil then TactaraCharDB.interrupts = true end
  if TactaraCharDB.defensives == nil then TactaraCharDB.defensives = true end
  if TactaraCharDB.helperReasons == nil then TactaraCharDB.helperReasons = true end
  TactaraCharDB.display = TactaraCharDB.display or {}
  TactaraCharDB.displayScale = tonumber(TactaraCharDB.displayScale) or 1
  TactaraCharDB.helperScale = tonumber(TactaraCharDB.helperScale) or 1
  if TactaraCharDB.helperCooldowns == nil then TactaraCharDB.helperCooldowns = true end
  if TactaraCharDB.helperTint == nil then TactaraCharDB.helperTint = true end
  local IDLE = { show = true, fade = true, hide = true }
  if not IDLE[TactaraCharDB.helperIdle] then TactaraCharDB.helperIdle = "fade" end
  if not IDLE[TactaraCharDB.keyIdle] then TactaraCharDB.keyIdle = "show" end
  if TactaraCharDB.minimapButton == nil then TactaraCharDB.minimapButton = true end
  if TactaraCharDB.trainerReminder == nil then TactaraCharDB.trainerReminder = true end
  local PREPULL = { both = true, helper = true, off = true }
  if not PREPULL[TactaraCharDB.prePull] then TactaraCharDB.prePull = "both" end
  if not PREPULL[TactaraCharDB.supplies] then TactaraCharDB.supplies = "both" end
  local function InRange(k, lo, hi, default)
    local v = tonumber(TactaraCharDB[k])
    TactaraCharDB[k] = (v and v >= lo and v <= hi) and math.floor(v) or default
  end
  InRange("ammoLow", 0, 2000, 200)
  InRange("shardLow", 0, 20, 2)
  local BUFF_LOW = { early = true, normal = true, late = true, off = true }
  if not BUFF_LOW[TactaraCharDB.buffLow] then TactaraCharDB.buffLow = "normal" end
  if TactaraCharDB.hideMounted == nil then TactaraCharDB.hideMounted = false end
  if not ns.Style.LOOKS[TactaraCharDB.displayStyle] then TactaraCharDB.displayStyle = "standard" end
  for _, k in ipairs({ "interruptSound", "defensiveSound", "buffSound" }) do
    local v = TactaraCharDB[k]
    if not (v == "off" or (ns.SoundFor and ns.SoundFor(v))) then TactaraCharDB[k] = "off" end
  end
  local ang = tonumber(TactaraCharDB.minimapAngle)
  TactaraCharDB.minimapAngle = ang and (ang % 360) or 225
  for _, k in ipairs({ "keyIcons", "helperIcons" }) do
    local v = tonumber(TactaraCharDB[k])
    TactaraCharDB[k] = (v and v >= 0 and v <= 10) and math.floor(v) or 3
  end
  local fa = tonumber(TactaraCharDB.fadeAlpha)
  TactaraCharDB.fadeAlpha = (fa and fa >= 0.1 and fa <= 0.9) and fa or 0.45
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
ns.eventFrame = events

local function SafeRegister(event, unit)
  if unit and events.RegisterUnitEvent then
    pcall(events.RegisterUnitEvent, events, event, unit)
  else
    pcall(events.RegisterEvent, events, event)
  end
end

SafeRegister("ADDON_LOADED")
SafeRegister("PLAYER_LOGIN")
SafeRegister("PLAYER_REGEN_ENABLED")
SafeRegister("PLAYER_REGEN_DISABLED")
SafeRegister("CVAR_UPDATE")
SafeRegister("UNIT_AURA", "player")
-- only printed with /tac debug on: shows whether presses turn into casts
SafeRegister("UI_ERROR_MESSAGE")
SafeRegister("UNIT_SPELLCAST_SENT", "player")
SafeRegister("UNIT_SPELLCAST_SUCCEEDED", "player")
SafeRegister("UNIT_SPELLCAST_FAILED", "player")
-- anything that can change which spells you know
for _, e in ipairs({
  "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "LEARNED_SPELL_IN_TAB",
  "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED",
  "TRAIT_CONFIG_UPDATED", "UPDATE_SHAPESHIFT_FORMS", "PLAYER_SPECIALIZATION_CHANGED",
  "PLAYER_EQUIPMENT_CHANGED", "TRAIT_CONFIG_LIST_UPDATED",
}) do
  SafeRegister(e)
end
SafeRegister("UNIT_PET", "player")   -- pet abilities (Spell Lock, ...) come and go with the pet

local rebuildQueued = false

function ns.RequestRebuild(reason, delay)
  if not ns.loggedIn then return end
  if InCombatLockdown() then
    ns.rebuildAfterCombat = true
    return
  end
  if rebuildQueued then return end
  rebuildQueued = true
  C_Timer.After(delay or 0.25, function()
    rebuildQueued = false
    ns.Rebuild(reason)
  end)
end

local function SpellNameFromID(id)
  local ok, name = pcall(function()
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
  end)
  return (ok and name) and tostring(name) or tostring(id)
end

local function DebugCombatEvent(event, ...)
  if not (TactaraDB and TactaraDB.debug) then return end
  pcall(function(...)
    if event == "UI_ERROR_MESSAGE" then
      local _, message = ...
      ns.Debug("|cffff5555game error:|r " .. tostring(message))
    elseif event == "UNIT_SPELLCAST_SENT" then
      local _, _, _, spellID = ...
      ns.Debug("|cff00ff00cast sent:|r " .. SpellNameFromID(spellID))
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
      local _, _, spellID = ...
      ns.Debug("|cff00ff00cast succeeded:|r " .. SpellNameFromID(spellID))
    elseif event == "UNIT_SPELLCAST_FAILED" then
      local _, _, spellID = ...
      ns.Debug("|cffffaa00cast failed:|r " .. SpellNameFromID(spellID))
    end
  end, ...)
end

events:SetScript("OnEvent", function(self, event, arg1, ...)
  if event == "UI_ERROR_MESSAGE" or event:find("^UNIT_SPELLCAST") then
    DebugCombatEvent(event, arg1, ...)
    return
  end
  if event == "ADDON_LOADED" then
    if arg1 == ADDON then InitDB() end
    return
  elseif event == "PLAYER_LOGIN" then
    ns.loggedIn = true
    ns.SyncKeyDown()
    ns.ApplyBindings()
    C_Timer.After(2, ns.MigrateOldKeybinds)   -- bindings are fully loaded by then
    ns.CreateDisplay()
    ns.CreateHelperPopup()
    ns.ApplyDisplayScales()
    ns.Options.Register()
    ns.UpdateMinimapButton()
    ns.RequestRebuild("login", 1)
    ns.Print(("v%s loaded. Type |cffffd100/tac|r to open the editor, |cffffd100/tac help|r for commands."):format(ns.VersionText()))
    return
  elseif event == "PLAYER_REGEN_ENABLED" then
    ns.OnCombatEnd()
    return
  elseif event == "PLAYER_REGEN_DISABLED" then
    ns.UpdateDisplay()   -- swap the PULL icon for the fight's steps
    return
  elseif event == "CVAR_UPDATE" then
    ns.SyncKeyDown()
    return
  elseif event == "UNIT_AURA" then
    if ns.usesBuffChecks and not InCombatLockdown() then ns.RequestRebuild("aura", 0.5) end
    return
  elseif event == "PLAYER_LEVEL_UP" then
    ns.levelUpTo = tonumber(arg1)   -- @level lines: UnitLevel can lag behind
  end
  ns.RequestRebuild(event)
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local HELP = {
  "|cffffd100/tac|r  open the rotation editor   |cffffd100/tac options|r  settings page (also Esc > Options > AddOns)",
  "|cffffd100/tac use <name>|r  use a rotation (e.g. /tac use prot), or |cffffd100/tac use auto|r",
  "|cffffd100/tac list|r  list rotations for your class",
  "|cffffd100/tac bind|r  press a key for the rotation (any key, even one on your bar; your keybinds stay as they are)",
  "|cffffd100/tac bind aoe|r / |cffffd100bind interrupt|r  same for AoE / the interrupt key   |cffffd100/tac unbind|r [aoe / interrupt / all]",
  "|cffffd100/tac highlight|r  glow on the next spell on your action bars (on/off)",
  "|cffffd100/tac talents|r  talent planner (|cffffd100/tac talents learn|r, |cffffd100learn all|r, |cffffd100auto|r)",
  "|cffffd100/tac copy|r [name]  copy keys and display settings from another character",
  "|cffffd100/tac defaults|r  new characters start with this character's settings (|cffffd100/tac defaults clear|r)",
  "|cffffd100/tac minimap|r  show or hide the minimap button (|cffffd100/tac minimap reset|r puts it back)",
  "|cffffd100/tac new|r  what's new in this version of Tactara",
  "|cffffd100/tac export|r / |cffffd100import|r  your settings as text, to back up or share (keys only if you choose)",
  "|cffffd100/tac trainer|r  spells waiting at your class trainer (|cffffd100/tac trainer on|r / |cffffd100off|r: the level-up reminder)",
  "|cffffd100/tac prepull|r (or |cffffd100/tac buffs|r) on|helper|off  reminders before and after a fight: buffs missing or running low, pet, poison or weapon imbue",
  "|cffffd100/tac supplies|r  ammo, Soul Shards, reagents or totems running low (|cffffd100on|r / |cffffd100helper|r / |cffffd100off|r: the reminder; |cffffd100ammo 300|r / |cffffd100shards 3|r: your limits)",
  "|cffffd100/tac buffs low|r early|normal|late|off  when a buff counts as running low",
  "|cffffd100/tac mounted|r on|off  hide the helper and key bar while mounted or on a flight path",
  "|cffffd100/tac look|r standard|minimal  framed icons, or just the icons",
  "|cffffd100/tac icons|r helper|key 1-10|all  how many icons each display shows",
  "|cffffd100/tac fade|r helper|key show|fade|hide  how the displays look when you're not fighting (|cffffd100/tac fade 40|r = see-through amount)",
  "|cffffd100/tac glow strong / normal / subtle|r  how loud the glow is   |cffffd100/tac glow test|r  3-second preview",
  "|cffffd100/tac helper auto / priority / sequence|r  what the glow follows (auto: priority list, or the key's sequence while you press it)",
  "|cffffd100/tac build|r  your detected talents and weapons, and the rotation they pick",
  "|cffffd100/tac steps|r  print the current compiled sequence",
  "|cffffd100/tac spells|r  which rotation spells you've learned and which are still to come",
  "|cffffd100/tac show|r / |cffffd100hide|r [key / helper]  the key bar and/or the helper popup",
  "|cffffd100/tac lock|r / |cffffd100unlock|r  lock or move both",
  "|cffffd100/tac interrupts|r / |cffffd100defensives|r  red interrupt / orange defensive suggestions on or off",
  "|cffffd100/tac reasons|r  the line under the helper that says why it picked the spell, on or off",
  "|cffffd100/tac sound|r interrupt|defensive|buffs <sound>|on|off  a sound when the slot lights up or with a buff reminder (|cffffd100/tac sound|r lists the sounds, |cffffd100/tac sound test|r plays them)",
  "|cffffd100/tac reset|r  restart the sequence from the opener",
  "|cffffd100/tac reset keybinds|r (or |cffffd100/tac keys|r)  the key setup window: one-button, AoE and interrupt keys, and Remove",
  "|cffffd100/tac errors|r  show/hide the red 'not ready' error text while pressing (hidden by default)",
  "|cffffd100/tac test|r  print diagnostics (key binding, macros, settings)",
  "|cffffd100/tac probe|r  check what the game lets addons read (run out of combat and in combat)",
  "|cffffd100/tac probe talents|r  report how your talents look to Tactara, in a window you can copy from (changes nothing)",
  "|cffffd100/tac probe locale|r  check Tactara's spell IDs (for games in other languages) against the game (changes nothing)",
  "|cffffd100/tac probe reminders|r  report what Tactara sees for the trainer, before-the-pull and supply reminders (changes nothing)",
  "|cffffd100/tac probe health|r  test whether the game can show an icon by your health (two test squares for 30 seconds)",
  "|cffffd100/tac probe target|r  test whether the game can show an icon by your target's health (a test square for 90 seconds)",
  "|cffffd100/tac probe key|r  record what your rotation key does in the next fight, in a window you can copy from (changes nothing)",
  "|cffffd100/tac probe taint|r  after a \"tainted by Tactara\" error, list what in the game's own tables is tainted (before a /reload)",
  "|cffffd100/tac probe spells|r  list every spell in your spellbook with its exact name and ID (saved per character and spec)",
  "|cffffd100/tac probe combat 10|r  in 10 seconds, list what Tactara can see of your power, spells, buffs and debuffs mid-fight",
  "|cffffd100/tac probe auras|r  for 90 seconds, note every buff and debuff of yours Tactara manages to read (fight, then stop)",
  "|cffffd100/tac probe hotkeys|r  why a helper icon shows its key or not (run it while one is missing; /tac probe hotkeys 10 waits)",
  "|cffffd100/tac probe hotkeys watch|r  watches the helper for 2 minutes and writes down each time a key goes missing",
  "|cffffd100/tac debug|r  print every press, cast and game error to chat",
  "|cffffd100/tac keydown auto / off|r  troubleshooting: fire on key down (default) or key up",
  "Key bindings: Esc > Options > Keybindings > AddOns > Tactara",
  "Tactara is an assistant: it never presses anything for you. Every cast comes from your own key press.",
}

local function HandleSlash(msg)
  -- copied commands can bring quote marks or a no-break space along
  msg = ns.trim((msg or ""):gsub("\194\160", " "):gsub("`", ""):gsub("\226\128[\152\153\156\157]", ""))
  local cmd, rest = msg:match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()

  if cmd == "" or cmd == "edit" or cmd == "config" then
    ns.Editor.Toggle()
  elseif cmd == "options" or cmd == "settings" or cmd == "opt" then
    ns.Options.Open()
  elseif cmd == "help" or cmd == "?" then
    for _, l in ipairs(HELP) do ns.Print(l) end
    if ns.Book.Available() then ns.Print("|cffffd100/tac window|r  the rotation window as an open book or plain (|cffffd100/tac window book|r / |cffffd100plain|r)") end
  elseif cmd == "use" then
    if rest:lower() == "auto" or rest == "" then
      TactaraCharDB.active = "auto"
      ns.Print("Auto-pick on: the rotation follows your talents.")
    else
      local name = ns.FindRotation(rest, ns.GetClassToken())
      if not name then
        ns.Print("No rotation matching '" .. rest .. "'. Try /tac list.")
        return
      end
      TactaraCharDB.active = name
    end
    ns.RequestRebuild("use", 0.05)
  elseif cmd == "list" then
    local list = ns.ListRotations(ns.GetClassToken())
    if #list == 0 then ns.Print("No rotations for your class yet. Make one with /tac.") end
    for _, r in ipairs(list) do
      local tag = r.edited and " (edited)" or (r.builtin and "" or " (yours)")
      local mark = (r.name == ns.activeName) and " |cff00ff00< active|r" or ""
      ns.Print("- " .. r.name .. tag .. mark)
    end
    ns.Print("Mode: " .. (TactaraCharDB.active == "auto" and "auto-pick" or "manual"))
  elseif cmd == "bind" then
    ns.StartKeyCapture(rest:lower())
  elseif cmd == "unbind" then
    ns.Unbind(rest:lower())
  elseif cmd == "macro" or cmd == "macros" then
    ns.Print("WoW doesn't let an action-bar macro run Tactara (a macro can't /click another macro). "
      .. "Use |cffffd100/tac bind|r instead: pick any key, even one your action bar uses, and Tactara "
      .. "takes it over without changing your keybinds. You can delete old 'Tactara' macros.")
  elseif cmd == "steps" or cmd == "dump" or cmd == "preview" then
    ns.PrintSequence(ns.compiled.main, "Main button")
    ns.PrintSequence(ns.compiled.aoe, "AoE button", true)
  elseif cmd == "show" or cmd == "hide" then
    local on = (cmd == "show")
    local what = rest:lower()
    if what == "" or what == "key" or what == "bar" or what == "all" or what == "both" then TactaraCharDB.showDisplay = on end
    if what == "" or what == "helper" or what == "popup" or what == "all" or what == "both" then TactaraCharDB.showHelper = on end
    ns.HelperRefresh()
  elseif cmd == "talents" or cmd == "talent" then
    local sub = rest:lower()
    if sub:match("^learn") then
      local learned, why = ns.Talents.Learn(sub:match("all") and "all" or 1)
      if not learned then ns.Print("Couldn't learn: " .. tostring(why)) end
    elseif sub:match("^auto") then
      TactaraCharDB.talentAutoLearn = not TactaraCharDB.talentAutoLearn
      ns.Print("Learning talents when you level up: " .. (TactaraCharDB.talentAutoLearn and "on" or "off (you'll get a reminder instead)"))
    else
      ns.TalentPlanner.Toggle()
    end
  elseif cmd == "minimap" then
    if rest:lower():match("^reset") then
      ns.ResetMinimapButton()
      ns.Print("Minimap button moved back to its starting spot.")
    else
      TactaraCharDB.minimapButton = not TactaraCharDB.minimapButton
      ns.UpdateMinimapButton()
      ns.Print("Minimap button " .. (TactaraCharDB.minimapButton and "on" or "off (the minimap's addon menu still has Tactara)"))
    end
  elseif cmd == "export" or cmd == "share" then
    ns.Share.ShowExport()
  elseif cmd == "import" then
    ns.Share.ShowImport()
  elseif cmd == "new" or cmd == "news" or cmd == "whatsnew" or cmd == "changes" then
    ns.Welcome.Show(nil)
  elseif cmd == "trainer" then
    local v = rest:lower()
    if v == "on" or v == "off" then
      TactaraCharDB.trainerReminder = (v == "on")
      ns.Print("Trainer reminder after a level-up " .. v .. ".")
    else
      ns.Reminders.ShowTrainer()
    end
  elseif (cmd == "buffs" or cmd == "buff" or cmd == "prepull") and rest:lower():match("^low") then
    local v = rest:lower():match("^low%s*(%a*)")
    local SAY = { early = "early (twice as long left)", normal = "normal (an hour-long buff under 5 minutes, 30-minute under 2)",
      late = "late (half as long left)", off = "off (only when a buff is missing)" }
    if SAY[v] then
      TactaraCharDB.buffLow = v
      ns.Reminders.ResetChatThrottle()
      ns.HelperRefresh()
    end
    ns.Print("Buffs running low: " .. SAY[TactaraCharDB.buffLow or "normal"] .. ". /tac buffs low early|normal|late|off")
  elseif cmd == "window" and ns.Book.Available() then
    local v = rest:lower()
    if v == "" then v = ns.Book.On() and "plain" or "book" end
    if v == "book" or v == "plain" then
      ns.Editor.SetLook(v)
      ns.Print("Rotation window: " .. (v == "book" and "the open book" or "the plain window") .. ".")
    else
      ns.Print("/tac window book or /tac window plain (just /tac window switches)")
    end
  elseif cmd == "look" or cmd == "style" then
    local v = rest:lower()
    if v == "" then v = ns.Style.Minimal() and "standard" or "minimal" end
    if ns.Style.LOOKS[v] then
      TactaraCharDB.displayStyle = v
      ns.HelperRefresh()
      ns.Print(v == "minimal" and "Display look: minimal (just the icons)."
        or "Display look: standard (framed icons, the best spell in cyan, captions under the interrupt and defensive slots).")
    else
      ns.Print("/tac look standard or /tac look minimal")
    end
  elseif cmd == "mounted" or cmd == "mount" then
    local v = rest:lower()
    if v == "on" then TactaraCharDB.hideMounted = true
    elseif v == "off" then TactaraCharDB.hideMounted = false
    else TactaraCharDB.hideMounted = not TactaraCharDB.hideMounted end
    ns.HelperRefresh()
    ns.Print("Hide the helper and key bar while mounted or on a flight path: " .. (TactaraCharDB.hideMounted and "on" or "off")
      .. (TactaraCharDB.hideMounted and not TactaraCharDB.locked and " (once the displays are locked)" or "") .. ".")
  elseif cmd == "prepull" or cmd == "pull" or cmd == "buffs" or cmd == "buff" then
    local v = rest:lower()
    local MODES = { on = "both", both = "both", chat = "both", helper = "helper", popup = "helper", off = "off" }
    if MODES[v] then
      TactaraCharDB.prePull = MODES[v]
    else
      TactaraCharDB.prePull = (TactaraCharDB.prePull == "off") and "both" or "off"
    end
    ns.Reminders.ResetChatThrottle()
    ns.HelperRefresh()
    local say = { both = "on (under the helper popup and in chat)", helper = "under the helper popup only", off = "off" }
    ns.Print("Buff reminders before and after a fight " .. say[TactaraCharDB.prePull] .. ".")
  elseif cmd == "supplies" or cmd == "supply" or cmd == "ammo" or cmd == "reagents" then
    local v = rest:lower()
    local MODES = { on = "both", both = "both", chat = "both", helper = "helper", popup = "helper", off = "off" }
    local what, num = v:match("^(%a+)%s+(%d+)$")
    local LIMITS = { ammo = { "ammoLow", 2000, "shots" }, arrows = { "ammoLow", 2000, "shots" },
      bullets = { "ammoLow", 2000, "shots" }, shards = { "shardLow", 20, "Soul Shards" }, shard = { "shardLow", 20, "Soul Shards" } }
    if what and LIMITS[what] then
      local lim = LIMITS[what]
      local n = math.min(tonumber(num), lim[2])
      TactaraCharDB[lim[1]] = n
      ns.Reminders.ResetSupplyChat()
      ns.Reminders.MarkSupplies()
      ns.HelperRefresh()
      if n == 0 then
        ns.Print(("Supplies: %s only when you're out."):format(lim[3]))
      else
        ns.Print(("Supplies: %s count as low under %d."):format(lim[3], n))
      end
    elseif MODES[v] then
      TactaraCharDB.supplies = MODES[v]
      ns.Reminders.ResetSupplyChat()
      ns.Reminders.MarkSupplies()
      ns.HelperRefresh()
      local say = { both = "on (under the helper popup, in chat and at vendors)", helper = "under the helper popup only", off = "off" }
      ns.Print("Supply reminders " .. say[TactaraCharDB.supplies] .. ".")
    else
      ns.Reminders.ShowSupplies()
    end
  elseif cmd == "sound" or cmd == "sounds" then
    local a, b = rest:lower():match("^(%S*)%s*(%S*)")
    local KINDS = { interrupt = "interrupt", interrupts = "interrupt", int = "interrupt", kick = "interrupt",
      defensive = "defensive", defensives = "defensive", def = "defensive", buff = "buff", buffs = "buff" }
    local function Label(key)
      local s = ns.SoundFor(key)
      return s and s.label or "off"
    end
    if a == "test" or a == "play" then
      local i, d = TactaraCharDB.interruptSound, TactaraCharDB.defensiveSound
      i = (i ~= "off") and i or ns.SOUND_DEFAULTS.interrupt
      d = (d ~= "off") and d or ns.SOUND_DEFAULTS.defensive
      ns.PlayAlert(i)
      C_Timer.After(1.5, function() ns.PlayAlert(d) end)
      if TactaraCharDB.buffSound ~= "off" then C_Timer.After(3, function() ns.PlayAlert(TactaraCharDB.buffSound) end) end
      ns.Print(("Playing the interrupt sound (%s), then the defensive sound (%s)."):format(Label(i), Label(d)))
    elseif KINDS[a] then
      local kind = KINDS[a]
      local key
      if b == "off" then key = "off"
      elseif b == "on" or b == "" then
        key = (b == "" and TactaraCharDB[kind .. "Sound"] ~= "off") and "off" or ns.SOUND_DEFAULTS[kind]
      elseif ns.SoundFor(b) then key = b
      end
      if key then
        TactaraCharDB[kind .. "Sound"] = key
        if key ~= "off" then ns.PlayAlert(key) end
        if kind == "buff" then
          ns.Print(("Sound with buff reminders (before and after a fight): %s."):format(Label(key)))
        else
          ns.Print(("Sound when the %s slot lights up: %s."):format(kind, Label(key)))
        end
      else
        ns.Print("No sound called \"" .. b .. "\". /tac sound lists them.")
      end
    else
      local names = {}
      for _, s in ipairs(ns.SOUNDS) do names[#names + 1] = s.key .. " (" .. s.label .. ")" end
      ns.Print(("Sounds: interrupt %s, defensive %s, buff reminders %s. Pick one with /tac sound interrupt|defensive|buffs <sound>|off: %s. /tac sound test plays them.")
        :format(Label(TactaraCharDB.interruptSound), Label(TactaraCharDB.defensiveSound), Label(TactaraCharDB.buffSound), table.concat(names, ", ")))
    end
  elseif cmd == "copy" then
    local who = rest
    if who == "" then
      ns.Profiles.ShowCopy()
    else
      local found
      for _, o in ipairs(ns.Profiles.Others()) do
        if o.key:lower():find(who:lower(), 1, true) then found = o.key break end
      end
      if found then ns.Profiles.CopyFrom(found) else ns.Print("No character called \"" .. who .. "\" has Tactara settings yet. |cffffd100/tac copy|r lists them.") end
    end
  elseif cmd == "defaults" then
    if rest:lower():match("^clear") then ns.Profiles.ClearDefault() else ns.Profiles.SaveDefault() end
  elseif cmd == "icons" then
    local a, b = rest:lower():match("^(%S*)%s*(%S*)")
    local function Count(v)
      if v == "all" then return 0 end
      local num = tonumber(v)
      return num and num >= 1 and num <= 10 and math.floor(num) or nil
    end
    if (a == "helper" or a == "popup" or a == "key" or a == "bar") and Count(b) then
      TactaraCharDB[(a == "key" or a == "bar") and "keyIcons" or "helperIcons"] = Count(b)
    elseif Count(a) then
      TactaraCharDB.keyIcons, TactaraCharDB.helperIcons = Count(a), Count(a)
    else
      ns.Print("/tac icons helper|key 1-10 or all (all = the whole rotation on the key bar, everything usable now on the helper).")
    end
    ns.HelperRefresh()
    local function Say(v) return v == 0 and "all" or tostring(v) end
    ns.Print(("Icons: helper %s, key bar %s."):format(Say(TactaraCharDB.helperIcons), Say(TactaraCharDB.keyIcons)))
  elseif cmd == "fade" then
    local a, b = rest:lower():match("^(%S*)%s*(%S*)")
    local pct = tonumber(a)
    local MODES = { show = "show", normal = "show", fade = "fade", ["see-through"] = "fade", hide = "hide" }
    if pct then
      TactaraCharDB.fadeAlpha = math.max(10, math.min(90, pct)) / 100
    elseif (a == "helper" or a == "popup" or a == "key" or a == "bar") and MODES[b] then
      TactaraCharDB[(a == "key" or a == "bar") and "keyIdle" or "helperIdle"] = MODES[b]
    elseif MODES[a] then
      TactaraCharDB.helperIdle, TactaraCharDB.keyIdle = MODES[a], MODES[a]
    else
      ns.Print("/tac fade helper|key show|fade|hide, or /tac fade 40 for how visible see-through is (10-90%).")
    end
    ns.HelperRefresh()
    ns.Print(("When not fighting: helper %s, key bar %s, see-through %d%%."):format(
      TactaraCharDB.helperIdle, TactaraCharDB.keyIdle, math.floor(TactaraCharDB.fadeAlpha * 100 + 0.5)))
  elseif cmd == "lock" then
    TactaraCharDB.locked = true
    ns.HelperRefresh()
  elseif cmd == "unlock" then
    TactaraCharDB.locked = false
    ns.HelperRefresh()
  elseif cmd == "interrupts" or cmd == "defensives" then
    local v = rest:lower()
    local cur = TactaraCharDB[cmd]
    if v == "on" then cur = true elseif v == "off" then cur = false else cur = not cur end
    TactaraCharDB[cmd] = cur
    ns.HelperRefresh()
    ns.Print((cmd == "interrupts" and "Interrupt suggestions " or "Defensive suggestions ") .. (cur and "on." or "off."))
  elseif cmd == "reasons" or cmd == "reason" or cmd == "why" then
    local v = rest:lower()
    local cur = TactaraCharDB.helperReasons
    if v == "on" then cur = true elseif v == "off" then cur = false else cur = not cur end
    TactaraCharDB.helperReasons = cur
    ns.HelperRefresh()
    ns.Print(cur and "The helper says why it picked each spell." or "The helper no longer says why it picked a spell.")
  elseif cmd == "reset" and (rest:lower():match("^key") or rest:lower():match("^bind")) then
    ns.Welcome.ResetKeys()
  elseif cmd == "keys" or cmd == "keybinds" then
    ns.Welcome.ResetKeys()
  elseif cmd == "reset" then
    ns.ResetSequence()
  elseif cmd == "keydown" then
    local v = rest:lower()
    if v == "off" then TactaraCharDB.keyDown = false else TactaraCharDB.keyDown = nil end
    ns.SyncKeyDown()
    ns.Print("Tactara now fires on " .. (ns.useKeyDown and "key down (default)" or "key up")
      .. ". Your existing Tactara macros were updated too.")
    if not ns.useKeyDown and ns.cvarKeyDown then
      ns.Print("|cffff5555Your game is set to cast on key down, so key-up mode won't cast. Use /tac keydown auto.|r")
    end
  elseif cmd == "test" or cmd == "diag" then
    ns.Diagnose()
  elseif cmd == "probe" then
    local what = rest:lower()
    if what:match("^talent") then ns.ProbeTalents()
    elseif what:match("^remind") or what:match("^trainer") or what:match("^pull") or what:match("^suppl")
      or what:match("^ammo") then ns.ProbeReminders()
    elseif what:match("^locale") or what:match("^lang") then ns.ProbeLocale()
    elseif what:match("^health") then ns.ProbeHealth()
    elseif what:match("^target") then ns.ProbeTargetHealth()
    elseif what:match("^taint") then ns.ProbeTaint()
    elseif what:match("^spell") then ns.ProbeSpells()
    elseif what:match("^combat") or what:match("^fight") then ns.ProbeCombat(what)
    elseif what:match("^aura") or what:match("^buff") then ns.ProbeAuras(what)
    elseif what:match("^hotkey") or what:match("^bind") then ns.ProbeKeys(what)
    elseif what:match("^key") then ns.ProbeKey()
    else ns.Probe() end
  elseif cmd == "spells" then
    ns.ReportSpells()
  elseif cmd == "glow" and rest ~= "" and rest:lower() ~= "on" and rest:lower() ~= "off" then
    local style = rest:lower()
    if style == "test" or style == "preview" then style = nil end
    if style and not ns.GLOW_STYLES[style] then
      ns.Print("Glow styles: strong (default), normal, subtle. /tac glow test shows a preview.")
      return
    end
    ns.SetGlowStyle(style)
    ns.Print(("Glow: %s. Previewing on your bars for 3 seconds (blue = next, red = interrupt, orange = defensive).")
      :format(TactaraDB.glowStyle))
  elseif cmd == "highlight" or cmd == "glow" then
    local v = rest:lower()
    if v == "on" then TactaraCharDB.highlight = true
    elseif v == "off" then TactaraCharDB.highlight = false
    else TactaraCharDB.highlight = not TactaraCharDB.highlight end
    ns.HelperRefresh()
    ns.Print("Bar highlight " .. (TactaraCharDB.highlight and "on" or "off") .. ".")
    if ns.Editor and ns.Editor.OnRebuilt then ns.Editor.OnRebuilt() end
  elseif cmd == "helper" then
    local v = rest:lower()
    if v == "priority" or v == "sequence" or v == "auto" then
      TactaraCharDB.helperMode = v
      ns.HelperRefresh()
    end
    ns.Print("Helper follows: " .. (TactaraCharDB.helperMode == "auto"
      and "auto (priority list, or the key's sequence while you're pressing it)" or TactaraCharDB.helperMode))
  elseif cmd == "build" then
    ns.InvalidateBuild()
    ns.Print(ns.BuildSummary())
    local name, auto, why = ns.ResolveActive()
    ns.Print(("Rotation for this build: |cffffd100%s|r (%s)%s"):format(tostring(name), tostring(why),
      auto and "" or " - auto-pick is off, /tac use auto to turn it on"))
  elseif cmd == "errors" then
    TactaraDB.hideErrors = not TactaraDB.hideErrors
    ns.Print("Error text while pressing Tactara buttons: " .. (TactaraDB.hideErrors and "hidden" or "shown"))
  elseif cmd == "debug" then
    TactaraDB.debug = not TactaraDB.debug
    ns.Print("Debug " .. (TactaraDB.debug and "on" or "off"))
  else
    ns.Print(("Unknown command \"%s\" (Tactara %s). /tac help for the list."):format(cmd, ns.VersionText()))
  end
end

-- Entry in the minimap's addon menu (shows Tactara's icon). Left-click opens the
-- rotation editor, right-click the settings page.
-- (the minimap button in Minimap.lua does the same)
function Tactara_OnAddonCompartmentClick(_, button)
  ns.LauncherClick(button)
end

function Tactara_OnAddonCompartmentEnter(_, menuButton)
  ns.LauncherTooltip(menuButton, "ANCHOR_LEFT")
end

function Tactara_OnAddonCompartmentLeave()
  if GameTooltip then GameTooltip:Hide() end
end

SLASH_TACTARA1 = "/tactara"
SLASH_TACTARA2 = "/tac"
SlashCmdList["TACTARA"] = HandleSlash
ns.HandleSlash = HandleSlash
