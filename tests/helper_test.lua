-- Smoke test: load the whole addon against a stubbed WoW API and exercise it.
local root = arg[1]
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; print("  FAIL: " .. msg) end end

---------------------------------------------------------------------------
-- Stub WoW environment
---------------------------------------------------------------------------
local chat = {}
local timers = {}
local inCombat = false
local known = {}
local buffs = {}
local cvarKeyDown = true
local macros, macroIdx = {}, 0
local frames = {}
local wrapSnippets = {}

local METHOD_PREFIXES = { "Set", "Get", "Is", "Create", "Register", "Enable", "Show", "Hide", "Clear",
  "Highlight", "Start", "Stop", "Play", "Add", "Hook", "Unregister", "Click", "Disable", "Toggle", "Raise", "Lower", "Has", "Insert" }

local function isMethod(k)
  if type(k) ~= "string" then return false end
  for _, p in ipairs(METHOD_PREFIXES) do if k:sub(1, #p) == p then return true end end
  return false
end

local newObj
newObj = function(kind, name)
  local o = { _kind = kind, _name = name, _attrs = {}, _scripts = {}, _hooks = {}, _shown = true, _text = "" }
  local impl = {
    SetAttribute = function(self, k, v) self._attrs[k] = v end,
    GetAttribute = function(self, k) return self._attrs[k] end,
    SetScript = function(self, s, f) self._scripts[s] = f end,
    GetScript = function(self, s) return self._scripts[s] end,
    HookScript = function(self, s, f) self._hooks[s] = self._hooks[s] or {}; table.insert(self._hooks[s], f) end,
    SetText = function(self, t) self._text = t end,
    GetText = function(self) return self._text end,
    SetChecked = function(self, v) self._checked = v and true or false end,
    GetChecked = function(self) return self._checked end,
    GetName = function(self) return self._name end,
    Show = function(self) local was = self._shown; self._shown = true; if not was and self._scripts.OnShow then self._scripts.OnShow(self) end end,
    Hide = function(self) self._shown = false end,
    IsShown = function(self) return self._shown end,
    GetPoint = function() return "CENTER", nil, "CENTER", 10, -20 end,
    GetWidth = function() return 100 end, GetHeight = function() return 100 end,
    GetVerticalScroll = function() return 0 end, GetVerticalScrollRange = function() return 0 end,
    CreateTexture = function() return newObj("Texture") end,
    CreateFontString = function() return newObj("FontString") end,
    CreateAnimationGroup = function() return newObj("AnimationGroup") end,
    CreateAnimation = function() return newObj("Animation") end,
    SetTexture = function(self, t) self._texture = t end,
    GetFrameLevel = function(self) return self._level or 5 end,
    SetFrameLevel = function(self, l) self._level = l end,
    SetAlpha = function(self, a) self._alpha = a end,
    GetAlpha = function(self) return self._alpha or 1 end,
    IsVisible = function(self) return self._shown end,
  }
  return setmetatable(o, { __index = function(t, k)
    if impl[k] then return impl[k] end
    if isMethod(k) then return function() end end
    return nil
  end })
end

function CreateFrame(kind, name, parent, template)
  if template and template:find("NoSuchTemplate") then error("unknown template") end
  local f = newObj(kind, name)
  f._template = template
  if name then _G[name] = f; frames[name] = f end
  return f
end
UIParent = newObj("Frame", "UIParent")
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(chat, m) end }
C_Timer = { After = function(d, f) table.insert(timers, f) end }
local function runTimers() local n = 0 while #timers > 0 and n < 100 do n = n + 1; table.remove(timers, 1)() end end
function InCombatLockdown() return inCombat end
function UnitClass() return "Warrior", "WARRIOR", 1 end
function GetCVarBool(k) if k == "ActionButtonUseKeyDown" then return cvarKeyDown end end
now = 1000
function GetTime() return now end
function SecureHandlerWrapScript(frame, script, header, pre) wrapSnippets[frame] = pre end
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
SlashCmdList = {}
UISpecialFrames = {}
GameTooltip = newObj("GameTooltip")
ChatFontNormal = {}
Enum = { SpellBookItemType = { Spell = 1, FutureSpell = 2 } }
C_SpellBook = {
  FindSpellBookSlotForSpell = function(name) if known[name] then return 1, 0 end return nil end,
  GetSpellBookItemInfo = function() return { itemType = 1 } end,
}
C_Spell = { GetSpellTexture = function(name) return known[name] and ("icon:" .. name) or nil end }
C_UnitAuras = { GetAuraDataBySpellName = function(unit, name) if buffs[name] then return { expirationTime = 1000 + buffs[name] } end end }
function GetMacroIndexByName(n) for i, m in pairs(macros) do if m.name == n then return i end end return 0 end
function CreateMacro(name, icon, body, perChar) macroIdx = macroIdx + 1; macros[macroIdx] = { name = name, body = body }; return macroIdx end
function EditMacro(i, name, icon, body) macros[i].body = body; return i end
function GetMacroInfo(i) local m = macros[i]; if m then return m.name, 134400, m.body end end
function GetBindingKey(action) if action == "CLICK TactaraMainButton:LeftButton" then return "F" end end
overrides = {}
shiftDown = false
function SetOverrideBindingClick(owner, prio, key, button) overrides[key] = button end
function ClearOverrideBindings(owner) for k in pairs(overrides) do overrides[k] = nil end end
function IsShiftKeyDown() return shiftDown end
function IsControlKeyDown() return false end
function IsAltKeyDown() return false end
function UnitAffectingCombat() return inCombat end
function GetBuildInfo() return "1.60.1", "70000", "Nov 2026", 16001 end
C_Spell.GetSpellName = function(id) return ({ [78] = "Heroic Strike" })[id] end

-- run the secure snippet the way the game would on a click, then the post-hooks
UIErrorsFrame = newObj("Frame", "UIErrorsFrame")
local errorsShownDuringCast
local function click(btn, down)
  for _, h in ipairs(btn._hooks.PreClick or {}) do h(btn, "LeftButton", down) end
  errorsShownDuringCast = UIErrorsFrame:IsShown()
  local pre = wrapSnippets[btn]
  local fn = assert(load("local self, button, down = ...\n" .. pre))
  local res = fn(btn, "LeftButton", down)
  local fired = (res ~= false)
  local cast = fired and btn._attrs.macrotext or nil
  for _, h in ipairs(btn._hooks.OnClick or {}) do h(btn, "LeftButton", down) end
  return cast
end

local function fire(event, ...)
  local f = _G.__TactaraNS.eventFrame
  f._scripts.OnEvent(f, event, ...)
  runTimers()
end

---------------------------------------------------------------------------
-- Load the addon in TOC order
---------------------------------------------------------------------------
local ns = {}
_G.__TactaraNS = ns
local toc = io.open(root .. "/Tactara.toc"):read("a")
for line in toc:gmatch("[^\r\n]+") do
  if not line:find("^##") and line:find("%.lua$") then
    local path = root .. "/" .. line:gsub("\\", "/")
    local fn = assert(loadfile(path))
    local ok, err = pcall(fn, "Tactara", ns)
    check(ok, "loading " .. line .. ": " .. tostring(err))
  end
end
check(SlashCmdList.TACTARA ~= nil, "slash command registered")
check(frames.TactaraMainButton and frames.TactaraAoEButton, "secure buttons created")
check(frames.TactaraMainButton._template == "SecureActionButtonTemplate,SecureHandlerBaseTemplate", "button template")


---------------------------------------------------------------------------
-- Helper / bar highlight tests
---------------------------------------------------------------------------
local IDS = { ["Heroic Strike"] = 78, Rend = 772, Charge = 100, ["Battle Shout"] = 6673, Overpower = 7384,
  Execute = 5308, Slam = 1464, Bloodrage = 2687, ["Victory Rush"] = 34428, ["Sunder Armor"] = 7386,
  ["Thunder Clap"] = 6343, ["Battle Stance"] = 2457, Cleave = 845, Hamstring = 1715,
  Pummel = 6552, ["Shield Bash"] = 72, Retaliation = 20230, ["Concussion Blow"] = 12809, ["Shield Wall"] = 871 }
local NAMES = {}
for n, id in pairs(IDS) do NAMES[id] = n end
C_Spell.GetSpellName = function(id) return NAMES[id] end
C_Spell.GetSpellTexture = function(name) return "icon:" .. tostring(name) end

local cooldowns, usable = {}, {}
C_Spell.GetSpellCooldown = function(name)
  if cooldowns[name] == "hidden" then
    return setmetatable({}, { __index = function() error("secret value") end })
  end
  return cooldowns[name] or { isActive = false, isOnGCD = false, startTime = 0, duration = 0 }
end
C_Spell.IsSpellUsable = function(name)
  local u = usable[name]
  if u == "hidden" then error("secret value") end
  if u == nil then return true, false end
  return u[1], u[2]
end
local hasTarget = false
-- the two macro conditions the key's snippet asks about
function SecureCmdOptionParse(o)
  if o == "[combat] 1; 0" then return inCombat and "1" or "0" end
  if o == "[harm,nodead] 1; 0" then return hasTarget and "1" or "0" end
  error("condition not in the stand-in: " .. tostring(o))
end
local nameplates = 0
local playerAuras, targetAuras = {}, {}
function UnitExists(u)
  if u == "target" then return hasTarget end
  local n = u and tonumber(u:match("^nameplate(%d+)$"))
  return n ~= nil and n <= nameplates
end
function UnitCanAttack() return true end
function UnitIsDead() return false end
C_UnitAuras.GetAuraDataBySpellName = function(unit, name, filter)
  local t = (unit == "player") and playerAuras or targetAuras
  local a = t[name]
  if a == "hidden" then error("secret value") end
  if type(a) == "table" and a.name == nil then a.name = name end      -- the game always gives it
  return a
end

-- action bars: slots 1-9 on ActionButton1-9, a macro on slot 8, a Bartender button on slot 20
local actionSlots = {
  [1] = { "spell", 78 }, [2] = { "spell", 772 }, [3] = { "spell", 7384 }, [4] = { "spell", 1464 },
  [5] = { "spell", 100 }, [6] = { "spell", 6673 }, [7] = { "spell", 5308 }, [8] = { "macro", 3 },
  [9] = { "spell", 2687 }, [20] = { "spell", 78 },
}
function GetActionInfo(slot) local a = actionSlots[slot]; if a then return a[1], a[2] end end
function GetMacroSpell(i) if i == 3 then return 34428 end end
for i = 1, 12 do local b = CreateFrame("CheckButton", "ActionButton" .. i); b.action = i end
local bt = CreateFrame("CheckButton", "BT4Button1"); bt._state_type = "action"; bt._state_action = 20

for _, s in ipairs({ "Battle Stance", "Battle Shout", "Heroic Strike", "Rend", "Charge", "Thunder Clap", "Hamstring",
  "Bloodrage", "Sunder Armor", "Overpower", "Victory Rush", "Slam", "Execute", "Cleave" }) do known[s] = true end
fire("ADDON_LOADED", "Tactara")
fire("PLAYER_LOGIN")
SlashCmdList.TACTARA("use arms"); runTimers()
SlashCmdList.TACTARA("helper sequence")
local H = ns.Helper
local function litNames()
  local out = {}
  for btn in pairs(H.lit) do out[#out + 1] = btn:GetName() end
  table.sort(out)
  return table.concat(out, ",")
end
local function tick() ns.HelperRefresh() end

-- 1) nothing to suggest without an enemy target out of combat
tick()
check(ns.lastHighlight == nil and litNames() == "", "no glow without a target")

-- 2) target an enemy: the pull (Charge) glows on its button
hasTarget = true; tick()
check(ns.lastHighlight == "Charge" and litNames() == "ActionButton5", "pull glow on Charge: " .. litNames())
check(H.glows[_G.ActionButton5]._shown, "glow frame shown")

-- 3) Charge on cooldown -> opener step 1 (Bloodrage > Battle Shout)
cooldowns["Charge"] = { isActive = true, isOnGCD = false }
tick()
check(ns.lastHighlight == "Bloodrage" and litNames() == "ActionButton9", "Charge on cd -> Bloodrage: " .. tostring(ns.lastHighlight))
check(not H.glows[_G.ActionButton5]._shown, "old glow hidden")
cooldowns["Charge"] = nil

-- 4) combat + manual casts move the helper along
inCombat = true; now = now + 5
tick()
check(ns.lastHighlight == "Bloodrage", "combat start: opener step 1")
local evf = ns.helperFrame
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS.Bloodrage)
check(H.idx == 2 and ns.lastHighlight == "Rend", "after Bloodrage -> Rend, got idx " .. H.idx .. " " .. tostring(ns.lastHighlight))
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS.Rend)
check(H.idx == 3, "after Rend -> loop start")
local comp = ns.compiled.main
print("loop step 3: " .. comp.steps[3].label)

-- 5) inside a step: skip unusable fallbacks
usable["Overpower"] = { false, false }        -- no dodge
usable["Execute"] = { false, false }          -- target above 20%
tick()
check(ns.lastHighlight == "Slam", "no Overpower proc, no Execute -> Slam, got " .. tostring(ns.lastHighlight))
usable["Overpower"] = nil
tick()
check(ns.lastHighlight == "Overpower", "Overpower proc -> Overpower")
check(_G.ActionButton3 and litNames() == "ActionButton3", "glow on Overpower button")

-- 6) not enough rage still points at the right button
usable["Overpower"] = { false, true }
tick()
check(ns.lastHighlight == "Overpower", "waiting on Rage keeps Overpower highlighted")
usable["Overpower"] = nil

-- 7) global cooldown doesn't count as a cooldown
cooldowns["Overpower"] = { isActive = true, isOnGCD = true }
tick()
check(ns.lastHighlight == "Overpower", "GCD ignored")
-- 8) real cooldown skips to the next fallback
cooldowns["Overpower"] = { isActive = true, isOnGCD = false }
usable["Execute"] = { false, false }
tick()
check(ns.lastHighlight == "Slam", "Overpower on cooldown -> Slam")
cooldowns["Overpower"] = nil; usable["Execute"] = nil

-- 9) hidden values (restricted fights): fall back to the step's first spell
cooldowns["Overpower"] = "hidden"; usable["Overpower"] = "hidden"
tick()
check(ns.lastHighlight == "Overpower", "hidden cooldown/usable -> rotation order")
cooldowns["Overpower"] = nil; usable["Overpower"] = nil

-- 10) a manual cast of a later step jumps ahead
local before = H.idx
local target
for k = 1, 3 do
  local i = before
  for _ = 1, k do i = ns.NextStepIdx(comp, i) end
  if comp.steps[i].spells[1] == "Victory Rush" then target = i end
end
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS["Victory Rush"])
if target then
  check(H.idx == ns.NextStepIdx(comp, target), "jumped past the Victory Rush step")
else
  print("(Victory Rush not within lookahead from step " .. before .. ")")
end
-- macro button (slot 8) found for Victory Rush
local vr = ns.ButtonsForSpell("Victory Rush")
check(#vr == 1 and vr[1] == _G.ActionButton8, "spell inside a macro is found on the bar")
-- Bartender button found for Heroic Strike
local hs = ns.ButtonsForSpell("Heroic Strike")
local names = {}
for _, b in ipairs(hs) do names[#names + 1] = b:GetName() end
table.sort(names)
check(table.concat(names, ",") == "ActionButton1,BT4Button1", "Blizzard + Bartender buttons: " .. table.concat(names, ","))

-- 11) a cast that isn't in the next steps doesn't move anything
local idxBefore = H.idx
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS["Hamstring"])
check(H.idx == idxBefore, "unrelated cast ignored")

-- 12) Tactara key press syncs to the button and swallows its own cast event
local main = frames.TactaraMainButton
click(main, true)
check(H.idx == main._attrs.idx, "helper follows the Tactara button")
local afterPress = H.idx
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS.Slam)
check(H.idx == afterPress, "cast right after a Tactara press doesn't double-advance")

-- 13) stance swap re-pages the bar: glow follows the spell to its new button
now = now + 5
H.idx = 3; usable["Execute"] = { false, false }
tick()
local spellNow = ns.lastHighlight
local oldBtn = litNames()
-- move that spell to slot 11
for slot, a in pairs(actionSlots) do if a[1] == "spell" and NAMES[a[2]] == spellNow then actionSlots[slot] = nil end end
actionSlots[11] = { "spell", IDS[spellNow] }
evf._scripts.OnEvent(evf, "UPDATE_SHAPESHIFT_FORM")
check(litNames() == "ActionButton11", "after stance page swap: " .. oldBtn .. " -> " .. litNames())

-- 14) key bar shows the key's next press; helper popup shows the best priority pick
check(ns.display.icons[1]._texture == "icon:" .. ns.KeyQueue(1)[1], "key bar icon 1 = key's next press")
check(ns.helperPopup.icons[1].tex._texture == "icon:" .. ns.HelperQueue(1, true, "priority")[1], "popup icon 1 = best priority pick")

-- 14b) the display look: framed icons in Tactara's cyan, or just the icons
do
  local S = ns.Style
  local pop, bar = ns.helperPopup, ns.display
  local function edges(h) return h.edges.thickness, h.edges.color end
  check(S.Brand("Tactara") == "|cff4fc3f7Tactara|r" and ns.GLOW_COLORS.next == S.BRAND, "one accent: chat prefix, glow and frames")
  check(TactaraCharDB.displayStyle == "standard" and S.Look() == "standard", "standard look by default")
  local t, c = edges(pop.icons[1])
  check(t == 2 and c == S.BRAND, "best spell now: a cyan frame")
  t, c = edges(pop.icons[2])
  check(t == 1 and c == S.DARK, "the ones after it: a thin dark frame")
  t, c = edges(pop.interrupt)
  check(t == 2 and c == ns.GLOW_COLORS.interrupt and pop.interrupt.tag:IsShown() and pop.interrupt.tag:GetText() == "INTERRUPT"
    and pop.interrupt.tag.captionColor == ns.GLOW_COLORS.interrupt, "interrupt slot: red frame, red caption")
  t, c = edges(pop.defensive)
  check(t == 2 and c == ns.GLOW_COLORS.defensive and pop.defensive.tag:GetText() == "DEFENSIVE", "defensive slot: orange")
  t, c = edges(bar.icons[1])
  check(t == 2 and c == S.BRAND and bar.icons[1].edges:IsShown(), "key bar: next press framed in cyan")
  check(edges(bar.icons[2]) == 1, "key bar: the rest thin")
  check(pop.pullTag.captionColor == S.BRAND and bar.pullTag.captionColor == S.BRAND, "PULL in cyan")

  SlashCmdList.TACTARA("look minimal")
  check(TactaraCharDB.displayStyle == "minimal", "/tac look minimal")
  check(edges(pop.icons[1]) == 0 and edges(pop.icons[2]) == 0 and edges(bar.icons[1]) == 0, "minimal: no frames on spell icons")
  t, c = edges(pop.interrupt)
  check(t == 1 and c == ns.GLOW_COLORS.interrupt and not pop.interrupt.tag:IsShown(), "minimal: interrupt keeps a thin red edge, no caption")
  SlashCmdList.TACTARA("look")
  check(TactaraCharDB.displayStyle == "standard" and edges(pop.icons[1]) == 2 and pop.interrupt.tag:IsShown(), "/tac look toggles back")
  SlashCmdList.TACTARA("look shiny")
  check(TactaraCharDB.displayStyle == "standard", "unknown look: unchanged")

  -- an icon that's hidden takes its frame with it
  local keep = TactaraCharDB.keyIcons
  TactaraCharDB.keyIcons = 1
  ns.UpdateDisplay()
  check(not bar.icons[2]:IsShown() and not bar.icons[2].edges:IsShown(), "hidden key bar icon: no frame left behind")
  TactaraCharDB.keyIcons = keep
  ns.UpdateDisplay()
  check(bar.icons[2].edges:IsShown(), "and back")
end

-- 15) highlight off -> glows cleared
SlashCmdList.TACTARA("highlight")
check(litNames() == "" and ns.lastHighlight == nil, "/tac highlight off clears glows")
SlashCmdList.TACTARA("highlight")
check(litNames() ~= "", "/tac highlight on again")

-- 15b) glow strength + preview
local g1 = H.glows[next(H.lit)]
check(g1 and g1.style == "strong" and #g1.parts == 13, "default glow is strong: 2 halo rings + border + tint = 13 parts, got " .. tostring(g1 and #g1.parts))
local pendingBefore = #timers
SlashCmdList.TACTARA("glow subtle")
check(TactaraDB.glowStyle == "subtle", "/tac glow subtle saved")
local kinds = {}
for btn, kind in pairs(H.lit) do kinds[#kinds + 1] = kind; check(H.glows[btn].style == "subtle", "preview uses the new style") end
table.sort(kinds)
check(table.concat(kinds, ",") == "defensive,interrupt,next", "preview shows all three colors: " .. table.concat(kinds, ","))
tick()
check(#kinds == 3 and ns.previewing, "preview isn't overwritten by the tick")
runTimers()
check(not ns.previewing, "preview ends after its timer")
local g2 = H.glows[next(H.lit)]
check(g2 and g2.style == "subtle" and #g2.parts == 5, "subtle glow: border + tint only, got " .. tostring(g2 and #g2.parts))
chat = {}
SlashCmdList.TACTARA("glow sparkly")
check(table.concat(chat):find("Glow styles"), "unknown style explains the options")
SlashCmdList.TACTARA("glow strong")
runTimers()
check(H.glows[next(H.lit)].style == "strong", "back to strong")

-- 16) combat ends: back to the start, glow goes to Charge (target still up)
inCombat = false
fire("PLAYER_REGEN_ENABLED")
tick()
check(H.idx == 1 and ns.lastHighlight == "Charge", "after combat: reset, Charge glows")

-- 17) diagnostics mention the highlight
chat = {}
SlashCmdList.TACTARA("test")
check(table.concat(chat, "\n"):find("bar highlight ON %(%a[%a ]+%) | timers: .- | %d+ action buttons found | now pointing at: Charge"), "diagnostics line: " .. table.concat(chat, "\n"))

-- 18) /tac probe runs in and out of combat, with missing and present APIs
function GetNumTalentTabs() return 3 end
function GetTalentTabInfo(i) return i, ({ "Arms", "Fury", "Protection" })[i], "", 0, ({ 5, 0, 0 })[i] end
function UnitPower() return 12 end
function UnitHealth() return 40 end
function UnitHealthMax() return 100 end
issecretvalue = function(v) return v == "SECRET" end
targetAuras["Rend"] = { expirationTime = "SECRET", duration = 21 }
for _, combat in ipairs({ false, true }) do
  inCombat = combat
  chat = {}
  local okP, eP = pcall(SlashCmdList.TACTARA, "probe")
  check(okP, "/tac probe runs (combat=" .. tostring(combat) .. "): " .. tostring(eP))
  local out = table.concat(chat, "\n")
  check(out:find("talents %(Tactara reader%)") and out:find("talent layout"), "probe shows talent reader + layout")
  check(out:find("no such API"), "probe reports missing APIs")
  check(out:find("Rend on target: |cffff5555HIDDEN"), "probe flags hidden values")
  if combat then print("\nprobe sample:\n" .. out) end
end
inCombat = false
targetAuras["Rend"] = nil

-- 18c) /tac probe: which ways of reading your own health the game allows
-- (0.19.3: UnitHealth("player") is hidden even out of combat; the max isn't)
do
  local realSecret = issecretvalue
  local saved = { UnitHealth, UnitHealthMax, UnitHealthPercent, UnitHealthMissing, C_Secrets, PlayerFrame }
  issecretvalue = function(v) return v == "SECRET" end
  UnitHealth = function() return "SECRET" end
  UnitHealthMax = function() return 638 end
  UnitHealthPercent = function() return 72 end
  UnitHealthMissing = function() return "SECRET" end
  C_Secrets = { ShouldUnitHealthBeSecret = function() return true end,
    ShouldUnitPowerBeSecret = function() return false end, ShouldSpellAuraBeSecret = function() return true end,
    ShouldUnitAuraIndexBeSecret = function(unit, index)
      if index == nil then error("bad argument #2 to '?' (Usage: local isAuraSecret = C_Secrets.ShouldUnitAuraIndexBeSecret(unit, index))") end
      return true
    end }
  PlayerFrame = { healthbar = { GetValue = function() return "SECRET" end, GetMinMaxValues = function() return 0, 638 end } }
  chat = {}
  local okP, eP = pcall(SlashCmdList.TACTARA, "probe")
  local out = table.concat(chat, "\n")
  check(okP, "/tac probe with the health checks: " .. tostring(eP))
  check(out:find("health functions the game has: UnitHealth UnitHealthMax UnitHealthMissing UnitHealthPercent", 1, true),
    "probe lists the game's health functions")
  check(out:find("UnitHealthPercent(player): 72", 1, true) and out:find("UnitHealthMissing(player): |cffff5555HIDDEN", 1, true),
    "probe tries each one and shows what it gives")
  check(out:find("ShouldUnitAuraIndexBeSecret(player): needs more than a unit", 1, true) and not out:find("bad argument", 1, true),
    "a check that needs more than a unit says so (no red error)")
  check(out:find("what the game hides (C_Secrets): ShouldSpellAuraBeSecret ShouldUnitAuraIndexBeSecret ShouldUnitHealthBeSecret ShouldUnitPowerBeSecret", 1, true)
    and out:find("ShouldUnitHealthBeSecret(player): true", 1, true) and out:find("ShouldUnitPowerBeSecret(player): false", 1, true),
    "probe lists what the game says it hides, and asks it about you")
  check(out:find("health bar on your player frame: |cffff5555HIDDEN|r, 638", 1, true), "probe reads your player frame's health bar")
  issecretvalue = realSecret
  UnitHealth, UnitHealthMax, UnitHealthPercent, UnitHealthMissing, C_Secrets, PlayerFrame =
    saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
end

-- 18d) /tac probe health: can the game show an icon by your health without
-- Tactara reading it? Lists the curve functions, tests a curve, and shows two
-- test squares for 30 seconds whose alpha the game sets from your health.
do
  local realSecret = issecretvalue
  local saved = { C_CurveUtil, CurveConstants, UnitHealthPercent, Enum }
  issecretvalue = function(v) return v == "SECRET" end
  -- no curve functions: says so, no squares, no error
  C_CurveUtil, CurveConstants, UnitHealthPercent = nil, nil, nil
  chat = {}
  local ok0, e0 = pcall(SlashCmdList.TACTARA, "probe health")
  local out0 = table.concat(chat, "\n")
  check(ok0 and out0:find("curve functions (C_CurveUtil): |cffaaaaaano such API", 1, true)
    and not (frames.TactaraHealthTest and frames.TactaraHealthTest:IsShown()),
    "probe health without curve functions: says so: " .. tostring(e0))
  -- with them
  local function NewCurve()
    local c = { points = {}, kind = 0 }
    function c:SetType(t) self.kind = t end
    function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
    function c:Evaluate(x)
      local v = self.points[1] and self.points[1][2]
      for _, p in ipairs(self.points) do if x >= p[1] then v = p[2] end end
      return v
    end
    return c
  end
  C_CurveUtil = { CreateCurve = NewCurve }
  CurveConstants = { ScaleTo100 = 1 }
  Enum = Enum or {}
  Enum.LuaCurveType = { Linear = 0, Step = 1 }
  local gotCurve
  UnitHealthPercent = function(_, _, curve) gotCurve = curve; return "SECRET" end
  chat = {}
  local ok1, e1 = pcall(SlashCmdList.TACTARA, "probe health")
  local out = table.concat(chat, "\n")
  check(ok1, "/tac probe health runs: " .. tostring(e1))
  check(out:find("curve functions (C_CurveUtil): CreateCurve", 1, true), "lists the curve functions")
  check(out:find("curve methods: AddPoint Evaluate SetType", 1, true), "lists what a curve can do")
  check(out:find("test curve, 0-1 scale, at 50% / 95%: 1, 0", 1, true)
    and out:find("test curve, 0-100 scale, at 50 / 95: 1, 0", 1, true), "tests both curves on plain numbers")
  check(out:find("your health through the curve: |cffff5555HIDDEN", 1, true), "reads health through the curve")
  local hf = frames.TactaraHealthTest
  check(hf and hf:IsShown() and hf.squares and #hf.squares == 2, "two test squares on screen")
  hf:GetScript("OnUpdate")(hf, 0.2)
  check(hf.squares[1]._alpha == "SECRET" and hf.squares[2]._alpha == "SECRET" and gotCurve,
    "the game's value goes straight to each square's alpha")
  check(out:find("30 seconds", 1, true), "says how long the test runs")
  now = now + 31
  hf:GetScript("OnUpdate")(hf, 0.2)
  check(not hf:IsShown(), "test squares go away after 30 seconds")
  chat = {}
  local _ = pcall(SlashCmdList.TACTARA, "probe health")
  hf:GetScript("OnUpdate")(hf, 0.2)
  check(hf:IsShown(), "and can be run again")
  hf:Hide()
  issecretvalue = realSecret
  C_CurveUtil, CurveConstants, UnitHealthPercent, Enum = saved[1], saved[2], saved[3], saved[4]
end

-- 18b) in a dungeon fight the game hides your target's name. Text built from a
-- hidden value stays hidden, and the game's table.concat refuses it (reported
-- in 0.19.2: "invalid value (secret) at index 1 in table for 'concat'").
do
  local realConcat, realSecret = table.concat, issecretvalue
  issecretvalue = function(v) return type(v) == "string" and v:find("SECRET", 1, true) ~= nil end
  table.concat = function(t, ...)
    for i, v in ipairs(t) do
      if issecretvalue(v) then error(("invalid value (secret) at index %d in table for 'concat'"):format(i), 2) end
    end
    return realConcat(t, ...)
  end
  UnitName = function(u) return u == "target" and "SECRET" or "Zud" end
  GetInstanceInfo = function() return "Hall of Thanes", "party" end
  inCombat = true
  chat = {}
  local okP, eP = pcall(SlashCmdList.TACTARA, "probe")
  local out = realConcat(chat, "\n")
  check(okP, "/tac probe in a dungeon fight with the target's name hidden: " .. tostring(eP))
  check(out:find("target: HIDDEN", 1, true) and out:find("in Hall of Thanes (party)", 1, true),
    "probe header: target HIDDEN, instance named: " .. out:sub(1, 200))
  check(not out:find("SECRET", 1, true), "no hidden value reaches chat")
  chat = {}
  local okPr = pcall(ns.Print, "name:", "SECRET", 5)
  check(okPr and chat[1] and chat[1]:find("name: (hidden) 5", 1, true), "ns.Print shows a hidden value as (hidden)")
  table.concat, issecretvalue = realConcat, realSecret
  UnitName, GetInstanceInfo = nil, nil
  inCombat = false
end

---------------------------------------------------------------------------
-- 19) priority mode (best spell right now)
---------------------------------------------------------------------------
SlashCmdList.TACTARA("helper priority")
inCombat = true; hasTarget = true; nameplates = 1; now = now + 60   -- let earlier Rend/Battle Shout timers run out
for k in pairs(cooldowns) do cooldowns[k] = nil end
for k in pairs(usable) do usable[k] = nil end
local function pick() ns.HelperRefresh(); return ns.lastHighlight end
check(pick() == "Battle Shout", "Battle Shout missing -> top priority, got " .. tostring(pick()))
playerAuras["Battle Shout"] = { expirationTime = now + 100, duration = 120 }
check(pick() == "Bloodrage", "Battle Shout up -> Bloodrage")
playerAuras["Battle Shout"] = { expirationTime = now + 2, duration = 120 }
check(pick() == "Battle Shout", "Battle Shout about to expire -> refresh it")
playerAuras["Battle Shout"] = { expirationTime = now + 100, duration = 120 }
cooldowns["Bloodrage"] = { isActive = true, isOnGCD = false }
check(pick() == "Rend", "Rend not on target -> Rend first (Icy Veins, December 17), got " .. tostring(pick()))
targetAuras["Rend"] = { expirationTime = now + 15, duration = 21 }
check(pick() == "Overpower", "1 enemy, Rend up: skip AoE lines -> Overpower, got " .. tostring(pick()))
nameplates = 3
check(pick() == "Thunder Clap", "3 enemies -> Thunder Clap, got " .. tostring(pick()))
nameplates = 1
usable["Overpower"] = { false, false }
usable["Execute"] = { false, false }
usable["Victory Rush"] = { false, false }
check(pick() == "Slam", "Rend up -> Slam, got " .. tostring(pick()))
usable["Slam"] = { false, true }
check(pick() == "Heroic Strike", "ready spell beats one waiting on Rage, got " .. tostring(pick()))
usable["Heroic Strike"] = { false, true }
check(pick() == "Slam", "everything waiting on Rage -> best of those, got " .. tostring(pick()))
usable["Slam"] = nil; usable["Heroic Strike"] = nil
-- hidden auras: lines that need them are skipped, not guessed
playerAuras["Battle Shout"] = "hidden"; targetAuras["Rend"] = "hidden"
check(pick() == "Slam", "hidden auras -> skip those lines, got " .. tostring(pick()))
playerAuras["Battle Shout"] = { expirationTime = now + 100, duration = 120 }; targetAuras["Rend"] = nil
-- 19b) own timers when the game won't report buffs/debuffs (Forever's behaviour)
local savedAuraFn = C_UnitAuras.GetAuraDataBySpellName
C_UnitAuras.GetAuraDataBySpellName = function() return nil end   -- lookup comes back empty
now = now + 200
check(pick() == "Battle Shout", "no info, no timer -> Battle Shout")
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS["Battle Shout"])
check(pick() ~= "Battle Shout", "after casting Battle Shout it drops off (timer), got " .. tostring(pick()))
now = now + 118
check(pick() == "Battle Shout", "timer about to run out -> refresh Battle Shout")
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS["Battle Shout"])
check(pick() == "Rend", "next up: Rend, got " .. tostring(pick()))
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS.Rend)
check(pick() == "Slam", "after casting Rend it drops off, got " .. tostring(pick()))
-- unreadable target IDs: a new target clears the Rend timer
ns.trackerFrame._scripts.OnEvent(ns.trackerFrame, "PLAYER_TARGET_CHANGED")
check(pick() == "Rend", "new target -> Rend again")
-- readable target IDs: timers stick to each target
local guid = "Creature-A"
function UnitGUID(u) if u == "target" then return guid end end
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS.Rend)
check(pick() == "Slam", "Rend on A")
guid = "Creature-B"; ns.trackerFrame._scripts.OnEvent(ns.trackerFrame, "PLAYER_TARGET_CHANGED")
check(pick() == "Rend", "B has no Rend")
guid = "Creature-A"; ns.trackerFrame._scripts.OnEvent(ns.trackerFrame, "PLAYER_TARGET_CHANGED")
check(pick() == "Slam", "back on A: Rend still ticking")
-- hidden target IDs (reported in 0.19.2: Tracker.lua:207 "attempted to index a
-- table that cannot be indexed with secret keys"). Joining a hidden GUID into
-- text doesn't fail, it gives more hidden text, and the game refuses hidden
-- table keys. Here the timer table refuses them the same way.
do
  local function upvalue(fn, want)
    for i = 1, 80 do
      local n, v = debug.getupvalue(fn, i)
      if n == nil then return nil end
      if n == want then return v end
    end
  end
  local tracked = upvalue(ns.TrackCast, "tracked")
  local H = upvalue(ns.OnPlayerCast, "H")
  check(tracked and tracked.target and H, "test can reach the timer table and helper state")
  local realSecret = issecretvalue
  issecretvalue = function(v) return type(v) == "string" and v:find("SECRET", 1, true) ~= nil end
  local function refuse(_, k)
    if issecretvalue(k) then error("attempted to index a table that cannot be indexed with secret keys", 2) end
  end
  setmetatable(tracked.target, { __index = refuse,
    __newindex = function(t, k, v) refuse(t, k); rawset(t, k, v) end })
  guid = "SECRET-GUID"; ns.trackerFrame._scripts.OnEvent(ns.trackerFrame, "PLAYER_TARGET_CHANGED")
  local okE, eE = pcall(evf._scripts.OnEvent, evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS.Rend)
  check(okE, "casting Rend with the target's ID hidden: no error (" .. tostring(eE) .. ")")
  local okR, left = pcall(ns.TrackedRemaining, "target", "Rend")
  check(okR and type(left) == "number" and left > 0, "Rend timer kept for the current target: " .. tostring(left))
  local okP, picked = pcall(pick)
  check(okP and picked == "Slam", "helper sees Rend ticking, next is Slam: " .. tostring(picked))
  -- if tracking ever fails, the helper still moves on to the next step
  local realTrack = ns.TrackCast
  ns.TrackCast = function() error("tracking broke") end
  local comp = ns.HelperComp()
  H.lastPress, H.idx = -100, 1
  local stepSpell = comp.steps[1] and comp.steps[1].spells and comp.steps[1].spells[1]
  local okC = pcall(ns.OnPlayerCast, IDS[stepSpell] or IDS.Rend)
  check(okC and H.idx ~= 1, ("a cast still advances the helper when tracking fails (%s, step %s)")
    :format(tostring(stepSpell), tostring(H.idx)))
  ns.TrackCast = realTrack
  setmetatable(tracked.target, nil)
  issecretvalue = realSecret
  guid = "Creature-A"; ns.trackerFrame._scripts.OnEvent(ns.trackerFrame, "PLAYER_TARGET_CHANGED")
end
-- a cast that isn't a buff/debuff check isn't tracked
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS["Heroic Strike"])
check(not ns.TrackerSummary():find("Heroic Strike"), "Heroic Strike not tracked")
print("timers: " .. ns.TrackerSummary())
-- the game's real answer wins and teaches the real duration
C_UnitAuras.GetAuraDataBySpellName = function(unit, name)
  if name == "Battle Shout" then return { expirationTime = now + 50, duration = 90 } end
end
check(pick() ~= "Battle Shout", "game says Battle Shout is up")
C_UnitAuras.GetAuraDataBySpellName = function() return nil end
now = now + 200
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS["Battle Shout"])
now = now + 88
check(pick() == "Battle Shout", "learned 90s duration: refresh at 88s")
-- out of combat the opener skips Battle Shout while our timer has time left
evf._scripts.OnEvent(evf, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", IDS["Battle Shout"])
inCombat = false; fire("PLAYER_REGEN_ENABLED")
check(not frames.TactaraMainButton._attrs.step1:find("Battle Shout"), "opener skips Battle Shout (timer)")
inCombat = true
C_UnitAuras.GetAuraDataBySpellName = savedAuraFn
UnitGUID = nil
now = now + 200
playerAuras["Battle Shout"] = { expirationTime = now + 100, duration = 120 }

-- 19c) Paladin auras (and stances, forms) are on the stance bar: it knows
-- which one is on even when buffs are hidden, and after a reload
do
  local forms = {}
  GetNumShapeshiftForms = function() return #forms end
  GetShapeshiftFormInfo = function(i)
    local f = forms[i]
    return "icon", f.on, true, f.id
  end
  local realName = C_Spell.GetSpellName
  C_Spell.GetSpellName = function(id) return ({ [10293] = "Devotion Aura", [10301] = "Retribution Aura" })[id] or realName(id) end
  C_UnitAuras.GetAuraDataBySpellName = function() return nil end   -- Forever hides the buff
  local dev = { kind = "missing", arg = "Devotion Aura" }
  local ret = { kind = "missing", arg = "Retribution Aura" }
  inCombat = false
  check(ns.CheckLive(dev) == true and ns.FormActive("Devotion Aura") == nil, "no stance bar, hidden buff, no timer: missing")
  forms = { { id = 10293, on = true }, { id = 10301, on = false } }
  check(ns.FormActive("Devotion Aura") == true, "Devotion Aura is on (stance bar)")
  check(ns.CheckLive(dev) == false, "@missing Devotion Aura: not missing while it's on")
  check(ns.HasBuff("Devotion Aura") == true, "@ifmissing sees it too")
  check(ns.CheckLive(ret) == true and ns.HasBuff("Retribution Aura") == false, "the aura that isn't on is missing")
  forms[1].on, forms[2].on = false, true
  check(ns.CheckLive(dev) == true and ns.CheckLive(ret) == false, "switch auras: the stance bar follows")
  forms = { { id = 999999, on = true } }
  C_Spell.GetSpellName = function(id) return id == 999999 and "Devotion Aura" or realName(id) end
  check(ns.CheckLive(dev) == false, "matched by name when the rank's ID is a different one")
  C_Spell.GetSpellName = function(id) return ({ [10293] = "Devotion Aura" })[id] or realName(id) end
  forms = { { id = 10293, on = false } }
  C_Spell.GetSpellName = realName
  check(ns.FormActive("Devotion Aura") == false, "matched by spell ID when the name isn't readable")
  check(ns.FormActive("Blessing of Might") == nil and ns.FormActive("Battle Shout") == nil, "spells not on the stance bar: not a form")
  -- before the pull: no reminder for an aura that's on
  forms = { { id = 10293, on = true } }
  check(ns.LiveOK({ live = { dev } }) == false, "an aura that's on isn't listed before the pull")
  GetShapeshiftFormInfo = function() error("secret value") end
  check(ns.FormActive("Devotion Aura") == nil, "the game hides the stance bar: no guess")
  GetNumShapeshiftForms, GetShapeshiftFormInfo = nil, nil
  C_Spell.GetSpellName = realName
  C_UnitAuras.GetAuraDataBySpellName = savedAuraFn
  inCombat = true
end
targetAuras["Rend"] = nil

-- helper popup shows the top 3
ns.UpdateHelperPopup()
local strip = {}
for i = 1, 3 do strip[i] = ns.helperPopup.icons[i].tex._texture end
check(strip[1] == "icon:Rend", "strip 1 = best pick: " .. tostring(strip[1]))
check(strip[2] ~= strip[1] and strip[2] ~= nil, "strip 2 = next best: " .. tostring(strip[2]))
print("priority strip: " .. table.concat(strip, ", "))
-- auto mode: the key's sequence while pressing, priority after a pause
SlashCmdList.TACTARA("helper auto")
check(ns.HelperUsesPriority(ns.compiled.main), "auto mode idles on the priority list")
click(frames.TactaraMainButton, true)
check(not ns.HelperUsesPriority(ns.compiled.main), "auto mode follows the key right after a press")
now = now + 4
check(ns.HelperUsesPriority(ns.compiled.main), "back to priority after a few seconds")
for k in pairs(usable) do usable[k] = nil end
inCombat = false; fire("PLAYER_REGEN_ENABLED")

---------------------------------------------------------------------------
-- 20) reading the build: weapons, then talents
---------------------------------------------------------------------------
SlashCmdList.TACTARA("use auto"); runTimers()
local items = { [16] = 1001 }
local EQUIP = { [1001] = "INVTYPE_2HWEAPON", [1002] = "INVTYPE_WEAPON", [1003] = "INVTYPE_SHIELD", [1004] = "INVTYPE_WEAPONMAINHAND" }
function GetInventoryItemID(_, slot) return items[slot] end
C_Item = { GetItemInfoInstant = function(id) return id, "Weapon", "x", EQUIP[id] end }
dualWield = false
function IsDualWielding() return dualWield end
known["Defensive Stance"] = true; known["Revenge"] = true
fire("PLAYER_EQUIPMENT_CHANGED")
check(ns.activeName == "Warrior - Arms" and ns.activeWhy == "your two-hander", "two-hander -> Arms: " .. tostring(ns.activeWhy))
items = { [16] = 1004, [17] = 1003 }
fire("PLAYER_EQUIPMENT_CHANGED")
check(ns.activeName == "Warrior - Protection" and ns.activeWhy == "your shield", "shield -> Protection: " .. tostring(ns.activeName))
items = { [16] = 1002, [17] = 1002 }; dualWield = true
fire("PLAYER_EQUIPMENT_CHANGED")
check(ns.activeName == "Warrior - Fury" and ns.activeWhy == "your dual wield", "dual wield -> Fury: " .. tostring(ns.activeName))

-- talents via C_Traits: three trees, points decide
local TREES = {
  [11] = { { "Improved Heroic Strike", 0 }, { "Deep Wounds", 0 }, { "Mortal Strike", 0 }, { "Tactical Mastery", 0 } },
  [12] = { { "Cruelty", 0 }, { "Improved Slam", 0 }, { "Death Wish", 0 }, { "Bloodthirst", 0 } },
  [13] = { { "Shield Specialization", 0 }, { "Last Stand", 0 }, { "Shield Slam", 0 }, { "Defiance", 0 } },
}
local nodeIndex = {}
local function setupTraits(trees, subTrees)
  local nid = 0
  nodeIndex = {}
  local treeNodes = {}
  for treeID, list in pairs(trees) do
    treeNodes[treeID] = {}
    for i, t in ipairs(list) do
      nid = nid + 1
      nodeIndex[nid] = { name = t[1], rank = t[2], tree = treeID, x = (treeID - 11) * 1000 + i * 10 }
      table.insert(treeNodes[treeID], nid)
    end
  end
  C_ClassTalents = { GetActiveConfigID = function() return 4545363 end }
  C_Traits = {
    GetConfigInfo = function() local ids = {}; for id in pairs(treeNodes) do ids[#ids + 1] = id end; table.sort(ids); return { treeIDs = ids } end,
    GetTreeNodes = function(treeID) return treeNodes[treeID] end,
    GetNodeInfo = function(_, nodeID)
      local n = nodeIndex[nodeID]
      return { ID = nodeID, ranksPurchased = n.rank, entryIDs = { nodeID }, posX = n.x,
        subTreeID = subTrees and (n.tree) or nil }
    end,
    GetEntryInfo = function(_, entryID) return { definitionID = entryID } end,
    GetDefinitionInfo = function(defID) return { overrideName = nodeIndex[defID].name } end,
  }
end
TREES[11][2][2] = 5; TREES[11][4][2] = 5         -- 10 points in Arms
TREES[13][1][2] = 3                             -- 3 in Protection
setupTraits(TREES)
fire("TRAIT_CONFIG_UPDATED")
check(ns.activeName == "Warrior - Arms" and ns.activeWhy == "10 talent points in Arms", "talents beat weapon: " .. tostring(ns.activeName) .. " / " .. tostring(ns.activeWhy))
-- single combined tree (all tabs in one), split by position
local merged = { [11] = {} }
for _, id in ipairs({ 11, 12, 13 }) do for _, t in ipairs(TREES[id]) do table.insert(merged[11], { t[1], t[2] }) end end
TREES[13][1][2] = 3; TREES[13][2][2] = 5; TREES[13][4][2] = 5
merged = { [11] = {} }
for _, id in ipairs({ 11, 12, 13 }) do for _, t in ipairs(TREES[id]) do table.insert(merged[11], { t[1], t[2] }) end end
setupTraits(merged)
for nid, n in pairs(nodeIndex) do n.x = nid * 10 end   -- 12 nodes left to right: Arms | Fury | Prot
fire("TRAIT_CONFIG_UPDATED")
check(ns.activeName == "Warrior - Protection", "one combined tree split into columns: " .. tostring(ns.activeName) .. " / " .. tostring(ns.activeWhy))
chat = {}
SlashCmdList.TACTARA("build")
local b = table.concat(chat, "\n")
check(b:find("weapon: dual") and b:find("Arms 10") and b:find("Protection 13") and b:find("Warrior %- Protection"), "/tac build summary: " .. b)
print("\n" .. b)
-- manual choice still wins
SlashCmdList.TACTARA("use fury"); runTimers()
check(ns.activeName == "Warrior - Fury", "manual choice beats auto-pick")
-- probe with the talent + gear APIs present
chat = {}
local okP2, eP2 = pcall(SlashCmdList.TACTARA, "probe")
local p2 = table.concat(chat, "\n")

check(okP2 and p2:find("talents %(Tactara reader%): 3 trees, 12 talents, Arms 10 %/ Fury 0 %/ Protection 13") and p2:find("talent layout: config 4545363, 1 trees, 12 nodes"), "probe with talents: " .. p2)
check(p2:find("weapon %(Tactara reader%): dual") and p2:find("main hand / off hand: INVTYPE_WEAPON, INVTYPE_WEAPON"), "probe gear")
-- talent probe: read only, report in a copy window
do
  local shownTitle, shownText
  local realShow = ns.ShowCopyText
  ns.ShowCopyText = function(title, text) shownTitle, shownText = title, text end
  local bought = false
  C_Traits.PurchaseRank = function() bought = true end
  C_Traits.CommitConfig = function() bought = true end
  C_Traits.CanPurchaseRank = function() return true end
  local okT, report = pcall(SlashCmdList.TACTARA, "probe talents")
  ns.ShowCopyText = realShow
  check(okT and shownTitle == "Tactara talent probe" and shownText, "talent probe opens a copy window")
  shownText = shownText or ""
  check(shownText:find("12 talents") and shownText:find("Shield Slam") and shownText:find("config 4545363"),
    "talent probe lists the talents: " .. shownText:sub(1, 200))
  check(shownText:find("functions there: [^\n]*C_Traits.PurchaseRank") and shownText:find("functions missing: [^\n]*C_Traits.GetConditionInfo"),
    "talent probe lists which talent functions exist")
  check(not bought, "talent probe never learns or commits anything")
  check(shownText:find("PlayerSpellsFrame: not there"), "talent probe reports the talent window")
  C_Traits.PurchaseRank, C_Traits.CommitConfig, C_Traits.CanPurchaseRank = nil, nil, nil
  -- the copy window itself builds with the frame stand-ins
  local okW, w = pcall(realShow, "title", "line 1\nline 2")
  check(okW and w and w:IsShown(), "copy window: " .. tostring(w))
end
-- talent API missing -> falls back cleanly
C_ClassTalents = nil
SlashCmdList.TACTARA("use auto"); runTimers()
check(ns.activeName == "Warrior - Fury", "no talent API: weapon decides (dual -> Fury), got " .. tostring(ns.activeName))

---------------------------------------------------------------------------
-- 21) interrupts + defensives
---------------------------------------------------------------------------
SlashCmdList.TACTARA("use arms"); runTimers()
known["Pummel"] = true; known["Shield Bash"] = true; known["Retaliation"] = true
fire("SPELLS_CHANGED")
for i, sp in ipairs({ "Pummel", "Shield Bash", "Retaliation" }) do
  local b = CreateFrame("CheckButton", "MultiBarBottomLeftButton" .. i); b.action = 24 + i
  actionSlots[24 + i] = { "spell", IDS[sp] }
end
evf._scripts.OnEvent(evf, "ACTIONBAR_SLOT_CHANGED")
inCombat = true; hasTarget = true; nameplates = 1
for k in pairs(usable) do usable[k] = nil end
for k in pairs(cooldowns) do cooldowns[k] = nil end
local casting, channel, castHidden = nil, nil, false
function UnitCastingInfo(u)
  if castHidden then error("secret value") end
  if u == "target" and casting then return casting.name, "", "", 0, 0, false, 1, casting.locked end
end
function UnitChannelInfo(u)
  if u == "target" and channel then return channel.name, "", "", 0, 0, false, channel.locked end
end
local playerHP, hpHidden = 100, false
function UnitHealth(u) if u == "player" then if hpHidden then error("secret value") end return playerHP end return 40 end
function UnitHealthMax(u) return 100 end
local utilFrame = ns.utilityFrame

-- interrupt
check(frames.TactaraInterruptButton._attrs.step1 == "/cast Pummel\n/cast Shield Bash", "interrupt key macro: " .. tostring(frames.TactaraInterruptButton._attrs.step1))
tick()
check(ns.lastUtility.interrupt == nil and ns.lastUtility.castState == "none", "no cast -> no interrupt")
casting = { name = "Fireball", locked = false }
utilFrame._scripts.OnEvent(utilFrame, "UNIT_SPELLCAST_START", "target")
check(ns.lastUtility.interrupt == "Pummel", "interruptible cast -> Pummel, got " .. tostring(ns.lastUtility.interrupt))
check(H.lit[_G.MultiBarBottomLeftButton1] == "interrupt", "red glow on Pummel's button")
check(H.glows[_G.MultiBarBottomLeftButton1].kind == "interrupt", "glow colored red")
check(ns.helperPopup.interrupt:IsShown() and ns.helperPopup.interrupt.tex._texture == "icon:Pummel", "popup interrupt slot shows Pummel")
usable["Pummel"] = { false, false }            -- wrong stance
tick()
check(ns.lastUtility.interrupt == "Shield Bash", "Pummel not usable in this stance -> Shield Bash")
cooldowns["Shield Bash"] = { isActive = true, isOnGCD = false }
tick()
check(ns.lastUtility.interrupt == nil and not ns.helperPopup.interrupt:IsShown(), "both unavailable -> nothing")
usable["Pummel"] = nil; cooldowns["Shield Bash"] = nil
casting = { name = "Shadow Bolt", locked = true }
tick()
check(ns.lastUtility.castState == "uninterruptible" and ns.lastUtility.interrupt == nil, "uninterruptible cast ignored")
casting = nil; channel = { name = "Drain Life", locked = false }
tick()
check(ns.lastUtility.interrupt == "Pummel", "channel can be interrupted")
castHidden = true
tick()
check(ns.lastUtility.castState == "unknown" and ns.lastUtility.interrupt == nil, "hidden cast info -> no guess")
castHidden = false
SlashCmdList.TACTARA("interrupts off")
check(ns.lastUtility.interrupt == nil, "/tac interrupts off")
SlashCmdList.TACTARA("interrupts on")
channel = nil

-- defensive
playerHP = 40; nameplates = 3
tick()
check(ns.lastUtility.defensive == "Retaliation", "40% health, 3 enemies -> Retaliation, got " .. tostring(ns.lastUtility.defensive))
check(H.lit[_G.MultiBarBottomLeftButton3] == "defensive" and H.glows[_G.MultiBarBottomLeftButton3].kind == "defensive", "orange glow on Retaliation")
check(ns.helperPopup.defensive:IsShown(), "popup defensive slot shown")
nameplates = 1
tick()
check(ns.lastUtility.defensive == nil, "1 enemy -> Retaliation's check fails")
nameplates = 3; playerHP = 90
tick()
check(ns.lastUtility.defensive == nil, "healthy -> no defensive")
playerHP = 40; hpHidden = true
tick()
check(ns.lastUtility.defensive == nil, "health hidden -> no guess")
hpHidden = false
inCombat = false
tick()
check(ns.lastUtility.defensive == nil, "out of combat -> no defensive")
inCombat = true
SlashCmdList.TACTARA("defensives off")
check(ns.lastUtility.defensive == nil, "/tac defensives off")
SlashCmdList.TACTARA("defensives on")

-- Health the game hides, shown by the game (0.19.4). WoW Forever doesn't let
-- addons read your health, but Tactara can hand the game a curve ("show below
-- 50%") and the game sets the icon's alpha from your health. Here stubs play
-- the game: UnitHealthPercent runs the curve on the hidden health and hands
-- back a value Tactara can't compare or do sums with.
local function GameCurve()
  local c = { points = {} }
  function c:SetType(t) self.kind = t end
  function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
  function c:Evaluate(x)
    local v = self.points[1] and self.points[1][2]
    for _, p in ipairs(self.points) do if x >= p[1] then v = p[2] end end
    return v
  end
  return c
end
local SEALED = { __lt = function() error("compared a hidden value") end, __le = function() error("compared a hidden value") end,
  __add = function() error("did sums with a hidden value") end, __concat = function() error("joined a hidden value") end }
local function GameHealthPercent(_, _, curve)
  return setmetatable({ alpha = curve:Evaluate(playerHP / 100) }, SEALED)
end
local function AlphaOf(frame) return type(frame._alpha) == "table" and frame._alpha.alpha or frame._alpha end
do
  local saved = { C_CurveUtil, UnitHealthPercent, Enum.LuaCurveType }
  C_CurveUtil = { CreateCurve = GameCurve }
  Enum.LuaCurveType = { Linear = 0, Step = 1 }
  UnitHealthPercent = GameHealthPercent
  local pop = ns.helperPopup
  hpHidden = true; playerHP = 40; nameplates = 3
  tick()
  local g = ns.lastUtility.defensiveGated or {}
  check(ns.lastUtility.defensive == nil and #g == 1 and g[1].spell == "Retaliation" and g[1].gate.pct == 50
    and not g[1].gate.above, "health hidden: Retaliation handed to the game, to show below 50%")
  local layer = pop.defLayers and pop.defLayers[1]
  check(layer and layer:IsShown() and layer.tex._texture == "icon:Retaliation" and AlphaOf(layer) == 1,
    "40%: the game shows it, got alpha " .. tostring(layer and AlphaOf(layer)))
  check(type(layer._alpha) == "table", "the game's value goes straight to the icon (Tactara never reads it)")
  check(not pop.defensive:IsShown(), "the plain slot stays empty: Tactara can't tell")
  check(H.lit[_G.MultiBarBottomLeftButton3] ~= "defensive", "no bar glow: Tactara doesn't know whether it shows")
  playerHP = 90; tick()
  check(layer:IsShown() and AlphaOf(layer) == 0, "90%: the game hides it")
  nameplates = 1; tick()
  check(#(ns.lastUtility.defensiveGated or {}) == 0 and not layer:IsShown(), "1 enemy: its other check fails, nothing handed over")
  nameplates = 3
  -- two defensives, each with its own line; the first in the list sits on top
  inCombat = false; known["Shield Wall"] = true; fire("SPELLS_CHANGED"); runTimers(); inCombat = true   -- rebuilt out of combat
  playerHP = 15; tick()
  g = ns.lastUtility.defensiveGated or {}
  check(#g == 2 and g[1].spell == "Shield Wall" and g[1].gate.pct == 20 and g[2].spell == "Retaliation",
    "two handed over, in list order: " .. tostring(g[1] and g[1].spell) .. ", " .. tostring(g[2] and g[2].spell))
  local l1, l2 = pop.defLayers[1], pop.defLayers[2]
  check(l1 and l2 and AlphaOf(l1) == 1 and AlphaOf(l2) == 1 and l1:GetFrameLevel() > l2:GetFrameLevel(),
    "15%: both show, Shield Wall on top")
  playerHP = 30; tick()
  check(AlphaOf(l1) == 0 and AlphaOf(l2) == 1, "30%: the game hides Shield Wall, Retaliation shows")
  inCombat = false; known["Shield Wall"] = nil; fire("SPELLS_CHANGED"); runTimers(); inCombat = true
  playerHP = 40; tick()
  check(not pop.defLayers[2]:IsShown(), "an icon that's no longer needed goes away")
  -- the defensive sound only plays for a defensive Tactara can see
  local played = 0
  PlaySound = function() played = played + 1; return true end
  TactaraCharDB.defensiveSound = "ready"
  ns.ResetUtilitySounds()
  playerHP = 40; tick(); playerHP = 90; tick(); playerHP = 40; tick()
  check(played == 0, "no sound for a defensive only the game can show")
  TactaraCharDB.defensiveSound = "off"; PlaySound = nil
  -- the game can't do it (no curves): no guess, as before
  C_CurveUtil = nil; tick()
  check(ns.lastUtility.defensive == nil and #(ns.lastUtility.defensiveGated or {}) == 0
    and not pop.defLayers[1]:IsShown(), "no curves: nothing shown")
  -- if the game ever shows your health again: the plain slot, glow and all
  C_CurveUtil = { CreateCurve = GameCurve }; hpHidden = false; playerHP = 40; tick()
  check(ns.lastUtility.defensive == "Retaliation" and #(ns.lastUtility.defensiveGated or {}) == 0
    and pop.defensive:IsShown() and not pop.defLayers[1]:IsShown()
    and H.lit[_G.MultiBarBottomLeftButton3] == "defensive", "health readable: the plain slot and the glow, as before")
  playerHP = 90; tick()   -- as the tests after this expect: 90%, 3 enemies
  C_CurveUtil, UnitHealthPercent, Enum.LuaCurveType = saved[1], saved[2], saved[3]
end

-- Reckless Swings and other "@health above" lines in the [priority] list:
-- when one ranks above the helper's pick, the game shows it over the big icon.
do
  local saved = { C_CurveUtil, UnitHealthPercent, Enum.LuaCurveType, ns.HelperComp, TactaraCharDB.helperMode }
  C_CurveUtil = { CreateCurve = GameCurve }
  Enum.LuaCurveType = { Linear = 0, Step = 1 }
  UnitHealthPercent = GameHealthPercent
  local env = { isKnown = function() return true end, hasBuff = function() return false end }
  local comp = ns.Compile(ns.Parse("name: t\n[priority]\n/cast Mortal Strike\n/cast Reckless Swings @health above 60\n/cast Slam"),
    "main", env)
  ns.HelperComp = function() return comp end
  TactaraCharDB.helperMode = "priority"
  hpHidden = true; playerHP = 80; inCombat = true; hasTarget = true
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  local cands, gated = ns.PriorityCandidates(comp, 3)
  check(cands[1] == "Mortal Strike" and #gated == 0, "Mortal Strike ready: nothing goes over it")
  cooldowns["Mortal Strike"] = { isActive = true, isOnGCD = false }
  cands, gated = ns.PriorityCandidates(comp, 3)
  check(cands[1] == "Slam" and #gated == 1 and gated[1].spell == "Reckless Swings" and gated[1].gate.above
    and gated[1].gate.pct == 60, "Mortal Strike on cooldown: Slam, with Reckless Swings handed to the game (above 60%)")
  ns.UpdateHelperPopup()
  local pop = ns.helperPopup
  local over = pop.nowLayers and pop.nowLayers[1]
  check(pop.icons[1].tex._texture == "icon:Slam" and over and over:IsShown() and over.tex._texture == "icon:Reckless Swings"
    and AlphaOf(over) == 1 and over:GetFrameLevel() > pop.icons[1]:GetFrameLevel(), "80%: Reckless Swings shows over Slam")
  playerHP = 40; ns.UpdateHelperPopup()
  check(AlphaOf(over) == 0, "40%: the game hides it, Slam shows")
  check(ns.HelperPick() == "Slam", "the bar glow stays on Slam (Tactara can't tell which shows)")
  cooldowns["Mortal Strike"] = nil; ns.UpdateHelperPopup()
  check(pop.icons[1].tex._texture == "icon:Mortal Strike" and not over:IsShown(), "Mortal Strike back: nothing over it")
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  hpHidden = false; playerHP = 90
  C_CurveUtil, UnitHealthPercent, Enum.LuaCurveType, ns.HelperComp, TactaraCharDB.helperMode =
    saved[1], saved[2], saved[3], saved[4], saved[5]
  ns.UpdateHelperPopup()
end

-- a sound when the interrupt or defensive slot lights up (off unless picked)
do
  local played = {}
  PlaySound = function(id, channel) played[#played + 1] = id .. ":" .. tostring(channel); return true end
  SOUNDKIT = { RAID_WARNING = 8959, READY_CHECK = 8960 }
  local function count() local n = #played; played = {}; return n end
  check(TactaraCharDB.interruptSound == "off" and TactaraCharDB.defensiveSound == "off", "sounds start off")
  casting, channel = nil, nil
  playerHP = 90; tick()
  casting = { name = "Fireball", locked = false }; playerHP = 40; tick()
  check(ns.lastUtility.interrupt == "Pummel" and ns.lastUtility.defensive == "Retaliation" and count() == 0, "no sound while off")
  casting = nil; playerHP = 90; tick()

  SlashCmdList.TACTARA("sound interrupt raid")
  check(TactaraCharDB.interruptSound == "raid" and played[1] == "8959:Master", "/tac sound interrupt raid plays it once: " .. tostring(played[1]))
  count()
  now = now + 5
  casting = { name = "Fireball", locked = false }; tick()
  check(played[1] == "8959:Master" and count() == 1, "interrupt lights up: raid warning on the master channel")
  tick(); tick()
  check(count() == 0, "still lit: no more sounds")
  casting = nil; tick()
  casting = { name = "Frostbolt", locked = false }; tick()
  check(count() == 0, "a new cast within 1.5 seconds: quiet")
  casting = nil; tick()
  now = now + 2
  casting = { name = "Frostbolt", locked = false }; tick()
  check(count() == 1, "the next cast after that: a sound")
  casting = nil
  SlashCmdList.TACTARA("interrupts off")
  now = now + 2
  casting = { name = "Fireball", locked = false }; tick()
  check(count() == 0, "interrupt suggestions off: no sound")
  SlashCmdList.TACTARA("interrupts on")
  casting = nil; tick(); count()

  SlashCmdList.TACTARA("sound defensive ready")
  count()
  playerHP = 40; tick()
  check(played[1] == "8960:Master" and count() == 1, "defensive lights up: ready check")
  playerHP = 90; tick(); playerHP = 40; tick()
  check(count() == 0, "health bobbing: once per 10 seconds")
  playerHP = 90; tick()
  now = now + 11
  playerHP = 40; tick()
  check(count() == 1, "after 10 seconds: again")
  playerHP = 90; tick()

  SOUNDKIT = nil
  now = now + 11
  playerHP = 40; tick()
  check(played[1] == "8960:Master", "no SOUNDKIT table: the sound's number")
  playerHP = 90; tick(); count()
  SlashCmdList.TACTARA("sound test"); runTimers()
  check(#played == 2 and played[1] == "8959:Master" and played[2] == "8960:Master", "/tac sound test plays both: " .. table.concat(played, ","))
  count()
  SlashCmdList.TACTARA("sound interrupt nosuch")
  check(TactaraCharDB.interruptSound == "raid" and table.concat(chat, " "):find("No sound called"), "unknown sound name")
  SlashCmdList.TACTARA("sound interrupt off")
  SlashCmdList.TACTARA("sound defensive")
  check(TactaraCharDB.interruptSound == "off" and TactaraCharDB.defensiveSound == "off", "off, and a toggle")
  SlashCmdList.TACTARA("sound defensive")
  check(TactaraCharDB.defensiveSound == ns.SOUND_DEFAULTS.defensive, "toggled back on to the default")
  SlashCmdList.TACTARA("sound")
  check(table.concat(chat, " "):find("Sounds: interrupt off, defensive Alarm clock"), "/tac sound says what's set")
  PlaySound = function() error("no sound") end
  now = now + 11
  playerHP = 40
  check(pcall(tick), "a sound that errors doesn't break the helper")
  PlaySound = nil
  playerHP = 90; tick()
  check(pcall(tick), "no PlaySound at all: fine")
  TactaraCharDB.defensiveSound = "off"
  ns.ResetUtilitySounds()
  casting = nil; playerHP = 40; nameplates = 3
  tick()
end

-- interrupt key press doesn't move the rotation
local idxBefore2 = H.idx
local cast = click(frames.TactaraInterruptButton, true)
check(cast == "/cast Pummel\n/cast Shield Bash", "interrupt key casts its macro")
check(H.idx == idxBefore2 and ns.lastClicked ~= frames.TactaraInterruptButton, "interrupt key doesn't touch the sequence")
inCombat = true
SlashCmdList.TACTARA("bind interrupt")
check(frames.TactaraKeyCapture == nil or not frames.TactaraKeyCapture:IsShown(), "can't set keys in combat")
inCombat = false
SlashCmdList.TACTARA("bind interrupt")
frames.TactaraKeyCapture._scripts.OnKeyDown(frames.TactaraKeyCapture, "Q")
inCombat = true
check(overrides["Q"] == "TactaraInterruptButton", "/tac bind interrupt")

-- two displays, shown/hidden separately
SlashCmdList.TACTARA("hide helper")
check(not ns.helperPopup:IsShown() and ns.display:IsShown(), "hide helper keeps the key bar")
SlashCmdList.TACTARA("hide key")
check(not ns.display:IsShown(), "hide key")
SlashCmdList.TACTARA("show")
check(ns.helperPopup:IsShown() and ns.display:IsShown(), "show brings both back")

-- between fights: show / see-through / hide
do
  local wasCombat, wasTarget, wasLocked = inCombat, hasTarget, TactaraCharDB.locked
  TactaraCharDB.locked = true
  check(TactaraCharDB.helperIdle == "fade" and TactaraCharDB.keyIdle == "show" and TactaraCharDB.fadeAlpha == 0.45,
    "defaults: helper see-through, key bar normal, 45%")
  inCombat, hasTarget = false, false
  ns.HelperRefresh()
  check(ns.helperPopup:IsShown() and ns.helperPopup:GetAlpha() == 0.45, "helper see-through between fights")
  check(ns.display:IsShown() and ns.display:GetAlpha() == 1, "key bar normal between fights")
  SlashCmdList.TACTARA("fade key hide")
  check(TactaraCharDB.keyIdle == "hide" and not ns.display:IsShown(), "/tac fade key hide")
  SlashCmdList.TACTARA("fade 30")
  check(TactaraCharDB.fadeAlpha == 0.3 and ns.helperPopup:GetAlpha() == 0.3, "/tac fade 30")
  SlashCmdList.TACTARA("fade 5")
  check(TactaraCharDB.fadeAlpha == 0.1, "see-through can't go below 10%")
  hasTarget = true
  ns.HelperRefresh()
  check(ns.display:IsShown() and ns.display:GetAlpha() == 1 and ns.helperPopup:GetAlpha() == 1, "targeting an enemy brings both back")
  hasTarget = false; inCombat = true
  ns.HelperRefresh()
  check(ns.display:IsShown() and ns.helperPopup:GetAlpha() == 1, "in combat: both full")
  inCombat = false
  TactaraCharDB.locked = false
  ns.HelperRefresh()
  check(ns.display:IsShown() and ns.display:GetAlpha() == 0.1, "unlocked: hidden key bar shows see-through so you can move it")
  TactaraCharDB.locked = true
  SlashCmdList.TACTARA("fade show")
  ns.HelperRefresh()
  check(TactaraCharDB.helperIdle == "show" and ns.helperPopup:GetAlpha() == 1 and ns.display:IsShown(), "/tac fade show sets both")
  SlashCmdList.TACTARA("fade helper fade"); SlashCmdList.TACTARA("fade 45")
  check(TactaraCharDB.helperIdle == "fade" and TactaraCharDB.keyIdle == "show" and TactaraCharDB.fadeAlpha == 0.45, "back to defaults")
  inCombat, hasTarget, TactaraCharDB.locked = wasCombat, wasTarget, wasLocked
  ns.HelperRefresh()
end

-- how many icons each display shows: 1-10 or all
do
  local function ShownKey()
    local c = 0
    for i, t in ipairs(ns.display.icons) do if t:IsShown() then c = i end end
    return c
  end
  local function ShownHelper()
    local c = 0
    for i, h in ipairs(ns.helperPopup.icons) do if h:IsShown() then c = i end end
    return c
  end
  check(TactaraCharDB.keyIcons == 3 and TactaraCharDB.helperIcons == 3, "default: 3 icons each")
  ns.HelperRefresh()
  check(ShownKey() == 3, "key bar shows 3 (" .. ShownKey() .. ")")
  SlashCmdList.TACTARA("icons key 1")
  check(TactaraCharDB.keyIcons == 1 and ShownKey() == 1 and not ns.display.icons[2]:IsShown(), "key bar down to 1 icon")
  SlashCmdList.TACTARA("icons key 7")
  local q7 = ns.KeyQueue(7)
  check(#q7 == 7 and ShownKey() == 7, "key bar shows 7 (" .. ShownKey() .. ")")
  local same = true
  for i = 1, 7 do if ns.display.icons[i]._texture ~= "icon:" .. q7[i] then same = false end end
  check(same, "the 7 icons are the key's next 7 presses")
  SlashCmdList.TACTARA("icons key all")
  local comp = ns.CompiledFor(ns.mainButton)
  local whole = ns.KeyQueue(ns.MAX_ICONS, true)
  local pullN = (comp.pull and not inCombat) and 1 or 0
  local loopLen = #comp.steps - (comp.loopStart or 1) + 1
  check(TactaraCharDB.keyIcons == 0 and #whole >= loopLen and #whole <= #comp.steps + pullN,
    ("whole rotation: %d icons for %d steps (loop %d)"):format(#whole, #comp.steps, loopLen))
  check(ShownKey() == #whole, "key bar shows the whole rotation (" .. ShownKey() .. ")")
  check(#ns.KeyQueue(5) == 5, "a number still repeats the loop when it's short")
  SlashCmdList.TACTARA("icons helper 5")
  local hq = ns.HelperQueue(5, true, "priority")
  check(TactaraCharDB.helperIcons == 5 and ShownHelper() == #hq and #hq <= 5, "helper shows up to 5 (" .. ShownHelper() .. ")")
  check(ns.helperPopup.slots == 5, "helper keeps room for 5")
  SlashCmdList.TACTARA("icons helper all")
  local every = ns.HelperQueue(ns.MAX_ICONS, true, "priority", true)
  check(ShownHelper() == #every and ns.helperPopup.slots == math.max(#every, 1), "helper shows everything usable (" .. #every .. ")")
  SlashCmdList.TACTARA("icons helper 11")
  check(TactaraCharDB.helperIcons == 0, "11 isn't allowed")
  SlashCmdList.TACTARA("icons 3")
  check(TactaraCharDB.keyIcons == 3 and TactaraCharDB.helperIcons == 3 and ShownKey() == 3 and ns.helperPopup.slots == 3, "/tac icons 3 sets both back")
  -- a one-step loop with all doesn't run forever
  local fake = { steps = { { icon = "Heroic Strike", spells = { "Heroic Strike" } } }, loopStart = 1 }
  local realComp = ns.CompiledFor
  ns.CompiledFor = function() return fake end
  check(#ns.KeyQueue(ns.MAX_ICONS, true) == 1 + ((not inCombat and fake.pull) and 1 or 0), "one-step rotation, all = 1 icon")
  check(#ns.KeyQueue(4) == 4, "one-step rotation, 4 = the same step 4 times")
  ns.CompiledFor = realComp
end

-- probe has the new lines
chat = {}
SlashCmdList.TACTARA("probe")
local p3 = table.concat(chat, "\n")
check(p3:find("YOUR health / max: 40, 100") and p3:find("Tactara reads target cast as: none"), "probe health + cast lines")
inCombat = false

-- helper icons: cooldown sweep and tints (red range, blue power, grey unusable)
do
  local inRange = {}
  C_Spell.IsSpellInRange = function(spell, unit)
    local v = inRange[spell]
    if v == "hidden" then error("secret value") end
    return v
  end
  hasTarget = true
  -- cooldowns
  cooldowns["Mortal Strike"] = { isActive = true, isOnGCD = false, startTime = now - 2, duration = 6 }
  local st, du = ns.IconCooldown("Mortal Strike")
  check(st == now - 2 and du == 6, "cooldown sweep reads the cooldown")
  cooldowns["Mortal Strike"] = { isActive = true, isOnGCD = true, startTime = now, duration = 1.5 }
  st, du = ns.IconCooldown("Mortal Strike")
  check(st == 0 and du == 0, "no sweep for the global cooldown")
  cooldowns["Mortal Strike"] = "hidden"
  check(ns.IconCooldown("Mortal Strike") == nil, "hidden cooldown -> no sweep")
  cooldowns["Mortal Strike"] = nil
  -- tints
  check(ns.IconTint("Heroic Strike") == "none", "ready + in range -> plain")
  usable["Heroic Strike"] = { false, true }
  check(ns.IconTint("Heroic Strike") == "power", "short on rage -> blue")
  usable["Heroic Strike"] = { false, false }
  check(ns.IconTint("Heroic Strike") == "unusable", "can't be used -> grey")
  usable["Heroic Strike"] = nil
  inRange["Heroic Strike"] = false
  check(ns.IconTint("Heroic Strike") == "range", "out of range -> red")
  inRange["Heroic Strike"] = "hidden"
  check(ns.IconTint("Heroic Strike") == "none", "hidden range -> plain")
  usable["Heroic Strike"] = "hidden"
  check(ns.IconTint("Heroic Strike") == "none", "hidden usable -> plain")
  usable["Heroic Strike"] = nil
  inRange["Heroic Strike"] = false
  TactaraCharDB.helperTint = false
  check(ns.IconTint("Heroic Strike") == "none", "tints can be turned off")
  TactaraCharDB.helperTint = true
  -- on the popup
  local holder = { tex = CreateFrame("Frame"), key = CreateFrame("Frame"), cd = CreateFrame("Cooldown") }
  local cdSet
  holder.cd.SetCooldown = function(_, a, b) cdSet = { a, b } end
  cooldowns["Heroic Strike"] = { isActive = true, isOnGCD = false, startTime = now - 1, duration = 4 }
  ns.UpdateIconState(holder, "Heroic Strike")
  check(holder.tint == "range" and cdSet and cdSet[2] == 4, "popup icon gets the tint and the sweep")
  TactaraCharDB.helperCooldowns = false
  cdSet = nil
  ns.UpdateIconState(holder, "Heroic Strike")
  check(holder.cdDur == 0, "sweep can be turned off")
  TactaraCharDB.helperCooldowns = true
  cooldowns["Heroic Strike"], inRange["Heroic Strike"] = nil, nil
  C_Spell.IsSpellInRange = nil
  hasTarget = false
  local okR = pcall(ns.HelperRefresh)
  check(okR, "helper refresh with the new icon states")
end

-- new live checks: @creature, @nopet, @combo
do
  local creature = "Undead"
  UnitCreatureType = function() return creature end
  hasTarget = true
  check(ns.CheckLive({ kind = "creature", arg = "Undead, Demon" }) == true, "@creature matches Undead")
  creature = "Humanoid"
  check(ns.CheckLive({ kind = "creature", arg = "Undead, Demon" }) == false, "@creature skips Humanoid")
  UnitCreatureType = function() error("secret value") end
  check(ns.CheckLive({ kind = "creature", arg = "Undead" }) == nil, "@creature unknown when hidden")
  local realExists = UnitExists
  local petUp = false
  UnitExists = function(u) if u == "pet" then return petUp end return realExists(u) end
  check(ns.CheckLive({ kind = "nopet", arg = "" }) == true, "@nopet with no pet")
  petUp = true
  check(ns.CheckLive({ kind = "nopet", arg = "" }) == false, "@nopet with a pet")
  UnitExists = realExists
  -- combo points: hidden by the game -> counted from builders, reset by finishers
  GetComboPoints = function() error("secret value") end
  inCombat = false
  ns.trackerFrame._scripts.OnEvent(ns.trackerFrame, "PLAYER_REGEN_ENABLED")
  ns.TrackCast("Sinister Strike"); ns.TrackCast("Sinister Strike"); ns.TrackCast("Mutilate")
  check(ns.ComboPoints() == 4, "combo count from builders (" .. tostring(ns.ComboPoints()) .. ")")
  check(ns.CheckLive({ kind = "combo", arg = "4" }) == true and ns.CheckLive({ kind = "combo", arg = "5" }) == false, "@combo uses the count")
  ns.TrackCast("Mutilate"); ns.TrackCast("Mutilate")
  check(ns.ComboPoints() == 5, "combo count caps at 5")
  ns.TrackCast("Eviscerate")
  check(ns.ComboPoints() == 0, "finisher resets the count")
  GetComboPoints = function() return 3 end
  check(ns.ComboPoints() == 3, "game's combo points win when shown")
  GetComboPoints = nil
  hasTarget = false
  -- parser: @nopet needs no value, [@player] is still a macro target
  local r = ns.Parse("name: t\n[priority]\n/cast Call Pet @nopet\n/cast [@player] Flash Heal @health 40\n/cast Exorcism @creature Undead, Demon")
  check(#r.warnings == 0, "new annotations parse: " .. table.concat(r.warnings, "; "))
  check(r.sections.priority[1].conds[1].kind == "nopet", "@nopet parsed")
  check(r.sections.priority[2].cmd == "/cast [@player] Flash Heal", "[@player] kept in the command")
end

-- @health above N, and the Warrior talents Spearing Strike / Reckless Swings
do
  playerHP = 80
  check(ns.CheckLive({ kind = "health", arg = "above 60" }) == true, "@health above 60 at 80%")
  check(ns.CheckLive({ kind = "health", arg = "> 60" }) == true, "@health > 60 at 80%")
  check(ns.CheckLive({ kind = "health", arg = "35" }) == false, "@health 35 still means below")
  playerHP = 60
  check(ns.CheckLive({ kind = "health", arg = "above 60" }) == true, "@health above 60 at exactly 60%")
  playerHP = 45
  check(ns.CheckLive({ kind = "health", arg = "above 60" }) == false, "@health above 60 at 45%")
  hpHidden = true
  check(ns.CheckLive({ kind = "health", arg = "above 60" }) == nil, "@health above: unknown when hidden")
  hpHidden = false; playerHP = 100
  local r = ns.Parse("name: t\n[priority]\n/cast Reckless Swings @health above 60")
  check(#r.warnings == 0 and r.sections.priority[1].conds[1].arg == "above 60", "@health above parses")
  local env = { isKnown = function() return true end, hasBuff = function() return false end }
  local function find(list, spell)
    for i, e in ipairs(list) do if e.spell == spell then return i, e end end
  end
  local function keyText(c)
    local t = {}
    for _, st in ipairs(c.steps) do t[#t + 1] = st.text end
    return table.concat(t, "\n")
  end
  for _, name in ipairs({ "Warrior - Arms", "Warrior - Fury", "Warrior - Protection" }) do
    local c = ns.Compile(ns.Parse(ns.GetRotationText(name)), "main", env)
    local i, e = find(c.priority, "Reckless Swings")
    check(i and #e.live == 1 and e.live[1].kind == "health" and e.live[1].arg == "above 60",
      name .. ": Reckless Swings only above 60% health")
    check(not keyText(c):find("Reckless Swings", 1, true), name .. ": Reckless Swings stays out of the key")
  end
  local arms = ns.Compile(ns.Parse(ns.GetRotationText("Warrior - Arms")), "main", env)
  local si, se = find(arms.priority, "Spearing Strike")
  local mi = find(arms.priority, "Mortal Strike")
  check(si and mi and si < mi and #se.live == 0,
    "Arms: Spearing Strike above Mortal Strike on any target (it gives Rage since December 15)")
  local function without(...)
    local no = {}
    for _, sp in ipairs({ ... }) do no[sp] = true end
    return { isKnown = function(sp) return not no[sp] end, hasBuff = function() return false end }
  end
  check(keyText(arms):find("Spearing Strike", 1, true), "Arms: the key uses Spearing Strike")
  -- Icy Veins' updates of December 16-20 (0.21.1)
  local function order(c, list, what)
    local last = 0
    for _, s in ipairs(list) do
      local i = find(c.priority, s)
      check(i and i > last, what .. ": " .. s .. " in order (" .. table.concat(list, ", ") .. ")")
      last = i or last
    end
  end
  order(arms, { "Rend", "Spearing Strike", "Overpower", "Mortal Strike", "Execute", "Slam", "Reckless Swings", "Heroic Strike" }, "Arms")
  local prot = ns.Compile(ns.Parse(ns.GetRotationText("Warrior - Protection")), "main", env)
  order(prot, { "Shield Block", "Revenge", "Shield Slam", "Reckless Swings", "Rend", "Sunder Armor", "Heroic Strike" }, "Protection")
  check(not find(prot.defensives, "Shield Block"), "Protection: Shield Block is in the priority list, not a defensive")
  local destro = ns.Compile(ns.Parse(ns.GetRotationText("Warlock - Destruction")), "main", env)
  order(destro, { "Amplify Curse", "Bane of Agony", "Immolate", "Corruption", "Conflagrate", "Shadowburn", "Incinerate", "Life Tap" }, "Destruction")
  check(keyText(destro):find("Shadowburn", 1, true), "Destruction: the key uses Shadowburn with Shadow and Flame")
  local noSaF = ns.Compile(ns.Parse(ns.GetRotationText("Warlock - Destruction")), "main", without("Shadow and Flame"))
  check(not find(noSaF.priority, "Shadowburn") and not keyText(noSaF):find("Shadowburn", 1, true),
    "Destruction: no Shadowburn before Shadow and Flame (it would use a Soul Shard)")
  local function combo(c, spell)
    for _, e in ipairs(c.priority) do
      if e.spell == spell then
        for _, l in ipairs(e.live) do if l.kind == "combo" then return tonumber(l.arg) end end
      end
    end
  end
  local catPD = ns.Compile(ns.Parse(ns.GetRotationText("Druid - Feral (Cat)")), "main", env)
  check(combo(catPD, "Ferocious Bite") == 4 and not find(catPD.priority, "Rip") and find(catPD.priority, "Rake") < find(catPD.priority, "Ferocious Bite"),
    "Cat with Predatory Discipline: Rake, then Ferocious Bite at 4, no Rip")
  local cat = ns.Compile(ns.Parse(ns.GetRotationText("Druid - Feral (Cat)")), "main", without("Predatory Discipline"))
  check(combo(cat, "Rip") == 4 and find(cat.priority, "Rake") < find(cat.priority, "Rip") and find(cat.priority, "Rip") < find(cat.priority, "Ferocious Bite")
    and combo(cat, "Ferocious Bite") == 5, "Cat without Predatory Discipline: Rake, Rip at 4, Ferocious Bite only at 5")
  -- Elemental: Lightning Mastery on cooldown; Chain Lightning on one target
  -- only between Lightning Masteries, and never as a buff reminder
  local ele = ns.Compile(ns.Parse(ns.GetRotationText("Shaman - Elemental")), "main", env)
  local cl
  for _, e in ipairs(ele.priority) do
    if e.spell == "Chain Lightning" then cl = e end      -- the last one: single target
  end
  check(find(ele.priority, "Lightning Mastery") and keyText(ele):find("Lightning Mastery", 1, true)
    and not keyText(ele):find("Lava Burst", 1, true) and not find(ele.priority, "Lava Burst"),
    "Elemental: Lightning Mastery in the key and the helper, no Lava Burst")
  local kinds = {}
  for _, c in ipairs(cl.live) do kinds[c.kind] = c.arg end
  check(kinds.missing == "Lightning Mastery" and kinds.enemies, "Elemental: single-target Chain Lightning waits for Lightning Mastery to end")
  check(ns.BuffDuration("Lightning Mastery") == 15, "Lightning Mastery is timed at 15 seconds")
  -- Fire: Frostfire Bolt fills in the Frostfire build (it has Ice Lance), Fireball otherwise
  local ff = ns.Compile(ns.Parse(ns.GetRotationText("Mage - Fire")), "main", env)
  local fb = ns.Compile(ns.Parse(ns.GetRotationText("Mage - Fire")), "main", without("Ice Lance"))
  check(find(ff.priority, "Frostfire Bolt") < find(ff.priority, "Fireball"), "Fire with Ice Lance: Frostfire Bolt fills")
  check(not find(fb.priority, "Frostfire Bolt") and find(fb.priority, "Fireball"), "Fire without Ice Lance: Fireball fills")
  -- Survival: Rapid Fire and Summon Hawk, then Mongoose Bite before Strider Kick
  local sv = ns.Compile(ns.Parse(ns.GetRotationText("Hunter - Survival")), "main", env)
  check(find(sv.priority, "Rapid Fire") < find(sv.priority, "Mongoose Bite") and find(sv.priority, "Summon Hawk") < find(sv.priority, "Mongoose Bite")
    and find(sv.priority, "Mongoose Bite") < find(sv.priority, "Strider Kick"), "Survival: Rapid Fire, Summon Hawk, Mongoose Bite, Strider Kick")
  check(keyText(sv):find("Rapid Fire", 1, true) and keyText(sv):find("Summon Hawk", 1, true), "Survival: the key uses Rapid Fire and Summon Hawk")
  -- Enhancement: Flame Shock first at 60, after Stormstrike while leveling
  local function enhAt(level)
    return ns.Compile(ns.Parse(ns.GetRotationText("Shaman - Enhancement")), "main",
      { isKnown = env.isKnown, hasBuff = env.hasBuff, level = level }).priority
  end
  check(find(enhAt(60), "Flame Shock") < find(enhAt(60), "Stormstrike"), "Enhancement at 60: Flame Shock before Stormstrike")
  check(find(enhAt(45), "Flame Shock") > find(enhAt(45), "Stormstrike"), "Enhancement at 45: Flame Shock after Stormstrike")
  -- Protection Paladin: Consecration on one target only when nothing else is ready
  local pp = ns.Compile(ns.Parse(ns.GetRotationText("Paladin - Protection")), "main", env)
  check(pp.priority[#pp.priority].spell == "Consecration" and #pp.priority[#pp.priority].live == 0, "Protection Paladin: Consecration fills last")
  -- Hunter: Volley (30-second cooldown) right after Multi-Shot on groups
  for _, name in ipairs({ "Hunter - Beast Mastery", "Hunter - Marksmanship" }) do
    local h = ns.Compile(ns.Parse(ns.GetRotationText(name)), "main", env)
    check(find(h.priority, "Volley") == find(h.priority, "Multi-Shot") + 1 and find(h.priority, "Volley") < find(h.priority, "Arcane Shot"),
      name .. ": Volley before the single-target shots on groups")
  end
  -- Enhancement: Water Shield replaces Lightning Shield once you have it
  local hasWS = false
  local enhEnv = { isKnown = function(sp) return sp ~= "Water Shield" or hasWS end, hasBuff = function() return false end }
  local enh = ns.Compile(ns.Parse(ns.GetRotationText("Shaman - Enhancement")), "main", enhEnv)
  check(find(enh.priority, "Lightning Shield") and not find(enh.priority, "Water Shield")
    and keyText(enh):find("Lightning Shield", 1, true), "Enhancement before Water Shield: Lightning Shield")
  hasWS = true
  enh = ns.Compile(ns.Parse(ns.GetRotationText("Shaman - Enhancement")), "main", enhEnv)
  check(find(enh.priority, "Water Shield") and not find(enh.priority, "Lightning Shield")
    and keyText(enh):find("Water Shield", 1, true) and not keyText(enh):find("Lightning Shield", 1, true),
    "Enhancement with Water Shield: Water Shield, no Lightning Shield")
end

-- Enhancement Shaman at levels 1-3 (reported December 2026): only Lightning
-- Bolt, which the rotation didn't use, so the key and helper showed nothing.
-- Icy Veins' first step at every level: Lightning Bolt to pull, then
-- auto-attack. With nothing else to cast the key still pulls and attacks.
do
  local realResolve, realEnv, realActive = ns.ResolveActive, ns.MakeEnv, ns.activeName
  local lvl = { ["Lightning Bolt"] = true, ["Rockbiter Weapon"] = true, ["Healing Wave"] = true }
  ns.ResolveActive = function() return "Shaman - Enhancement", false end
  ns.MakeEnv = function() return { isKnown = function(sp) return lvl[sp] == true end, hasBuff = function() return false end } end
  local savedCombat = inCombat
  inCombat = false
  ns.Rebuild("test")
  local comp = ns.compiled.main
  check(ns.PullOnly(comp) and comp.pull == "Lightning Bolt" and #comp.steps == 0,
    "Enhancement at level 1: nothing to cast but the Lightning Bolt pull")
  check(ns.mainButton:GetAttribute("numSteps") == 1
    and ns.mainButton:GetAttribute("step1") == "/cast [nocombat,harm,nodead] Lightning Bolt\n/startattack [harm,nodead]",
    "Enhancement at level 1: the key pulls and starts auto-attack: " .. tostring(ns.mainButton:GetAttribute("step1")))
  local q, pull = ns.KeyQueue(3)
  check(#q == 1 and q[1] == "Lightning Bolt" and pull, "key display out of combat: the pull")
  local hq, hpull = ns.HelperQueue(3, true)
  check(#hq == 1 and hq[1] == "Lightning Bolt" and hpull, "helper out of combat: the pull")
  inCombat = true
  q = ns.KeyQueue(3)
  hq = ns.HelperQueue(3, true)
  check(#q == 0 and #hq == 0, "in combat: nothing to cast, so nothing shown")
  ns.UpdateDisplay()
  check(frames.TactaraDisplay.label:GetText():find("auto%-attack, nothing to cast yet"),
    "key display in combat says it's auto-attack: " .. tostring(frames.TactaraDisplay.label:GetText()))
  inCombat = false
  chat = {}
  ns.PrintSequence(comp, "Main key")
  local out = table.concat(chat, "\n")
  check(out:find("nothing to cast yet but the pull", 1, true) and out:find("pull|r Lightning Bolt", 1, true),
    "/tac steps: shows the pull: " .. out)
  -- level 4, Earth Shock: real steps, and every press still starts with the pull
  lvl["Earth Shock"] = true
  ns.Rebuild("test")
  comp = ns.compiled.main
  check(not ns.PullOnly(comp) and #comp.steps > 0 and comp.pull == "Lightning Bolt"
    and ns.mainButton:GetAttribute("step1"):find("^/cast %[nocombat,harm,nodead%] Lightning Bolt\n/startattack"),
    "Enhancement at level 4: Earth Shock steps, the pull on every press")
  ns.ResolveActive, ns.MakeEnv = realResolve, realEnv
  ns.Rebuild("test")
  inCombat = savedCombat
  check(ns.activeName == realActive, "back to the test's own rotation")
end

-- What the first press does (reported December 2026): out of Stealth a Rogue's
-- key casts Stealth, so the key bar and helper show Stealth, then the opener.
do
  local realResolve, realEnv, savedCombat, savedTarget, realStealth = ns.ResolveActive, ns.MakeEnv, inCombat, hasTarget, IsStealthed
  local realName, realLast = C_Spell.GetSpellName, ns.lastClicked
  local have = { ["Sinister Strike"] = true, Eviscerate = true, ["Slice and Dice"] = true, Stealth = true, Garrote = true, Charge = true, Rend = true, ["Heroic Strike"] = true }
  local rotation, hidden = "Rogue - Subtlety", false
  function IsStealthed() return hidden end
  ns.MakeEnv = function() return { isKnown = function(sp) return have[sp] == true end, hasBuff = function() return false end, level = 28 } end
  ns.ResolveActive = function() return rotation, false end
  C_Spell.GetSpellName = function(id) return id end
  inCombat, hasTarget = false, true
  ns.Rebuild("test")
  local key = frames.TactaraMainButton
  ns.lastClicked = key
  local function Bar(n) return table.concat(ns.KeyQueue(n or 3), ",") end
  local step1 = ns.PickForStep(ns.compiled.main, 1)
  check(Bar() == "Stealth,Garrote," .. step1 and select(2, ns.KeyQueue(3)), "pull: Stealth, Garrote, step 1: " .. Bar())
  check(Bar(1) == "Stealth", "pull: one icon shows Stealth")
  local hq = ns.HelperQueue(3, true, "priority")
  check(hq[1] == "Stealth" and hq[2] == "Garrote" and hq[3] ~= "Garrote", "pull: the helper too: " .. table.concat(hq, ","))
  hidden = true
  check(Bar(2) == "Garrote," .. step1, "pull: in Stealth, straight to Garrote: " .. Bar(2))
  for _ = 1, 3 do check(click(key, true) == key._attrs.step1 and key._attrs.idx == 1, "pull: Garrote fills its press, the fight starts at step 1") end
  inCombat, hidden = true, false
  check(Bar(1) == step1 and click(key, true) == key._attrs.step1 and key._attrs.idx == 2, "pull: in the fight, step 1, then 2")
  inCombat = false
  -- a game that hides it from addons: shown as out of Stealth, no error
  function IsStealthed() error("secret") end
  check(Bar(1) == "Stealth", "pull: no error when the game won't say")
  IsStealthed = function() return hidden end
  -- before the first opener, Stealth isn't one: step 1 starts the fight
  have.Garrote = nil
  ns.Rebuild("test")
  check(click(key, true) == key._attrs.step1 and key._attrs.idx == 2, "pull: Stealth without an opener, the fight goes on with step 2")
  hidden = true
  check(Bar(1) == ns.PickForStep(ns.compiled.main, 1) and not select(2, ns.KeyQueue(1)), "pull: no opener, in Stealth: step 1")
  -- Charge doesn't use the global cooldown: step 1 goes with it
  rotation = "Warrior - Arms"
  ns.Rebuild("test")
  check(Bar(1) == "Charge" and click(key, true) and key._attrs.idx == 2, "pull: Charge, then step 2")
  ns.ResolveActive, ns.MakeEnv, C_Spell.GetSpellName, ns.lastClicked, IsStealthed = realResolve, realEnv, realName, realLast, realStealth
  inCombat, hasTarget = savedCombat, savedTarget
  ns.Rebuild("test")
end

-- /tac probe key: one fight written down, press by press
do
  local realShow, savedCombat, savedCd, savedUse, realName = ns.ShowCopyText, inCombat, C_Spell.GetSpellCooldown, C_Spell.IsSpellUsable, C_Spell.GetSpellName
  local title, text
  ns.ShowCopyText = function(a, b) title, text = a, b end
  C_Spell.GetSpellName = function(id) return id end
  C_Spell.IsSpellUsable = function() return true, false end
  local key, K = frames.TactaraMainButton, ns.KeyProbe
  local first = key._attrs.step1:match("/cast (%a[%a ]*)") or "?"
  C_Spell.GetSpellCooldown = function(n) return { isActive = n == first } end
  inCombat = true
  click(key, true)
  check(K.log == nil, "key probe: records nothing until it's asked to")
  inCombat = false
  SlashCmdList["TACTARA"]("probe key")
  click(key, true); click(key, false)
  K.Event("PLAYER_REGEN_DISABLED")
  inCombat = true
  K.Event("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", "Rend")
  K.Event("UI_ERROR_MESSAGE", 1, "Ability is not ready yet.")
  K.Before(key, true); K.Event("UNIT_SPELLCAST_SENT", "player", "x", "guid", "Slam"); K.After(key, true)
  K.Event("UNIT_SPELLCAST_SENT", "player", "x", "guid", "Hamstring")
  K.Event("UNIT_SPELLCAST_SENT", "player", "x", "guid", first)
  inCombat = false
  K.Event("PLAYER_REGEN_ENABLED"); runTimers()
  check(title == "Tactara key probe" and not K.on, "key probe: the report opens after the fight")
  text = text or ""
  check(text:find("2 presses, 1 casts", 1, true), "key probe: one line per press, not per half of it: " .. text:sub(1, 400))
  for _, want in ipairs({ "PRESS step 1, out of combat", first .. " on cooldown", "CAST Rend", "game says: Ability is not ready yet.", "the key sent: Slam",
    "sent by something else: Hamstring", "sent, probably queued by the key: " .. first, "fight starts", "step 1 = " }) do
    check(text:find(want, 1, true), "key probe: shows " .. want .. ": " .. text)
  end
  ns.ShowCopyText, inCombat, C_Spell.GetSpellCooldown, C_Spell.IsSpellUsable, C_Spell.GetSpellName = realShow, savedCombat, savedCd, savedUse, realName
  -- values the game hides don't cause an error
  local realSecret = ns.IsSecret
  ns.IsSecret = function() return true end
  K.Start()
  check(pcall(K.Event, "UNIT_SPELLCAST_SENT", "player", "x", "g", "Slam") and pcall(K.Event, "UI_ERROR_MESSAGE", 1, "x")
    and K.log[1]:find("(hidden)", 1, true), "key probe: hidden values")
  ns.IsSecret = realSecret
  K.on = false
end

-- unknown commands say what was typed and which build answered, and copied
-- ones can bring quote marks along
do
  chat = {}
  SlashCmdList["TACTARA"]("`holdd`")
  check(table.concat(chat, " "):find('Unknown command "holdd" (Tactara ' .. ns.VERSION, 1, true), "unknown command: " .. table.concat(chat, " "))
end

-- Rogue combo points on the helper (December 2026): the finisher from the
-- current Icy Veins rules, your combo points on the icon, and why it picked
-- a finisher in the line under it. Plus @level (Assassination: Eviscerate at
-- 5 while leveling, 3+ at 60).
do
  local realResolve, realEnv, realActive = ns.ResolveActive, ns.MakeEnv, ns.activeName
  local saved = { combat = inCombat, target = hasTarget, gcp = GetComboPoints, mode = TactaraCharDB.helperMode }
  local known = { ["Sinister Strike"] = true, Eviscerate = true, ["Slice and Dice"] = true, Shank = true,
    ["Cold Blood"] = true, Mutilate = true, Rupture = true, Stealth = true, ["Cheap Shot"] = true, Kick = true,
    Gouge = true, Evasion = true, Vanish = true }
  local level = 60
  ns.MakeEnv = function()
    return { isKnown = function(sp) return known[sp] == true end, hasBuff = function() return false end, level = level }
  end
  local function use(name) ns.ResolveActive = function() return name, false end; ns.Rebuild("test") end
  local function lines(spell)
    local out = {}
    for _, e in ipairs(ns.compiled.main.priority) do
      if e.spell == spell then
        local need
        for _, c in ipairs(e.live) do if c.kind == "combo" then need = tonumber(c.arg) end end
        out[#out + 1] = need or true
      end
    end
    return out
  end
  local combo = 0
  GetComboPoints = function() return combo end
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  -- @level
  check(ns.LevelOK("60", 60) and not ns.LevelOK("60", 59) and ns.LevelOK("below 60", 59)
    and not ns.LevelOK("below 60", 60) and ns.LevelOK("60", nil), "@level 60 / @level below 60")
  local bad = ns.Parse("name: x\nclass: ROGUE\n[priority]\n/cast Eviscerate @level\n")
  check(bad.warnings[1] and bad.warnings[1]:find("'@level' needs a level", 1, true), "@level without a level: a warning")
  inCombat = false
  use("Rogue - Assassination")
  local e60 = lines("Eviscerate")
  level = 59; use("Rogue - Assassination")
  local e59 = lines("Eviscerate")
  check(#e60 == 1 and e60[1] == 3 and #e59 == 1 and e59[1] == 5,
    "Assassination: Eviscerate at 3+ at level 60, at 5 before (Icy Veins)")
  level = 60
  -- Combat, in a fight
  use("Rogue - Combat")
  inCombat, hasTarget = true, true
  combo = 2; playerAuras["Slice and Dice"] = nil
  local q, pull, gated, top = ns.HelperQueue(3, true, "priority")
  check(q[1] == "Slice and Dice" and ns.ComboReason(top) == "Slice and Dice: it's down, 2 combo points",
    "Combat: Slice and Dice down, 2 points: Slice and Dice, and why: " .. tostring(q[1]) .. " / " .. tostring(ns.ComboReason(top)))
  playerAuras["Slice and Dice"] = { expirationTime = now + 20, duration = 21 }
  q, pull, gated, top = ns.HelperQueue(3, true, "priority")
  check(q[1] == "Shank" and ns.ComboReason(top) == nil, "Slice and Dice up: Shank on cooldown, no finisher line")
  cooldowns["Shank"] = { isActive = true, isOnGCD = false }
  combo = 4
  q = ns.HelperQueue(3, true, "priority")
  check(q[1] == "Sinister Strike", "Combat, 4 points: keep building (Eviscerate at 5 now, was 4): " .. tostring(q[1]))
  combo = 5
  q, pull, gated, top = ns.HelperQueue(3, true, "priority")
  check(q[1] == "Cold Blood" and ns.ComboReason(top) == "Cold Blood: 5 combo points, finisher next",
    "5 points: Cold Blood first: " .. tostring(ns.ComboReason(top)))
  cooldowns["Cold Blood"] = { isActive = true, isOnGCD = false }
  q, pull, gated, top = ns.HelperQueue(3, true, "priority")
  check(q[1] == "Eviscerate" and ns.ComboReason(top) == "Eviscerate: 5 combo points", "then Eviscerate")
  -- on the helper
  ns.UpdateHelperPopup()
  local pop = ns.helperPopup
  check(pop.combo:IsShown() and pop.combo:GetText() == "5/5", "the count on the icon: " .. tostring(pop.combo:GetText()))
  check(pop.label:GetText() == "Eviscerate: 5 combo points", "the reason under it: " .. tostring(pop.label:GetText()))
  -- a reason for every other suggestion too
  do
    local function Why(line, usable, baseCD, cd)
      local e = ns.Compile(ns.Parse("name: t\n[priority]\n/cast " .. line), "main", { isKnown = function() return true end }).priority[1]
      local rU, rI, rB, rC, rP = C_Spell.IsSpellUsable, C_Spell.GetSpellInfo, GetSpellBaseCooldown, C_Spell.GetSpellCooldown, UnitPowerType
      C_Spell.IsSpellUsable = function() if usable == "hidden" then error("secret") end return usable == "yes", usable == "power" end
      C_Spell.GetSpellInfo = function() return { spellID = 1 } end
      GetSpellBaseCooldown = function() return baseCD or 0, 1500 end
      C_Spell.GetSpellCooldown = function() if cd == "hidden" then error("secret") end return cd or { isActive = false, isOnGCD = false } end
      UnitPowerType = function() return 1, "RAGE" end
      local text = ns.PickReason(e)
      C_Spell.IsSpellUsable, C_Spell.GetSpellInfo, GetSpellBaseCooldown, C_Spell.GetSpellCooldown, UnitPowerType = rU, rI, rB, rC, rP
      return text
    end
    for _, t in ipairs({
      { "Rend: missing or running out on the target", "Rend @nodebuff Rend", "yes" },
      { "Battle Shout: missing or running out", "Battle Shout @missing Battle Shout", "yes" },
      { "Battle Shout: missing or running out, waiting for Rage", "Battle Shout @missing Battle Shout", "power" },
      { "Mortal Strike: off cooldown", "Mortal Strike", "yes", 6000 },
      { "Mortal Strike: waiting for Rage", "Mortal Strike", "power", 6000 },
      { "Mortal Strike: nothing better is ready", "Mortal Strike", "yes", 6000, "hidden" },
      { "Heroic Strike: nothing better is ready", "Heroic Strike", "yes", 0 },
      { "Overpower: lit up by a dodge or a proc", "Overpower", "yes", 5000 },
      { "Overpower: nothing better is ready", "Overpower", "hidden", 5000, "hidden" },
      { "Execute: the target is low on health", "Execute", "yes" },
      { "Thunder Clap: 3 or more enemies", "Thunder Clap @enemies 3", "yes" },
      { "Exorcism: for this kind of target (Undead, Demon)", "Exorcism @creature Undead, Demon", "yes" },
      { "Call Pet: your pet isn't out", "Call Pet @nopet", "yes" },
      { "Chain Lightning: Lightning Mastery isn't up", "Chain Lightning @enemies 1 @missing Lightning Mastery", "yes" },
    }) do
      local got = Why(t[2], t[3], t[4], t[5])
      check(got == t[1], ("reason: %s (got %s)"):format(t[1], tostring(got)))
    end
    check(ns.PickReason({ spell = "Slam", live = {}, notReady = true }) == "Slam: not ready yet" and ns.PickReason(nil) == nil, "reason: nothing ready yet")
    SlashCmdList["TACTARA"]("reasons off")
    check(TactaraCharDB.helperReasons == false and not pop.label:GetText():find("Eviscerate"), "/tac reasons off: no line")
    SlashCmdList["TACTARA"]("reasons on")
    check(TactaraCharDB.helperReasons == true and pop.label:GetText() == "Eviscerate: 5 combo points", "/tac reasons on: back")
  end
  -- the game hides them: Tactara's own count, marked ~
  GetComboPoints = function() return "SECRET" end
  ns.TrackCast("Eviscerate"); ns.TrackCast("Sinister Strike"); ns.TrackCast("Sinister Strike")
  ns.UpdateHelperPopup()
  check(pop.combo:GetText() == "~2/5", "hidden: Tactara's count, marked ~: " .. tostring(pop.combo:GetText()))
  GetComboPoints = function() return combo end
  -- out of combat with none: no count
  combo = 0; inCombat = false
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  ns.UpdateHelperPopup()
  check(not pop.combo:IsShown(), "out of combat with no combo points: no count")
  -- Subtlety: Slice and Dice until Hemorrhage, Rupture at 5 until Death Mark
  level = 25; known.Hemorrhage = nil; known["Death Mark"] = nil
  use("Rogue - Subtlety")
  local snd25, rup25, dm25 = lines("Slice and Dice"), lines("Rupture"), lines("Death Mark")
  level = 30; known.Hemorrhage = true
  use("Rogue - Subtlety")
  local snd30, rup30 = lines("Slice and Dice"), lines("Rupture")
  level = 40; known["Death Mark"] = true
  use("Rogue - Subtlety")
  local snd40, rup40, dm40 = lines("Slice and Dice"), lines("Rupture"), lines("Death Mark")
  check(#snd25 == 1 and #rup25 == 1 and rup25[1] == 5 and #dm25 == 0, "Subtlety before Hemorrhage: Slice and Dice, Rupture at 5")
  check(#snd30 == 0 and #rup30 == 1, "Subtlety with Hemorrhage: Rupture instead of Slice and Dice")
  check(#snd40 == 0 and #rup40 == 0 and #dm40 == 1 and dm40[1] == 5, "Subtlety with Death Mark: Death Mark at 5")
  -- at 60 Rupture stays up next to Death Mark, at 4 (endgame guides, December 2026)
  level = 60
  use("Rogue - Subtlety")
  local rup60, dm60 = lines("Rupture"), lines("Death Mark")
  check(#rup60 == 1 and rup60[1] == 4 and #dm60 == 1 and dm60[1] == 5, "Subtlety at 60: Death Mark at 5, Rupture at 4")
  inCombat = true; combo = 4; targetAuras["Rupture"] = nil
  cooldowns["Death Mark"] = { isActive = true, isOnGCD = false }
  cooldowns["Ghostly Strike"] = { isActive = true, isOnGCD = false }
  cooldowns["Shank"] = { isActive = true, isOnGCD = false }
  local _, _, _, top60 = ns.HelperQueue(3, true, "priority")
  check(ns.ComboReason(top60) == "Rupture: not on the target, 4 combo points", "Subtlety at 60, Death Mark on cooldown: Rupture at 4: " .. tostring(ns.ComboReason(top60)))
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  inCombat = false; combo = 0
  level = 30; known["Death Mark"] = nil; use("Rogue - Subtlety")   -- rotations rebuild out of combat only
  inCombat = true; combo = 5; targetAuras["Rupture"] = nil
  cooldowns["Shank"] = { isActive = true, isOnGCD = false }
  local _, _, _, topR = ns.HelperQueue(3, true, "priority")
  check(ns.ComboReason(topR) == "Rupture: not on the target, 5 combo points", "Rupture, and why: " .. tostring(ns.ComboReason(topR)))
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  -- back
  ns.ResolveActive, ns.MakeEnv = realResolve, realEnv
  inCombat, hasTarget, GetComboPoints, TactaraCharDB.helperMode = saved.combat, saved.target, saved.gcp, saved.mode
  playerAuras["Slice and Dice"], targetAuras["Rupture"] = nil, nil
  ns.Rebuild("test")
  ns.UpdateHelperPopup()
  check(ns.activeName == realActive and not pop.combo:IsShown(), "a Warrior rotation: no combo count")
end

-- Subtlety on a target below 25% (Icy Veins: "unless the target is almost
-- dead"): Eviscerate with any combo points instead of Slice and Dice or
-- Rupture. Target health is hidden, so the game shows it over the icon.
do
  local realResolve, realEnv = ns.ResolveActive, ns.MakeEnv
  local saved = { combat = inCombat, target = hasTarget, gcp = GetComboPoints, uh = UnitHealth, uhp = UnitHealthPercent,
    cu = C_CurveUtil, lct = Enum.LuaCurveType, sec = issecretvalue }
  local known = { ["Sinister Strike"] = true, Eviscerate = true, ["Slice and Dice"] = true, Rupture = true,
    Shank = true, ["Ghostly Strike"] = true }
  local level = 25
  ns.MakeEnv = function()
    return { isKnown = function(sp) return known[sp] == true end, hasBuff = function() return false end, level = level }
  end
  local function use(name)
    inCombat = false
    ns.ResolveActive = function() return name, false end
    ns.Rebuild("test")
    inCombat = true
  end
  local combo, targetHP, targetHidden = 2, 80, true
  GetComboPoints = function() return combo end
  issecretvalue = function(v) return v == "SECRET" end
  UnitHealth = function(u) if u == "target" then return targetHidden and "SECRET" or targetHP end return saved.uh(u) end
  C_CurveUtil = { CreateCurve = GameCurve }
  Enum.LuaCurveType = { Linear = 0, Step = 1 }
  UnitHealthPercent = function(u, _, curve)
    return setmetatable({ alpha = curve:Evaluate(((u == "target") and targetHP or playerHP) / 100) }, SEALED)
  end
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  hasTarget = true
  playerAuras["Slice and Dice"], targetAuras["Rupture"] = nil, nil
  -- before Hemorrhage: instead of Slice and Dice
  use("Rogue - Subtlety")
  local q, pull, gated, top = ns.HelperQueue(3, true, "priority")
  check(q[1] == "Slice and Dice" and gated and gated[1] and gated[1].spell == "Eviscerate" and gated[1].gate.unit == "target"
    and gated[1].gate.pct == 25 and not gated[1].gate.above,
    "Slice and Dice down, target health hidden: Eviscerate handed to the game, to show below 25%")
  ns.UpdateHelperPopup()
  local pop = ns.helperPopup
  local layer = pop.nowLayers and pop.nowLayers[1]
  check(layer and layer:IsShown() and layer.tex._texture == "icon:Eviscerate" and AlphaOf(layer) == 0,
    "target at 80%: the game hides it, Slice and Dice shows")
  check(pop.label:GetText() == "Slice and Dice: it's down, 2 combo points (Eviscerate if your target is below 25%)",
    "the line says when Eviscerate would show: " .. tostring(pop.label:GetText()))
  targetHP = 20; ns.UpdateHelperPopup()
  check(AlphaOf(layer) == 1, "target at 20%: the game shows Eviscerate over Slice and Dice")
  -- if the game ever shows target health, it's a plain pick
  targetHidden = false
  q, pull, gated, top = ns.HelperQueue(3, true, "priority")
  check(q[1] == "Eviscerate" and ns.ComboReason(top) == "Eviscerate: Slice and Dice is down, target below 25%, 2 combo points",
    "target health readable, 20%: Eviscerate: " .. tostring(ns.ComboReason(top)))
  targetHP = 80
  q = ns.HelperQueue(3, true, "priority")
  check(q[1] == "Slice and Dice", "target health readable, 80%: Slice and Dice")
  targetHidden = true
  -- Hemorrhage: instead of Rupture, at any combo points
  level, known.Hemorrhage, combo = 30, true, 3
  use("Rogue - Subtlety")
  q, pull, gated, top = ns.HelperQueue(3, true, "priority")
  check(q[1] == "Ghostly Strike" and gated[1] and gated[1].spell == "Eviscerate",
    "with Hemorrhage, 3 points, Rupture not on: build, Eviscerate handed to the game: " .. tostring(q[1]))
  ns.UpdateHelperPopup()
  check(pop.label:GetText() == "Ghostly Strike: nothing better is ready (Eviscerate if your target is below 25%)", "and the line says so: " .. tostring(pop.label:GetText()))
  targetAuras["Rupture"] = { expirationTime = now + 10, duration = 16 }
  q, pull, gated = ns.HelperQueue(3, true, "priority")
  check(#gated == 0, "Rupture already on: nothing to replace")
  targetAuras["Rupture"] = nil
  -- Death Mark: no target-health lines
  level, known["Death Mark"] = 40, true
  use("Rogue - Subtlety")
  local n = 0
  for _, e in ipairs(ns.compiled.main.priority) do
    for _, c in ipairs(e.live) do if c.kind == "targethealth" then n = n + 1 end end
  end
  check(n == 0, "with Death Mark: the rule is gone (Death Mark at 5, Eviscerate between)")
  -- back
  ns.ResolveActive, ns.MakeEnv = realResolve, realEnv
  inCombat, hasTarget, GetComboPoints, UnitHealth, UnitHealthPercent = saved.combat, saved.target, saved.gcp, saved.uh, saved.uhp
  C_CurveUtil, Enum.LuaCurveType, issecretvalue = saved.cu, saved.lct, saved.sec
  ns.Rebuild("test")
end

-- /tac probe target: can the game show an icon by the target's health?
do
  local saved = { C_CurveUtil, CurveConstants, UnitHealthPercent, Enum and Enum.LuaCurveType, hasTarget }
  local function NewCurve()
    local c = { points = {} }
    function c:SetType() end
    function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
    function c:Evaluate(x)
      local v = self.points[1] and self.points[1][2]
      for _, p in ipairs(self.points) do if x >= p[1] then v = p[2] end end
      return v
    end
    return c
  end
  local targetHP = 80
  C_CurveUtil = { CreateCurve = NewCurve }
  Enum = Enum or {}
  Enum.LuaCurveType = { Linear = 0, Step = 1 }
  UnitHealthPercent = function(unit, _, curve)
    if unit ~= "target" then return "SECRET" end
    if curve then return curve:Evaluate(targetHP / 100) end
    return "SECRET"
  end
  hasTarget = true
  chat = {}
  local ok, err = pcall(SlashCmdList.TACTARA, "probe target")
  local out = table.concat(chat, "\n")
  local f = frames.TactaraTargetHealthTest
  check(ok and f and f:IsShown() and out:find("probe target", 1, true), "/tac probe target runs: " .. tostring(err))
  f:GetScript("OnUpdate")(f, 1)
  check(AlphaOf(f.square) == 0, "target at 80%: the square is hidden")
  targetHP = 30
  f:GetScript("OnUpdate")(f, 1)
  check(AlphaOf(f.square) == 1, "target at 30%: the game shows it")
  now = now + 100
  f:GetScript("OnUpdate")(f, 1)
  check(not f:IsShown(), "it ends by itself")
  C_CurveUtil, CurveConstants, UnitHealthPercent, Enum.LuaCurveType, hasTarget = saved[1], saved[2], saved[3], saved[4], saved[5]
end

-- Icy Veins updates of November 2026 (0.19.5)
do
  local function Comp(name, knownSet)
    local env = { isKnown = function(sp) return knownSet[sp] == true end, hasBuff = function() return false end }
    return ns.Compile(ns.Parse(ns.GetRotationText(name)), "main", env)
  end
  local function Set(list) local t = {} for _, n in ipairs(list) do t[n] = true end return t end
  local function inPriority(c, spell)
    for i, e in ipairs(c.priority or {}) do if e.spell == spell then return i end end
  end
  local function keyText(c)
    local t = {}
    for _, st in ipairs(c.steps) do t[#t + 1] = st.text end
    return table.concat(t, "\n")
  end
  -- Fury: Rend, Overpower and Thunder Clap only until Whirlwind; Victory Rush,
  -- Death Wish and Berserker Rage in the helper's list
  local furyBase = { "Battle Shout", "Bloodrage", "Victory Rush", "Rend", "Overpower", "Thunder Clap", "Heroic Strike",
    "Cleave", "Execute", "Death Wish", "Berserker Rage", "Battle Stance", "Berserker Stance", "Charge" }
  local pre = Comp("Warrior - Fury", Set(furyBase))
  check(inPriority(pre, "Rend") and inPriority(pre, "Overpower") and inPriority(pre, "Thunder Clap"),
    "Fury before Whirlwind: Rend, Overpower and Thunder Clap")
  local withWW = Set(furyBase); withWW.Whirlwind = true; withWW.Bloodthirst = true
  local post = Comp("Warrior - Fury", withWW)
  check(not inPriority(post, "Rend") and not inPriority(post, "Overpower") and not inPriority(post, "Thunder Clap"),
    "Fury with Whirlwind: no Rend, Overpower or Thunder Clap")
  check(inPriority(post, "Victory Rush") < inPriority(post, "Whirlwind") and inPriority(post, "Death Wish")
    and inPriority(post, "Berserker Rage") and inPriority(post, "Whirlwind") < inPriority(post, "Bloodthirst"),
    "Fury: Victory Rush and Death Wish before Whirlwind, Whirlwind before Bloodthirst, Berserker Rage in")
  -- Priests: Shadow Word: Death hurts you when it doesn't kill; no rotation casts it
  for _, name in ipairs({ "Priest - Shadow", "Priest - Discipline", "Priest - Holy" }) do
    local c = Comp(name, Set({ "Shadow Word: Death", "Mind Blast", "Shadow Word: Pain", "Smite", "Mind Flay", "Holy Fire",
      "Penance", "Devouring Plague", "Power Word: Fortitude", "Inner Fire", "Shoot" }))
    check(not inPriority(c, "Shadow Word: Death") and not keyText(c):find("Shadow Word: Death", 1, true),
      name .. ": no Shadow Word: Death")
  end
  local shadow = Comp("Priest - Shadow", Set({ "Mind Blast", "Shadow Word: Pain", "Smite", "Devouring Plague", "Mind Flay" }))
  check(shadow.steps[1] and shadow.steps[1].spells and shadow.steps[1].spells[1] == "Mind Blast", "Shadow pulls with Mind Blast")
  -- Subtlety opens from Stealth with Garrote
  local sub = Comp("Rogue - Subtlety", Set({ "Garrote", "Cheap Shot", "Stealth", "Premeditation", "Hemorrhage", "Sinister Strike" }))
  check(keyText(sub):find("stealth%] Garrote") and not keyText(sub):find("Cheap Shot", 1, true), "Subtlety opens with Garrote")
  -- Warlocks: no demon suggested once Affliction or Destruction know Demonic
  -- Sacrifice (summoning removes its buff); Demonology keeps its demon
  local lock = { "Summon Voidwalker", "Summon Imp", "Shadow Bolt", "Corruption", "Immolate", "Demon Skin" }
  for _, name in ipairs({ "Warlock - Affliction", "Warlock - Destruction", "Warlock - Demonology" }) do
    local without = Comp(name, Set(lock))
    local withDS = Set(lock); withDS["Demonic Sacrifice"] = true
    local with = Comp(name, withDS)
    check(inPriority(without, "Summon Voidwalker"), name .. ": Voidwalker suggested before Demonic Sacrifice")
    if name == "Warlock - Demonology" then
      check(inPriority(with, "Summon Voidwalker"), name .. ": still suggests a demon with Demonic Sacrifice")
    else
      check(not inPriority(with, "Summon Voidwalker") and not inPriority(with, "Summon Imp"),
        name .. ": no demon suggested once you know Demonic Sacrifice")
    end
  end
  -- Affliction's key: Wrack is the filler once you have it, Shadow Bolt before
  local affPre = Comp("Warlock - Affliction", Set({ "Shadow Bolt", "Corruption", "Bane of Agony" }))
  local affWrack = Comp("Warlock - Affliction", Set({ "Shadow Bolt", "Corruption", "Bane of Agony", "Wrack" }))
  local function loopFirst(c) local st = c.steps[c.loopStart] return st and st.spells and st.spells[1] end
  check(loopFirst(affPre) == "Shadow Bolt" and loopFirst(affWrack) == "Wrack",
    "Affliction's loop: Shadow Bolt before Wrack, Wrack after: " .. tostring(loopFirst(affPre)) .. ", " .. tostring(loopFirst(affWrack)))
end

-- two rotations on one tree: the one whose "prefer:" talents you took wins
do
  local realList, realBuild = ns.ListRotations, ns.ReadBuild
  ns.ListRotations = function() return {
    { name = "Cat", tree = "Feral", prefer = "Shifting Power", default = true },
    { name = "Bear", tree = "Feral", prefer = "Primal Bite, Natural Reaction" },
  } end
  ns.ReadBuild = function() return { top = "Feral", weapon = nil,
    talents = { trees = { { name = "Feral", points = 20 } }, talents = { ["Primal Bite"] = 1, ["Natural Reaction"] = 2 } } } end
  local saved = TactaraCharDB.active
  TactaraCharDB.active = "auto"
  check(ns.ResolveActive() == "Bear", "bear talents pick the bear rotation")
  ns.ReadBuild = function() return { top = "Feral", weapon = nil,
    talents = { trees = { { name = "Feral", points = 20 } }, talents = { ["Shifting Power"] = 1 } } } end
  check(ns.ResolveActive() == "Cat", "cat talents pick the cat rotation")
  ns.ListRotations, ns.ReadBuild, TactaraCharDB.active = realList, realBuild, saved
end


---------------------------------------------------------------------------
-- Talent builds and learning, on the real Warrior tree from the probe
---------------------------------------------------------------------------
do
  local T = ns.Talents
  local FIX = dofile(root .. "/../tests/talent_fixtures/warrior.lua")
  local byId, order = {}, {}
  -- A level 12 Warrior with these 3 points, whatever the character that made
  -- the probe report had learned.
  local START = { ["Improved Heroic Strike"] = 1, ["Improved Rend"] = 1, ["Improved Bloodrage"] = 1 }
  local function reset()
    byId, order = {}, {}
    for _, n in ipairs(FIX) do
      byId[n.id] = { id = n.id, x = n.x, y = n.y, rank = START[n.name] or 0, max = n.max, name = n.name, spell = n.spell, to = n.to, staged = 0 }
      order[#order + 1] = n.id
    end
  end
  reset()
  local earned, canAdd, forceStaged, refuse = 3, true, false, {}
  local commits, rollbacks, onPurchase = 0, 0, nil
  local function anyStaged()
    for _, n in pairs(byId) do if n.staged > 0 then return true end end
    return false
  end
  local realCT, realTraits = C_ClassTalents, C_Traits
  C_ClassTalents = {
    GetActiveConfigID = function() return 5914191 end,
    CanChangeTalents = function() return true, canAdd, (not canAdd) and "TEST: not now" or nil end,
    CommitConfig = function()
      commits = commits + 1
      for _, n in pairs(byId) do n.rank = n.rank + n.staged; n.staged = 0 end
      return true
    end,
  }
  C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 1117 } } end,
    GetTreeNodes = function() return order end,
    GetNodeInfo = function(_, id)
      local n = byId[id]
      local edges = {}
      for _, t in ipairs(n.to) do edges[#edges + 1] = { targetNode = t } end
      return { ID = id, posX = n.x, posY = n.y, maxRanks = n.max, ranksPurchased = n.rank + n.staged,
        entryIDs = { id }, visibleEdges = edges, subTreeID = 0 }
    end,
    GetEntryInfo = function(_, id) return { definitionID = id, maxRanks = byId[id].max } end,
    GetDefinitionInfo = function(id) return { spellID = byId[id].spell, overrideName = byId[id].name } end,
    GetTreeCurrencyInfo = function() return { { maxQuantity = earned } } end,
    CanPurchaseRank = function(_, id) return not refuse[id] end,
    PurchaseRank = function(_, id)
      if onPurchase then return onPurchase(id) end
      byId[id].staged = byId[id].staged + 1
      return true
    end,
    ConfigHasStagedChanges = function() return forceStaged or anyStaged() end,
    RollbackConfig = function() rollbacks = rollbacks + 1; for _, n in pairs(byId) do n.staged = 0 end end,
  }

  -- reading the tree
  local tree, why = T.ReadTree()
  check(tree ~= nil, "talent tree read: " .. tostring(why))
  tree = tree or { list = {}, trees = {}, byName = {}, nodes = {} }
  check(#tree.list == 53 and #tree.trees == 3, ("53 talents in 3 trees (%d, %d)"):format(#tree.list, #tree.trees))
  check(tree.trees[1] and tree.trees[1].name == "Arms" and tree.trees[2].name == "Fury" and tree.trees[3].name == "Protection",
    "trees named Arms / Fury / Protection: " .. tostring(tree.trees[1] and tree.trees[1].name) .. ", "
      .. tostring(tree.trees[2] and tree.trees[2].name) .. ", " .. tostring(tree.trees[3] and tree.trees[3].name))
  local function N(name) return tree.byName[name:lower()] end
  check(N("Mortal Strike").row == 7 and N("Anger Management").row == 3 and N("Deflection").row == 1, "rows from the game's layout")
  check(N("Improved Heroic Strike").col == 1 and N("Improved Overpower").col == 4 and N("Bastion").tree == 3, "columns and trees")
  check(#N("Deep Wounds").from == 1 and N("Deep Wounds").from[1] == N("Improved Rend").id, "arrow: Improved Rend into Deep Wounds")
  check(tree.earned == 3 and tree.spent == 3 and tree.unspent == 0, "points: 3 earned, 3 spent")

  -- the built-in builds are legal, 51 points each
  local builds = T.BuildsForClass("WARRIOR")
  check(#builds == 6, "six Warrior builds (three leveling, three level 60)")
  local want = { ["Warrior - Arms"] = "33/16/2", ["Warrior - Fury"] = "11/38/2", ["Warrior - Protection"] = "4/16/31",
    ["Warrior - Arms (level 60)"] = "32/17/2", ["Warrior - Fury (level 60)"] = "18/33/0", ["Warrior - Protection (level 60)"] = "5/15/31" }
  for _, b in ipairs(builds) do
    local split, sim = T.Split(b, tree)
    check(sim.ok and sim.total == 51, b.name .. " is legal with 51 points: "
      .. (sim.firstError and ("level " .. sim.firstError.level .. " " .. sim.firstError.err) or tostring(sim.total)))
    check(split == want[b.name], b.name .. " splits " .. want[b.name] .. " (" .. split .. ")")
    local again = T.Parse(T.Export(b))
    check(table.concat(again.picks, ",") == table.concat(b.picks, ",") and again.level == b.level, b.name .. " survives export and import")
  end

  -- the rules
  local function firstErr(picks)
    local sim = T.Simulate(picks, tree)
    return sim.firstError and sim.firstError.err or "ok", sim.firstError and sim.firstError.index
  end
  check(firstErr({ "Mortal Strike" }):find("needs 30 points in Arms"), "row rule: Mortal Strike needs 30 in Arms")
  local p = { "Deflection", "Deflection", "Deflection", "Deflection", "Deflection",
    "Improved Heroic Strike", "Improved Heroic Strike", "Improved Heroic Strike",
    "Improved Overpower", "Improved Overpower", "Improved Rend", "Deep Wounds" }
  local e, at = firstErr(p)
  check(e:find("needs Improved Rend 3/3") and at == 12, "arrow rule: Deep Wounds needs Improved Rend maxed (" .. e .. ")")
  check(firstErr({ "Improved Rend", "Improved Rend", "Improved Rend", "Improved Rend" }):find("already 3/3"), "max rank rule")
  check(firstErr({ "Bladestorm" }):find("no talent called Bladestorm"), "unknown talents are flagged")
  local many = {}
  for _, b in ipairs(builds) do if b.name == "Warrior - Arms" then for _, x in ipairs(b.picks) do many[#many + 1] = x end end end
  many[#many + 1] = "Improved Heroic Strike"
  local e52, at52 = firstErr(many)
  check(e52:find("more than 51") and at52 == 52, "52nd point is one too many")

  -- where you are in a build (you have Improved Heroic Strike 1, Improved Rend 1, Improved Bloodrage 1)
  local arms = T.GetBuild("Warrior - Arms")
  local prog = T.Progress(arms, tree)
  check(prog.next and prog.next.node.name == "Improved Rend" and prog.next.rank == 2, "next in Arms: Improved Rend 2/3")
  check(#prog.offPlan == 1 and prog.offPlan[1] == "Improved Heroic Strike", "Improved Heroic Strike isn't in the Arms build")

  -- your own builds
  local mine = T.SaveCustom({ name = "Warrior - Arms", class = "WARRIOR", picks = { "Deflection", "Deflection" } })
  check(mine.name == "Warrior - Arms 2" and T.GetBuild("Warrior - Arms 2") and #T.GetBuild("Warrior - Arms 2").picks == 2,
    "copying a built-in build gets its own name")
  check(T.RenameCustom("Warrior - Arms 2", "Tank leveling") and T.GetBuild("Tank leveling") and not T.GetBuild("Warrior - Arms 2"), "rename")
  check(not T.RenameCustom("Tank leveling", "Warrior - Fury"), "can't take a built-in build's name")
  check(#T.BuildsForClass("WARRIOR") == 7, "your build is listed after the built-in ones")
  T.DeleteCustom("Tank leveling")
  check(#T.BuildsForClass("WARRIOR") == 6, "delete")

  -- learning
  chat = {}
  local learned, reason = T.Learn(1)
  check(not learned and reason:find("pick a build"), "learning needs a build: " .. tostring(reason))
  T.SetActive("Warrior - Arms")
  learned, reason = T.Learn(1)
  check(not learned and reason:find("no talent points"), "learning needs a spare point")
  earned = 6   -- level 15: three points to spend
  inCombat = true
  learned, reason = T.Learn(1)
  check(not learned and reason:find("combat"), "never in combat")
  inCombat = false
  canAdd = false
  learned, reason = T.Learn(1)
  check(not learned and reason == "TEST: not now", "the game says no: " .. tostring(reason))
  canAdd = true
  forceStaged = true
  learned, reason = T.Learn(1)
  check(not learned and reason:find("aren't applied yet"), "unapplied changes in the talent window come first")
  forceStaged = false
  chat = {}
  learned, reason = T.Learn(1)
  runTimers()
  check(learned and #learned == 1 and byId[N("Improved Rend").id].rank == 2 and commits == 1, "Learn next: Improved Rend 2/3")
  check(table.concat(chat, "\n"):find("Learned: Improved Rend 2/3"), "says what it learned: " .. table.concat(chat, " | "))
  chat = {}
  learned = T.Learn("all")
  runTimers()
  check(learned and #learned == 2 and byId[N("Improved Rend").id].rank == 3 and byId[N("Deflection").id].rank == 1,
    "Learn all: Improved Rend 3/3 and Deflection 1/5")
  -- the game won't take the next one
  earned = 7
  refuse[N("Deflection").id] = true
  local before = commits
  learned, reason = T.Learn(1)
  check(not learned and reason:find("won't take Deflection") and commits == before and rollbacks > 0, "game refuses: nothing committed")
  refuse = {}

  -- talent window glow
  local glowOn, glowOff = {}, {}
  local realShow, realHide = ns.ShowButtonGlow, ns.HideButtonGlow
  ns.ShowButtonGlow = function(btn, kind) glowOn[#glowOn + 1] = { btn = btn, kind = kind } end
  ns.HideButtonGlow = function(btn) glowOff[#glowOff + 1] = btn end
  local buttons = {}
  PlayerSpellsFrame = { TalentsFrame = {
    IsVisible = function() return true end,
    GetTalentButtonByNodeID = function(_, id) buttons[id] = buttons[id] or { id = id }; return buttons[id] end,
  } }
  T.UpdateTalentWindowGlow()
  check(#glowOn == 1 and glowOn[1].btn.id == N("Deflection").id and glowOn[1].kind == "next", "talent window: the next talent glows")
  TactaraCharDB.talentGlow = false
  T.UpdateTalentWindowGlow()
  check(#glowOff == 1 and #glowOn == 1, "glow can be turned off")
  TactaraCharDB.talentGlow = nil

  -- blocked by the game: remember it and fall back to the glow
  onPurchase = function() T.HandleEvent("ADDON_ACTION_FORBIDDEN", "Tactara", "PurchaseRank()") end
  chat = {}
  learned, reason = T.Learn(1)
  check(not learned and reason:find("doesn't let addons") and TactaraDB.talentLearnBlocked == "70000", "blocked learning is remembered")
  check(table.concat(chat, "\n"):find("glow the next talent"), "and explained")
  onPurchase = nil
  learned, reason = T.Learn(1)
  check(not learned and reason:find("doesn't let addons"), "no second try on the same game build")
  T.blocked, TactaraDB.talentLearnBlocked = false, nil

  -- level up: reminder, or learning by itself when that's on
  chat = {}
  T.HandleEvent("PLAYER_LEVEL_UP", 16)
  runTimers()
  check(table.concat(chat, "\n"):find("1 talent point to spend. Next in Warrior %- Arms: Deflection 2/5"), "level up reminder: " .. table.concat(chat, " | "))
  TactaraCharDB.talentAutoLearn = true
  inCombat = true
  T.HandleEvent("PLAYER_LEVEL_UP", 16)
  runTimers()
  check(byId[N("Deflection").id].rank == 1, "auto-learn waits for the fight to end")
  inCombat = false
  chat = {}
  T.HandleEvent("PLAYER_REGEN_ENABLED")
  runTimers()
  check(byId[N("Deflection").id].rank == 2 and table.concat(chat, "\n"):find("Learned: Deflection 2/5"), "auto-learn after combat")
  TactaraCharDB.talentAutoLearn = nil
  ns.ShowButtonGlow, ns.HideButtonGlow = realShow, realHide
  PlayerSpellsFrame = nil
  ns.TalentTest = { byId = byId, reset = reset, setEarned = function(v) earned = v end }
end


-- the talent planner window (still on the real Warrior tree)
do
  local T, P = ns.Talents, ns.TalentPlanner
  ns.TalentTest.setEarned(7)
  local okShow, eShow = pcall(P.Show)
  check(okShow, "planner opens: " .. tostring(eShow))
  check(P.Selected() and P.Selected().name == "Warrior - Arms", "opens on the build you're using")
  local shown = 0
  for _, b in ipairs(P.debug.buttons) do if b:IsShown() and b.node then shown = shown + 1 end end
  check(shown == 53, "all 53 talents drawn (" .. shown .. ")")
  local function Btn(name)
    for _, b in ipairs(P.debug.buttons) do if b.node and b.node.name == name then return b end end
  end
  local order = P.debug.ui.orderText:GetText() or ""
  check(order:find("10  Improved Rend 1/3") and order:find("50  Lingering Rage 5/5"), "level by level list")
  -- a full built-in build: adding one more is refused, and no copy is made
  local before = #T.BuildsForClass("WARRIOR")
  Btn("Mortal Strike"):GetScript("OnClick")(Btn("Mortal Strike"), "LeftButton")
  check(#T.BuildsForClass("WARRIOR") == before and (P.debug.status() or ""):find("more than 51"), "can't go past 51 points")
  -- a new build of your own
  P.debug.ui.new:GetScript("OnClick")(P.debug.ui.new)
  check(P.Selected() and P.Selected().name == "My build" and #P.Selected().picks == 0, "New makes an empty build")
  local rend = Btn("Improved Rend")
  for _ = 1, 3 do rend:GetScript("OnClick")(rend, "LeftButton") end
  check(#P.Selected().picks == 3, "three clicks, three points")
  local dw = Btn("Deep Wounds")
  dw:GetScript("OnClick")(dw, "LeftButton")
  check(#P.Selected().picks == 3 and (P.debug.status() or ""):find("needs 10 points in Arms"), "Deep Wounds refused: " .. tostring(P.debug.status()))
  rend:GetScript("OnClick")(rend, "RightButton")
  check(#P.Selected().picks == 2, "right-click takes one back")
  -- changing a built-in build makes your own copy
  P.Select("Warrior - Fury")
  local hs = Btn("Improved Heroic Strike")
  P.debug.ui.undo:GetScript("OnClick")(P.debug.ui.undo)
  check(P.Selected().name == "My Fury build" and #P.Selected().picks == 50 and #T.GetBuild("Warrior - Fury").picks == 51,
    "Undo on Tactara's build edits your copy: " .. tostring(P.Selected().name))
  hs:GetScript("OnClick")(hs, "LeftButton")
  check(#P.Selected().picks == 51 and P.Selected().picks[51] == "Improved Heroic Strike", "and you can finish it your way")
  -- share and import
  local copied, copyOpts
  local realCopy = ns.ShowCopyText
  ns.ShowCopyText = function(_, text, opts) copied, copyOpts = text, opts end
  P.debug.ui.share:GetScript("OnClick")(P.debug.ui.share)
  check(copied and copied:find("name: My Fury build") and copied:find("order:") and copied:find("Dual Wield Specialization 5"), "Share gives the build as text")
  P.debug.ui.import:GetScript("OnClick")(P.debug.ui.import)
  check(copyOpts and copyOpts.editable and copyOpts.onAccept, "Import opens a box to paste into")
  local okI = copyOpts and copyOpts.onAccept(T.Export(T.GetBuild("Warrior - Protection")))
  check(okI and P.Selected().name == "Warrior - Protection 2" and #P.Selected().picks == 51, "imported build saved: " .. tostring(P.Selected().name))
  check(copyOpts.onAccept("hello") == false, "junk isn't imported")
  ns.ShowCopyText = realCopy
  -- use it, then learn from the window
  P.debug.ui.use:GetScript("OnClick")(P.debug.ui.use)
  check(T.ActiveBuild().name == "Warrior - Protection 2", "Use this build")
  local learnCalls = {}
  local realLearn = T.Learn
  T.Learn = function(n) learnCalls[#learnCalls + 1] = n; return {}, nil end
  P.debug.ui.learn:GetScript("OnClick")(P.debug.ui.learn)
  P.debug.ui.learnAll:GetScript("OnClick")(P.debug.ui.learnAll)
  T.Learn = realLearn
  check(learnCalls[1] == 1 and learnCalls[2] == "all", "Learn next / Learn all buttons")
  -- rename and delete your build
  P.debug.ui.name:SetText("Prot (mine)")
  P.debug.ui.name:GetScript("OnEnterPressed")(P.debug.ui.name)
  check(P.Selected().name == "Prot (mine)" and TactaraCharDB.talentBuild == "Prot (mine)", "rename keeps it in use")
  local del = P.debug.ui.delete
  del:GetScript("OnClick")(del)
  del:GetScript("OnClick")(del)
  check(not T.GetBuild("Prot (mine)") and TactaraCharDB.talentBuild == nil, "delete asks once, then deletes")
  -- slash commands and the minimap shortcut
  local toggled = 0
  local realToggle = P.Toggle
  P.Toggle = function() toggled = toggled + 1 end
  SlashCmdList.TACTARA("talents")
  IsShiftKeyDown = function() return true end
  ns.LauncherClick("LeftButton")
  IsShiftKeyDown = nil
  P.Toggle = realToggle
  check(toggled == 2, "/tac talents and shift-click open the planner")
  chat = {}
  SlashCmdList.TACTARA("talents auto")
  check(TactaraCharDB.talentAutoLearn == true and table.concat(chat, " "):find("on"), "/tac talents auto")
  SlashCmdList.TACTARA("talents auto")
  check(not TactaraCharDB.talentAutoLearn, "/tac talents auto again: off")
end


-- start a build from the talents you have, and the button in the game's talent window
do
  local T, P = ns.Talents, ns.TalentPlanner
  local tree = T.ReadTree()
  local b = P.FromMyTalents()
  local sim = b and T.Simulate(b.picks, tree)
  check(b and b.name == "My talents" and #b.picks == tree.spent and sim.ok,
    ("Start from my talents: %s points, legal %s"):format(tostring(b and #b.picks), tostring(sim and sim.ok)))
  check(P.Selected() and P.Selected().name == "My talents", "and it's selected to keep planning")
  local mixed = { ["Improved Heroic Strike"] = true, ["Improved Bloodrage"] = true }
  local found = 0
  for _, p in ipairs(b and b.picks or {}) do if mixed[p] then found = found + 1 end end
  check(found >= 2, "it keeps points that aren't in any Tactara build")

  local tf = CreateFrame("Frame", "StubTalentsFrame")
  tf.GetTalentButtonByNodeID = function() return nil end
  PlayerSpellsFrame = { TalentsFrame = tf }
  T.HandleEvent("ADDON_LOADED", "Blizzard_PlayerSpells")
  local wb = frames.TactaraTalentWindowButton
  check(wb and wb:IsShown() and wb._text == "Tactara planner", "planner button in the talent window")
  local toggled = 0
  local realToggle = P.Toggle
  P.Toggle = function() toggled = toggled + 1 end
  if wb then wb:GetScript("OnClick")(wb) end
  P.Toggle = realToggle
  check(toggled == 1, "the button opens the planner")
  check(wb and pcall(wb:GetScript("OnEnter"), wb), "button tooltip")
  TactaraCharDB.talentButton = false
  T.UpdateWindowButton()
  check(wb and not wb:IsShown(), "the button can be turned off")
  TactaraCharDB.talentButton = nil
  T.UpdateWindowButton()
  check(wb and wb:IsShown(), "and back on")
  PlayerSpellsFrame = nil
end


-- the other classes' real trees: odd positions and stray talents in the game data
do
  local T = ns.Talents
  local realCT, realTraits, realClass = C_ClassTalents, C_Traits, UnitClass
  local function Install(fix)
    local byId, order = {}, {}
    for _, n in ipairs(fix) do byId[n.id] = n; order[#order + 1] = n.id end
    UnitClass = function() return fix.class, fix.class, 1 end
    C_ClassTalents = { GetActiveConfigID = function() return 1 end, CanChangeTalents = function() return true, true end }
    C_Traits = {
      GetConfigInfo = function() return { treeIDs = { 1 } } end,
      GetTreeNodes = function() return order end,
      GetNodeInfo = function(_, id)
        local n = byId[id]
        local edges = {}
        for _, t in ipairs(n.to) do edges[#edges + 1] = { targetNode = t } end
        return { ID = id, posX = n.x, posY = n.y, maxRanks = n.max, ranksPurchased = n.rank, entryIDs = { id }, visibleEdges = edges, subTreeID = 0 }
      end,
      GetEntryInfo = function(_, id) return { definitionID = id, maxRanks = byId[id].max } end,
      GetDefinitionInfo = function(id) return { spellID = byId[id].spell, overrideName = byId[id].name } end,
      GetTreeCurrencyInfo = function() return { { maxQuantity = 0 } } end,
    }
  end
  local expect = {
    shaman = { count = 50, names = { "Elemental", "Enhancement", "Restoration" } },
    warlock = { count = 52, names = { "Affliction", "Demonology", "Destruction" } },
    priest = { count = 52, names = { "Discipline", "Holy", "Shadow" } },   -- 53 in the data, one stray
    warrior = { count = 53, names = { "Arms", "Fury", "Protection" } },
    rogue = { count = 54, names = { "Assassination", "Combat", "Subtlety" } },
    mage = { count = 53, names = { "Arcane", "Fire", "Frost" } },
    druid = { count = 52, names = { "Balance", "Feral", "Restoration" } },
    paladin = { count = 51, names = { "Holy", "Protection", "Retribution" } },
    hunter = { count = 50, names = { "Beast Mastery", "Marksmanship", "Survival" } },   -- 52 in the data, two strays
  }
  for class, want in pairs(expect) do
    local fix = dofile(root .. "/../tests/talent_fixtures/" .. class .. ".lua")
    Install(fix)
    local tree, why = T.ReadTree()
    check(tree ~= nil, class .. " tree reads: " .. tostring(why))
    if tree then
      check(#tree.list == want.count, ("%s: %d talents (%d)"):format(class, want.count, #tree.list))
      local got = {}
      for i, tr in ipairs(tree.trees) do got[i] = tr.name end
      check(table.concat(got, "/") == table.concat(want.names, "/"), class .. " trees: " .. table.concat(got, "/"))
      local maxRow, maxCol = 0, 0
      for _, tr in ipairs(tree.trees) do maxRow = math.max(maxRow, tr.rows); maxCol = math.max(maxCol, tr.cols) end
      check(maxRow == 7 and maxCol <= 4, ("%s: 7 rows, at most 4 columns (%d, %d)"):format(class, maxRow, maxCol))
      -- every 31-point talent is on the bottom row, with one arrow at most
      -- (Moonkin Form has none), and every talent can be reached
      for _, node in ipairs(tree.list) do
        if node.row == 7 then check(#node.from <= 1, class .. ": " .. node.name .. " on the bottom row has one arrow at most") end
      end
      check(T.Simulate(T.FromCurrent(tree), tree).ok, class .. ": empty tree is fine")
    end
  end
  -- Tactara's builds for every class: legal on that class's real tree, 51
  -- points, and the split their source line says
  for class in pairs(expect) do
    Install(dofile(root .. "/../tests/talent_fixtures/" .. class .. ".lua"))
    local tree = T.ReadTree()
    local builds = {}
    for _, b in ipairs(T.BuildsForClass(class:upper())) do
      if T.IsBuiltin(b.name) then builds[#builds + 1] = b end
    end
    local leveling, at60 = 0, 0
    for _, b in ipairs(builds) do if T.IsLevel60(b) then at60 = at60 + 1 else leveling = leveling + 1 end end
    check(leveling == 3 and at60 == (class == "druid" and 4 or 3),
      ("%s: three leveling builds and %d level 60 (%d, %d)"):format(class, class == "druid" and 4 or 3, leveling, at60))
    for _, b in ipairs(builds) do
      local sim = T.Simulate(b.picks, tree)
      check(sim.ok and sim.total == 51, ("%s is legal with 51 points: %s"):format(b.name,
        sim.firstError and (sim.firstError.level .. " " .. sim.firstError.name .. ": " .. sim.firstError.err) or tostring(sim.total)))
      local want = (b.source or ""):match("%((%d+/%d+/%d+)%)")
      check(want and T.Split(b, tree) == want, ("%s split %s (source says %s)"):format(b.name, T.Split(b, tree), tostring(want)))
      local main = 0
      for t, tr in ipairs(tree.trees) do if tr.name == b.tree then main = sim.perTree[t] or 0 end end
      -- every build's tree has the most points; leveling builds go 31 deep,
      -- except Icy Veins' Enhancement build since November 13 (29: Mana talents
      -- in Restoration and Elemental instead of Rage of the Farseer)
      local most = 0
      for _, n in pairs(sim.perTree) do most = math.max(most, n) end
      check(main == most, ("%s: most points in %s (%d)"):format(b.name, tostring(b.tree), main))
      if T.IsLevel60(b) then
        check(b.name:find("%(level 60%)$"), b.name .. ": level 60 in the name")
      elseif b.name ~= "Shaman - Enhancement" then
        check(main >= 31, ("%s: 31+ points in %s (%d)"):format(b.name, tostring(b.tree), main))
      end
    end
  end
  -- Warlock: talents a few units off the grid still share a row
  Install(dofile(root .. "/../tests/talent_fixtures/warlock.lua"))
  local w = T.ReadTree()
  local function N(t, name) return t.byName[name:lower()] end
  check(N(w, "Improved Life Tap").row == 1 and N(w, "Suppression").row == 1 and N(w, "Amplify Curse").row == 3,
    "Warlock: Improved Life Tap (2120) and Amplify Curse (3320) are on their rows")
  check(T.Simulate({ "Suppression" }, w).ok, "Warlock: Suppression needs no points first")
  check(N(w, "Amplify Curse").col == 3 and N(w, "Curse of Exhaustion").from[1] == N(w, "Amplify Curse").id, "Warlock: Amplify Curse column and arrow")
  -- Priest: the stray second Holy Specialization is ignored
  Install(dofile(root .. "/../tests/talent_fixtures/priest.lua"))
  local p = T.ReadTree()
  check(N(p, "Holy Specialization").id == 110855 and N(p, "Holy Specialization").row == 1 and p.trees[N(p, "Holy Specialization").tree].name == "Holy",
    "Priest: Holy Specialization is the real one, row 1 of Holy")
  check(not p.nodes[105865], "Priest: the stray copy isn't on the trees")
  check(T.Simulate({ "Holy Specialization", "Holy Specialization" }, p).ok, "Priest: Holy Specialization can be taken")
  -- Hunter: the stray second Lightning Reflexes, the far-off Improved Serpent
  -- Sting and the arrow back up from Bestial Wrath are left out
  Install(dofile(root .. "/../tests/talent_fixtures/hunter.lua"))
  local h = T.ReadTree()
  check(N(h, "Lightning Reflexes").id == 110859 and not h.nodes[104982] and not h.nodes[105003],
    "Hunter: strays left out")
  check(#N(h, "Intimidation").from == 1 and N(h, "Intimidation").from[1] == N(h, "Bestial Swiftness").id
    and N(h, "Bestial Wrath").from[1] == N(h, "Intimidation").id and #N(h, "Bestial Wrath").to == 0,
    "Hunter: Bestial Swiftness > Intimidation > Bestial Wrath, no arrow back up")
  local bm = {}
  local function take(name, n) for _ = 1, n do bm[#bm + 1] = name end end
  take("Endurance Training", 5); take("Improved Aspect of the Monkey", 3); take("Focused Fire", 2)
  take("Bestial Swiftness", 1); take("Unleashed Fury", 5); take("Ferocity", 5); take("Spirit Bond", 2)
  take("Intimidation", 1); take("Bestial Discipline", 2); take("Frenzy", 5); take("Bestial Wrath", 1)
  local sim = T.Simulate(bm, h)
  check(sim.ok, "Hunter: Bestial Wrath can be taken: " .. tostring(sim.firstError and sim.firstError.err))
  -- Paladin: Holy Shock's arrow across its own row to Boundless Light counts
  Install(dofile(root .. "/../tests/talent_fixtures/paladin.lua"))
  local pal = T.ReadTree()
  check(N(pal, "Boundless Light").from[1] == N(pal, "Holy Shock").id, "Paladin: Holy Shock > Boundless Light, same row")
  -- Druid: Moonkin Form has no arrow
  Install(dofile(root .. "/../tests/talent_fixtures/druid.lua"))
  local dr = T.ReadTree()
  check(#N(dr, "Moonkin Form").from == 0 and N(dr, "Moonkin Form").row == 7, "Druid: Moonkin Form, bottom row, no arrow")
  C_ClassTalents, C_Traits, UnitClass = realCT, realTraits, realClass
end


-- when Tactara updates a build you're following: you're asked, never switched
do
  local T, P = ns.Talents, ns.TalentPlanner
  local function Reg(order, notes)
    return ns.RegisterTalentBuild("name: Warrior - Update Test\nclass: WARRIOR\ntree: Arms\n"
      .. (notes and ("notes: " .. notes .. "\n") or "") .. "order:\n" .. order)
  end
  local function Count()
    local n = 0
    for _, b in ipairs(T.BuildsForClass("WARRIOR")) do if b.name == "Warrior - Update Test" then n = n + 1 end end
    return n
  end
  Reg("Improved Rend 3\nDeflection 5\nImproved Overpower 2")
  T.SetActive("Warrior - Update Test")
  check(TactaraCharDB.talentBuildText and not T.ActiveBuild().outdated, "picking a build remembers its version")
  TactaraCharDB.talentBuildText = nil
  check(not T.ActiveBuild().outdated and TactaraCharDB.talentBuildText, "picked before 0.14: remembered quietly, no question")
  Reg("Improved Rend 3\nDeflection 5\nImproved Overpower 2", "reworded")
  check(not T.ActiveBuild().outdated and Count() == 1, "a wording change isn't an update, and the build isn't listed twice")
  Reg("Improved Rend 3\nDeflection 4\nImproved Tactical Mastery 3")
  local a = T.ActiveBuild()
  check(a.outdated and a.picks[8] == "Deflection" and a.newer.picks[8] == "Improved Tactical Mastery" and Count() == 1,
    "after an update you keep following the version you picked")

  -- the question
  local shown
  StaticPopupDialogs = {}
  StaticPopup_Show = function(which, text) shown = { which = which, text = text } end
  inCombat = true
  T.PromptUpdate()
  check(shown == nil, "not asked in combat")
  inCombat = false
  chat = {}
  T.HandleEvent("PLAYER_REGEN_ENABLED")
  check(shown and shown.which == "TACTARA_BUILD_UPDATE", "asked once the fight is over")
  local text = shown and shown.text or ""
  check(text:find("From level 17 it takes Improved Tactical Mastery %(yours: Deflection%)"), "says where it changed: " .. text)
  check(text:find("would need a respec"), "and whether it fits your talents")
  check(table.concat(chat, " "):find("still following your version"), "and a line in chat")
  local dlg = StaticPopupDialogs.TACTARA_BUILD_UPDATE
  check(dlg and dlg.button1 == "Switch" and dlg.button2 == "Later" and dlg.button3 == "Keep mine" and not dlg.OnCancel,
    "Switch / Later / Keep mine, and Later (or Escape) changes nothing")

  -- the planner shows your version with the choice
  P.Select("Warrior - Update Test")
  check(P.Selected().outdated and P.debug.ui.use._text == "Switch to update" and P.debug.ui.keep:IsShown(),
    "planner: your version, with Switch to update and Keep mine")
  -- what the update changes is marked on the trees: yours has Deflection 5 and
  -- Improved Overpower 2, the update Deflection 4 and Improved Tactical Mastery 3
  local function Mark(name)
    for _, b in ipairs(P.debug.buttons) do
      if b.node and b.node.name == name and b:IsShown() then return b.change:GetText(), b.newPoints end
    end
  end
  check(Mark("Improved Tactical Mastery") == "|cff40ff40+3|r" and Mark("Improved Overpower") == "|cffff5050-2|r"
    and Mark("Deflection") == "|cffff5050-1|r" and Mark("Improved Rend") == "" and select(2, Mark("Improved Rend")) == nil,
    "update marks: +3, -2, -1, nothing: " .. tostring(Mark("Improved Tactical Mastery")) .. " " .. tostring(Mark("Improved Overpower")) .. " " .. tostring(Mark("Deflection")))
  check(P.debug.ui.info:GetText():find("show what the update changes", 1, true), "and the text says what + and - are")
  P.SetViewLevel(16)
  check(Mark("Improved Tactical Mastery") == "" and Mark("Deflection") == "", "at level 16 both versions are the same")
  P.SetViewLevel(nil)

  -- Switch
  dlg.OnAccept()
  a = T.ActiveBuild()
  check(not a.outdated and a.picks[8] == "Improved Tactical Mastery", "Switch follows the new version")

  -- Keep mine (after the next update)
  Reg("Improved Rend 3\nDeflection 3\nImproved Overpower 2")
  shown = nil
  T.PromptUpdate()
  check(shown ~= nil, "asked about the next update too")
  P.Select("Warrior - Update Test")
  P.debug.ui.keep:GetScript("OnClick")(P.debug.ui.keep)
  a = T.ActiveBuild()
  check(a and not a.builtin and a.name == "Warrior - Update Test (kept)" and a.picks[8] == "Improved Tactical Mastery",
    "Keep mine saves your version as your own build: " .. tostring(a and a.name))
  check(P.Selected().name == "Warrior - Update Test (kept)", "and the planner shows it")
  shown = nil
  T.PromptUpdate()
  check(shown == nil, "no more questions about that build")
  StaticPopupDialogs, StaticPopup_Show = nil, nil
  T.DeleteCustom("Warrior - Update Test (kept)")
end


-- first time on a character: one question about the talent planner
do
  local T, P = ns.Talents, ns.TalentPlanner
  local shown
  StaticPopupDialogs = {}
  StaticPopup_Show = function(which, text) shown = { which = which, text = text } end
  local realLevel, realShow = UnitLevel, P.Show
  local level, opened = 5, 0
  UnitLevel = function() return level end
  P.Show = function() opened = opened + 1 end
  TactaraCharDB.talentBuild, TactaraCharDB.talentBuildText = nil, nil
  TactaraCharDB.welcomeDone, TactaraCharDB.welcomeAt10, TactaraDB.welcomeOff = nil, nil, nil

  inCombat = true
  T.Welcome()
  check(shown == nil, "welcome waits for the fight to end")
  inCombat = false
  T.HandleEvent("PLAYER_REGEN_ENABLED")
  check(shown and shown.which == "TACTARA_WELCOME" and shown.text:find("first talent point comes at level 10"), "level 5: asked, mentions level 10")
  local d = StaticPopupDialogs.TACTARA_WELCOME
  check(d.button1 == "Open planner" and d.button2 == "At level 10" and d.button3 == "No thanks", "Open planner / At level 10 / No thanks")
  d.OnCancel()   -- At level 10 (Escape does the same)
  check(TactaraCharDB.welcomeDone and TactaraCharDB.welcomeAt10, "At level 10 is remembered")
  shown = nil
  T.Welcome()
  check(shown == nil, "asked only once per character")
  T.HandleEvent("PLAYER_LEVEL_UP", 9)
  check(shown == nil, "not at level 9")
  T.HandleEvent("PLAYER_LEVEL_UP", 10)
  runTimers()
  check(shown and shown.which == "TACTARA_WELCOME_10" and shown.text:find("first talent point"), "asked again at level 10")
  StaticPopupDialogs.TACTARA_WELCOME_10.OnAccept()
  check(opened == 1 and TactaraCharDB.welcomeAt10 == nil, "and it opens the planner")

  level, shown = 12, nil
  TactaraCharDB.welcomeDone = nil
  T.Welcome()
  d = StaticPopupDialogs.TACTARA_WELCOME
  check(shown and shown.text:find("Pick a talent build") and d.button2 == "Later" and d.OnCancel == nil, "level 12: Open planner / Later / No thanks")
  check(not TactaraCharDB.welcomeDone, "Later asks again next login")
  d.OnAlt()
  check(TactaraCharDB.welcomeDone, "No thanks: never again on this character")
  TactaraCharDB.welcomeDone = nil
  T.Welcome()
  StaticPopupDialogs.TACTARA_WELCOME.OnAccept()
  check(opened == 2 and TactaraCharDB.welcomeDone, "Open planner opens it and counts as answered")

  TactaraCharDB.welcomeDone, shown = nil, nil
  T.SetActive("Warrior - Arms")
  T.Welcome()
  check(shown == nil, "not asked when you already follow a build")
  TactaraCharDB.talentBuild, TactaraCharDB.talentBuildText = nil, nil
  TactaraDB.welcomeOff = true
  T.Welcome()
  check(shown == nil, "not asked when turned off for all characters")
  TactaraDB.welcomeOff, TactaraCharDB.welcomeDone = nil, true
  UnitLevel, P.Show = realLevel, realShow
  StaticPopupDialogs, StaticPopup_Show = nil, nil
end


-- level 60: Tactara's level 60 build for your spec, asked about once
do
  local T, P = ns.Talents, ns.TalentPlanner
  local shown
  StaticPopupDialogs = {}
  StaticPopup_Show = function(which, text) shown = { which = which, text = text } end
  local realLevel, realShow, realSelect, realClass, realActive = UnitLevel, P.Show, P.Select, ns.GetClassToken, ns.activeName
  local level, opened, picked = 59, 0, nil
  UnitLevel = function() return level end
  P.Show = function() opened = opened + 1 end
  P.Select = function(name) picked = name end
  TactaraCharDB.level60Asked = nil
  T.SetActive("Warrior - Arms")
  check(T.IsLevel60(T.GetBuild("Warrior - Arms (level 60)")) and not T.IsLevel60(T.GetBuild("Warrior - Arms")), "level 60 builds are marked")
  check(T.Level60For().name == "Warrior - Arms (level 60)", "Arms leveling -> Arms level 60")
  T.AskLevel60()
  check(shown == nil, "not before 60")
  level = 60
  inCombat = true
  T.AskLevel60()
  check(shown == nil and not TactaraCharDB.level60Asked, "waits for the fight to end")
  inCombat = false
  T.HandleEvent("PLAYER_REGEN_ENABLED")
  check(shown and shown.which == "TACTARA_LEVEL60" and shown.text:find("Warrior %- Arms %(level 60%)") and shown.text:find("class trainer"),
    "at 60: names the build and the respec")
  local d = StaticPopupDialogs.TACTARA_LEVEL60
  check(d.button1 == "Open planner" and d.button2 == "No thanks" and d.button3 == nil, "Open planner / No thanks")
  d.OnAccept()
  check(opened == 1 and picked == "Warrior - Arms (level 60)", "Open planner shows that build")
  check(TactaraCharDB.talentBuild == "Warrior - Arms", "nothing switched by itself")
  shown = nil
  T.AskLevel60()
  check(shown == nil, "asked once per character")
  TactaraCharDB.level60Asked = nil
  T.HandleEvent("PLAYER_LEVEL_UP", 60)
  runTimers()
  check(shown and shown.which == "TACTARA_LEVEL60", "asked when you reach 60")
  shown = nil
  TactaraCharDB.level60Asked = nil
  T.SetActive("Warrior - Fury (level 60)")
  T.AskLevel60()
  check(shown == nil, "not asked when you already follow a level 60 build")
  -- Feral: Cat or Bear by your rotation
  ns.GetClassToken = function() return "DRUID" end
  T.SetActive("Druid - Feral")
  ns.activeName = "Druid - Feral (Bear)"
  check(T.Level60For().name == "Druid - Feral Bear (level 60)", "bear rotation -> Bear build")
  ns.activeName = "Druid - Feral (Cat)"
  check(T.Level60For().name == "Druid - Feral Cat (level 60)", "cat rotation -> Cat build")
  ns.GetClassToken = realClass
  ns.activeName = realActive
  -- the planner groups the list
  P.Show, P.Select = realShow, realSelect
  T.SetActive("Warrior - Arms")
  P.Show()
  P.Select("Warrior - Arms (level 60)")
  local list = table.concat(P.listText, ",")
  check(list:find("^%[Leveling%],Arms,Fury,Protection,Update Test,%[Level 60%],Arms %(level 60%),Fury %(level 60%),Protection %(level 60%),%[Yours%]"),
    "planner list: leveling, then level 60: " .. list)
  local ui = P.debug.ui
  check(ui.orderTitle:GetText() == "Point by point (level 60)" and ui.info:GetText():find("For level 60%."), "level 60 build: numbered by point, says it's for 60: " .. tostring(ui.info:GetText()))
  -- the icons count points like the list does; the split is written once
  local function IconNumber(name)
    for _, b in ipairs(P.debug.buttons) do
      if b.node and b.node.name == name and b:IsShown() then return b.first:GetText(), b end
    end
  end
  check(IconNumber("Improved Heroic Strike") == "1" and IconNumber("Mortal Strike") == "32", "level 60 build: icons count points ("
    .. tostring(IconNumber("Improved Heroic Strike")) .. ", " .. tostring(IconNumber("Mortal Strike")) .. ")")
  local _, splits = ui.info:GetText():gsub("32/17/2", "")
  check(splits == 1 and ui.info:GetText():find('"Mortal Strike Two Handed", ', 1, true), "the split is shown once: " .. ui.info:GetText())
  check(not ui.level:IsShown(), "no level slider for a level 60 build")
  check((select(2, IconNumber("Mortal Strike"))).change:GetText() == "", "no update marks without an update")
  P.Select("Warrior - Arms")
  check(IconNumber("Improved Rend") == "10" and IconNumber("Mortal Strike") == "40", "leveling build: icons count levels")
  -- the level slider
  local function Rank(name) local _, b = IconNumber(name); return b.rank:GetText(), b.inView end
  check(ui.level:IsShown() and ui.levelLabel:GetText() == "Whole build" and select(2, Rank("Mortal Strike")) == 1, "slider: starts at the whole build")
  ui.level:GetScript("OnValueChanged")(ui.level, 25)
  local rank, inView = Rank("Deep Wounds")
  check(P.ViewLevel() == 25 and ui.levelLabel:GetText():find("25") and inView == 2 and rank:find("2/3"), "level 25: Deep Wounds 2/3: " .. tostring(rank))
  check(select(2, Rank("Mortal Strike")) == 0 and Rank("Mortal Strike") == "" and IconNumber("Mortal Strike") == "|cff99999940|r",
    "level 25: Mortal Strike still to come, at 40: " .. tostring(IconNumber("Mortal Strike")))
  check(ui.orderText:GetText():find("|cff77777726  ", 1, true) and not ui.orderText:GetText():find("|cff77777725  ", 1, true), "list: levels after 25 are grey")
  -- it highlights the talent taken at that level, not your next point (25:
  -- Spearing Strike; next for this character: Improved Rend)
  local function Marked()
    local out = {}
    for _, b in ipairs(P.debug.buttons) do if b:IsShown() and b.marked then out[#out + 1] = b.node.name end end
    return table.concat(out, ",")
  end
  check(Marked() == "Spearing Strike" and ui.orderText:GetText():find("|cff4dc0ff25  Spearing Strike 1/1  <|r", 1, true)
    and not ui.orderText:GetText():find("< next", 1, true), "level 25: Spearing Strike is the one highlighted: " .. Marked())
  ui.level:GetScript("OnMouseWheel")(ui.level, -1)
  check(P.ViewLevel() == 24, "mouse wheel: one level")
  check(Marked() == "Deep Wounds", "level 24: Deep Wounds: " .. Marked())
  P.SetViewLevel(3)
  check(P.ViewLevel() == 10, "not below 10")
  P.SetViewLevel(60)
  check(P.ViewLevel() == nil and select(2, Rank("Mortal Strike")) == 1, "60 is the whole build")
  local nextUp = T.Progress(T.ActiveBuild(), P.tree).next
  check(Marked() == nextUp.node.name and ui.orderText:GetText():find("< next", 1, true), "whole build: your next point again: " .. Marked())
  -- adding a point goes back to the whole build, so you see it
  local mine = T.SaveCustom({ name = "Slider Test", class = "WARRIOR", picks = { "Deflection" } })
  P.Select(mine.name)
  P.SetViewLevel(10)
  local _, btn = IconNumber("Improved Rend")
  P.AddPoint(btn.node)
  check(P.ViewLevel() == nil and #P.Selected().picks == 2, "adding a point shows the whole build")
  T.DeleteCustom("Slider Test")
  P.Select("Warrior - Arms (level 60)")
  -- the Rotations button opens the rotation window, whose Talents button comes back
  ui.rotations:GetScript("OnClick")(ui.rotations)
  check(not TactaraTalentPlanner:IsShown() and TactaraEditor:IsShown(), "Rotations: planner closes, rotation window opens")
  ns.Editor.buttons.talents:GetScript("OnClick")(ns.Editor.buttons.talents)
  check(TactaraTalentPlanner:IsShown() and not TactaraEditor:IsShown() and P.Selected().name == "Warrior - Arms (level 60)",
    "Talents: back to the planner, on the same build")
  -- the text about the build sits under the trees and fits there, for every
  -- build of every class, even with both notices above it
  check(P.INFO_TOP <= P.TREES_TOP - 20 - 7 * 44 + 10 and P.INFO_TOP - P.INFO_HEIGHT >= -508, "build text: between the trees and the talent points line")
  local function Rows(text)        -- about 100 characters fit on a line
    local n = 0
    for line in (text .. "\n"):gmatch("(.-)\n") do n = n + math.max(1, math.ceil(#line / 100)) end
    return n
  end
  local notices = "Tactara has updated this build. You're still following your version. On the trees, + and - show what the update changes.\n"
    .. "For level 60. Your talents don't fit it: unlearn them at your class trainer (it costs gold), then use this build and click Learn all.\n"
  local seenBuilds, tooLong = 0, {}
  for _, c in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    for _, b in ipairs(T.BuildsForClass(c)) do
      if b.builtin then
        seenBuilds = seenBuilds + 1
        local text = notices .. "51 points (31/19/1)  |  " .. (b.source or "") .. "\n" .. (b.notes or "")
        if Rows(text) * 12 > P.INFO_HEIGHT then tooLong[#tooLong + 1] = b.name .. " (" .. Rows(text) .. " lines)" end
      end
    end
  end
  check(seenBuilds >= 55 and #tooLong == 0, "build text fits for all " .. seenBuilds .. " builds: " .. table.concat(tooLong, ", "))
  ui.copy:GetScript("OnClick")(ui.copy)
  local copied = P.Selected()
  check(copied and not copied.builtin and T.IsLevel60(copied) and copied.name == "Warrior - Arms (level 60) 2", "a copy of a level 60 build stays level 60: " .. tostring(copied and copied.name))
  check(table.concat(P.listText, ","):find("%[Yours%].*Warrior %- Arms %(level 60%) 2"), "and is listed under Yours")
  T.DeleteCustom(copied.name)
  P.Select("Warrior - Arms")
  check(ui.orderTitle:GetText() == "Level by level", "leveling build: level by level")
  TactaraCharDB.level60Asked = true
  UnitLevel = realLevel
  StaticPopupDialogs, StaticPopup_Show = nil, nil
end


-- what's new after an update, and the key question on a character with no key
do
  local W, T = ns.Welcome, ns.Talents
  -- the in-game copy matches CHANGELOG.md (run tests/make_whats_new.py after editing it)
  local log = io.open(root .. "/../CHANGELOG.md"):read("a")
  local secs, cur = {}, nil
  for line in (log .. "\n"):gmatch("([^\n]*)\n") do
    local v = line:match("^## (%d+%.%d+%.%d+)%s*$")
    if v then cur = { version = v, lines = {} }; secs[#secs + 1] = cur
    elseif cur and line:match("%S") then cur.lines[#cur.lines + 1] = (line:gsub("%s+$", "")) end
  end
  local same = #ns.WHATS_NEW == 3
  for i, s in ipairs(ns.WHATS_NEW) do
    same = same and secs[i] and secs[i].version == s.version and table.concat(secs[i].lines, "\n") == table.concat(s.lines, "\n")
  end
  check(same, "WhatsNew.lua matches the newest CHANGELOG.md sections (run tests/make_whats_new.py)")
  check(ns.WHATS_NEW[1].version == ns.VERSION, "the changelog has a section for " .. ns.VERSION)

  check(W.Newer("0.16.0", "0.15.0") and W.Newer("0.16.1", "0.16.0") and W.Newer("1.0.0", "0.99.9")
    and not W.Newer("0.15.0", "0.15.0") and not W.Newer("0.9.0", "0.10.0"), "versions compare by number")
  check(W.Format("- **Learn all:** use `/tac new` now") == "• |cffffd100Learn all:|r use |cffffd100/tac new|r now"
    and W.Format("  - nested") == "      - nested", "changelog markdown as game text")

  -- once per update
  local realFresh, realPrev = ns.freshInstall, ns.previousVersion
  TactaraDB.whatsNewSeen, TactaraDB.whatsNewOff = nil, nil
  ns.freshInstall, ns.previousVersion = true, nil
  check(W.CheckWhatsNew() == false and TactaraDB.whatsNewSeen == ns.VERSION, "fresh install: nothing to show")
  TactaraDB.whatsNewSeen = nil
  ns.freshInstall, ns.previousVersion = false, ns.WHATS_NEW[3].version
  inCombat = true
  check(W.CheckWhatsNew() == false and TactaraDB.whatsNewSeen == nil, "waits for the fight to end")
  inCombat = false
  W.HandleEvent("PLAYER_REGEN_ENABLED")
  local body = W.frame and W.frame.body:GetText() or ""
  check(W.frame and W.frame:IsShown() and body:find("Tactara " .. ns.WHATS_NEW[1].version, 1, true)
    and body:find("Tactara " .. ns.WHATS_NEW[2].version, 1, true) and not body:find("Tactara " .. ns.WHATS_NEW[3].version, 1, true),
    "shows every version since the one you had: " .. body:sub(1, 80))
  check(TactaraDB.whatsNewSeen == ns.VERSION, "and remembers it")
  check(W.frame.title:GetText():find("^|cff4fc3f7Tactara|r ") and W.frame.tactaraLogo
    and W.frame.tactaraLogo._texture == ns.Style.ICON, "title: Tactara in cyan, the logo beside it")
  W.frame:Hide()
  check(W.CheckWhatsNew() == false and not W.frame:IsShown(), "only once")
  TactaraDB.whatsNewSeen, TactaraDB.whatsNewOff = nil, true
  check(W.CheckWhatsNew() == false and not W.frame:IsShown() and TactaraDB.whatsNewSeen == ns.VERSION, "turned off")
  TactaraDB.whatsNewOff = nil
  W.frame.show:SetChecked(false)
  W.frame.show:GetScript("OnClick")(W.frame.show)
  check(TactaraDB.whatsNewOff == true, "the checkbox in the window turns it off")
  W.frame.show:SetChecked(true)
  W.frame.show:GetScript("OnClick")(W.frame.show)
  check(TactaraDB.whatsNewOff == nil, "and back on")
  SlashCmdList.TACTARA("new")
  check(W.frame:IsShown() and W.frame.body:GetText():find("Tactara " .. ns.VERSION, 1, true), "/tac new shows it any time")
  W.frame:Hide()
  ns.freshInstall, ns.previousVersion = realFresh, realPrev

  -- the key window: one-button, AoE and interrupt keys, and Remove
  local shown = {}
  StaticPopupDialogs = {}
  StaticPopup_Show = function(which, text) shown[#shown + 1] = { which = which, text = text } end
  local realBinds, realSettingsKey, realCapture = TactaraCharDB.binds, ns.GetSettingsKey, ns.StartKeyCapture
  local captured
  ns.StartKeyCapture = function(which) captured = which end
  ns.GetSettingsKey = function() return nil end
  TactaraCharDB.binds = { main = "F" }
  TactaraCharDB.keyAsked, TactaraDB.welcomeOff = nil, nil
  check(W.AskKey() == false and not W.keyFrame, "not asked when you have a key")
  TactaraCharDB.binds = {}
  TactaraDB.welcomeOff = true
  check(W.AskKey() == false and not W.keyFrame, "not asked when first-time questions are off")
  TactaraDB.welcomeOff = nil
  inCombat = true
  check(W.AskKey() == false and not W.keyFrame, "never in combat")
  inCombat = false
  W.HandleEvent("PLAYER_REGEN_ENABLED")
  local kf = W.keyFrame
  check(kf and kf:IsShown() and kf.intro:GetText():find("one key"), "asked after the fight: the key window")
  check(kf.keys.main and kf.keys.aoe and kf.keys.interrupt and kf.remove, "three key buttons and Remove")
  check(kf.keys.main:GetText() == "Not set (click)" and kf.keys.aoe:GetText() == "Not set (click)"
    and kf.keys.interrupt:GetText() == "Not set (click)" and kf.remove:GetText() == "Remove", "the buttons say what they do")
  check(kf.done:GetText() == "Done" and kf.no:GetText() == "No thanks", "Done / No thanks")
  check(kf.title:GetText() == "|cff4fc3f7Tactara|r keys" and kf.tactaraLogo, "key window title: the logo and the cyan name")
  check(W.Busy(), "busy while the window is up")
  -- the planner question waits for it
  TactaraCharDB.welcomeDone, TactaraCharDB.talentBuild, TactaraCharDB.talentBuildText = nil, nil, nil
  T.Welcome()
  check(#shown == 0, "the planner question waits for the key window")
  -- pick each key from the window
  kf.keys.main:GetScript("OnClick")(kf.keys.main, "LeftButton")
  check(captured == "main", "One-button key starts picking that key")
  ns.SetTactaraKey("main", "1"); ns.afterKeyCapture()
  check(kf.keys.main:GetText() == "1", "the button shows the new key")
  kf.keys.aoe:GetScript("OnClick")(kf.keys.aoe, "LeftButton")
  check(captured == "aoe", "AoE key")
  ns.SetTactaraKey("aoe", "2"); ns.afterKeyCapture()
  kf.keys.interrupt:GetScript("OnClick")(kf.keys.interrupt, "LeftButton")
  check(captured == "interrupt", "Interrupt key")
  ns.SetTactaraKey("interrupt", "3"); ns.afterKeyCapture()
  check(kf.keys.aoe:GetText() == "2" and kf.keys.interrupt:GetText() == "3", "all three show their keys")
  kf.keys.aoe:GetScript("OnClick")(kf.keys.aoe, "RightButton")
  check(not TactaraCharDB.binds.aoe and kf.keys.aoe:GetText() == "Not set (click)", "right-click clears one key")
  kf.remove:GetScript("OnClick")(kf.remove)
  check(next(TactaraCharDB.binds) == nil and kf.keys.main:GetText() == "Not set (click)", "Remove gives every key back")
  SlashCmdList.TACTARA("bind")   -- keys set elsewhere show up too
  ns.SetTactaraKey("main", "F")
  check(kf.keys.main:GetText() == "F", "a key set with /tac bind shows in the window")
  check(#shown == 0 and W.Busy(), "the planner question still waits")
  kf.done:GetScript("OnClick")(kf.done)
  runTimers()
  check(not kf:IsShown() and TactaraCharDB.keyAsked, "Done with a key: closed, not asked again")
  check(#shown == 1 and shown[1].which == "TACTARA_WELCOME", "then the planner question")
  check(not W.Busy(), "not busy any more")
  kf:GetScript("OnHide")(kf)
  check(#shown == 1, "closing twice does nothing more")
  -- Done with no key, Escape, and No thanks
  shown = {}
  TactaraCharDB.binds, TactaraCharDB.keyAsked = {}, nil
  W.AskKey()
  kf.done:GetScript("OnClick")(kf.done)
  check(not TactaraCharDB.keyAsked and not W.Busy() and not kf:IsShown(), "Done with no key: asked again next time")
  W.AskKey()
  kf:Hide(); kf:GetScript("OnHide")(kf)   -- Escape
  check(not TactaraCharDB.keyAsked and not W.Busy(), "Escape: the same")
  TactaraCharDB.binds = { interrupt = "5" }
  W.AskKey()
  kf.done:GetScript("OnClick")(kf.done)
  check(TactaraCharDB.keyAsked, "any of the three keys counts")
  TactaraCharDB.binds, TactaraCharDB.keyAsked = {}, nil
  chat = {}
  W.AskKey()
  kf.no:GetScript("OnClick")(kf.no)
  check(TactaraCharDB.keyAsked and not kf:IsShown() and table.concat(chat, " "):find("reset keybinds"), "No thanks: not asked again")
  check(W.AskKey() == false and not kf:IsShown(), "and it isn't")
  -- /tac reset keybinds opens it again, whatever you answered, and keeps your keys
  TactaraCharDB.binds = { main = "F" }
  TactaraDB.welcomeOff = true
  SlashCmdList.TACTARA("reset keybinds")
  check(kf:IsShown() and not TactaraCharDB.keyAsked and TactaraCharDB.binds.main == "F" and kf.keys.main:GetText() == "F",
    "/tac reset keybinds: the window again, keys kept")
  kf.done:GetScript("OnClick")(kf.done)
  SlashCmdList.TACTARA("keys")
  check(kf:IsShown(), "/tac keys too")
  kf.done:GetScript("OnClick")(kf.done)
  SlashCmdList.TACTARA("reset keys")
  check(kf:IsShown(), "/tac reset keys too")
  kf.done:GetScript("OnClick")(kf.done)
  inCombat = true
  chat = {}
  SlashCmdList.TACTARA("reset keybinds")
  check(not kf:IsShown() and table.concat(chat, " "):find("out of combat"), "not in combat")
  inCombat = false
  ns.sequenceIndex = 3
  SlashCmdList.TACTARA("reset")
  check(not kf:IsShown(), "plain /tac reset still restarts the sequence, no window")
  runTimers()
  TactaraDB.welcomeOff = nil
  TactaraCharDB.binds, ns.GetSettingsKey, ns.StartKeyCapture = realBinds, realSettingsKey, realCapture
  ns.ApplyBindings()
  TactaraCharDB.welcomeDone, TactaraCharDB.keyAsked = true, true
  StaticPopupDialogs, StaticPopup_Show = nil, nil
end


-- dual spec: each spec keeps its own build and rotation choice
do
  local T = ns.Talents
  local group = 1
  C_SpecializationInfo = { GetActiveSpecGroup = function() return group end }
  TactaraCharDB.specGroup, TactaraCharDB.specs = nil, nil
  T.SetActive("Warrior - Arms")
  TactaraCharDB.active = "Warrior - Arms"
  T.HandleEvent("PLAYER_LOGIN")
  check(TactaraCharDB.specGroup == 1 and TactaraCharDB.talentBuild == "Warrior - Arms", "first time: your build stays with the spec you're in")
  group = 2
  chat = {}
  T.HandleEvent("ACTIVE_TALENT_GROUP_CHANGED")
  check(TactaraCharDB.talentBuild == nil and TactaraCharDB.active == "auto", "secondary spec starts with no build and auto rotation")
  check(table.concat(chat, " "):find("Switched to your secondary spec"), "and says so: " .. table.concat(chat, " | "))
  T.SetActive("Warrior - Protection")
  TactaraCharDB.active = "Warrior - Protection"
  group = 1
  T.HandleEvent("ACTIVE_TALENT_GROUP_CHANGED")
  check(TactaraCharDB.talentBuild == "Warrior - Arms" and TactaraCharDB.active == "Warrior - Arms", "back to primary: its build and rotation come back")
  group = 2
  T.HandleEvent("PLAYER_SPECIALIZATION_CHANGED")
  check(TactaraCharDB.talentBuild == "Warrior - Protection" and TactaraCharDB.active == "Warrior - Protection", "secondary remembered too")
  T.HandleEvent("TRAIT_CONFIG_UPDATED")
  check(TactaraCharDB.talentBuild == "Warrior - Protection", "nothing moves without a real switch")
  -- the glow only shows on your active spec's tab
  ns.TalentTest.setEarned(20)
  local glowed = 0
  local realShow, realHide = ns.ShowButtonGlow, ns.HideButtonGlow
  ns.ShowButtonGlow = function() glowed = glowed + 1 end
  ns.HideButtonGlow = function() end
  local shownConfig = 999
  PlayerSpellsFrame = { TalentsFrame = {
    IsVisible = function() return true end,
    GetConfigID = function() return shownConfig end,
    GetTalentButtonByNodeID = function(_, id) return { id = id } end,
  } }
  T.UpdateTalentWindowGlow()
  check(glowed == 0, "no glow while looking at your other spec's tab")
  shownConfig = 5914191
  T.UpdateTalentWindowGlow()
  check(glowed == 1, "glow on your active spec's tab")
  ns.ShowButtonGlow, ns.HideButtonGlow = realShow, realHide
  PlayerSpellsFrame = nil
  group = 1
  T.HandleEvent("ACTIVE_TALENT_GROUP_CHANGED")
  C_SpecializationInfo = nil
end

-- the same settings on all your characters
do
  local Pr = ns.Profiles
  UnitName = function() return "Zud" end
  GetRealmName = function() return "Forever" end
  TactaraCharDB.binds = { main = "1" }
  Pr.Save()
  local me = TactaraDB.characters["Zud - Forever"]
  check(me and me.class == "WARRIOR" and me.settings.binds.main == "1", "this character's settings are kept for your others")
  check(me.settings.talentBuild == nil and me.settings.active == nil and me.settings.specs == nil, "rotation and talent builds aren't part of them")
  TactaraDB.characters["Alt - Forever"] = { class = "MAGE", level = 30, saved = 999999, settings = {
    binds = { main = "F", aoe = "G" }, helperScale = 1.5, keyIcons = 0, minimapButton = false,
    helperPos = { point = "TOP", relPoint = "TOP", x = 10, y = -50 }, talentAutoLearn = true } }
  local keepBuild, keepActive = TactaraCharDB.talentBuild, TactaraCharDB.active
  local others = Pr.Others()
  check(#others == 1 and others[1].key == "Alt - Forever", "lists your other characters, not this one")
  local w = Pr.ShowCopy()
  check(w and w:IsShown() and w.buttons[1] and w.buttons[1]._text:find("Alt %- Forever") and w.buttons[1]._text:find("Mage"),
    "copy window: " .. tostring(w and w.buttons[1] and w.buttons[1]._text))
  chat = {}
  w.buttons[1]:GetScript("OnClick")(w.buttons[1])
  check(TactaraCharDB.binds.main == "F" and TactaraCharDB.binds.aoe == "G" and TactaraCharDB.helperScale == 1.5
    and TactaraCharDB.keyIcons == 0 and TactaraCharDB.minimapButton == false and TactaraCharDB.talentAutoLearn == true
    and TactaraCharDB.helperPos.point == "TOP", "settings copied")
  check(TactaraCharDB.talentBuild == keepBuild and TactaraCharDB.active == keepActive, "rotation and talent build untouched")
  check(table.concat(chat, " "):find("Copied Tactara settings from Alt %- Forever") and not w:IsShown(), "says so and closes")
  TactaraDB.characters["Alt - Forever"].settings.binds.main = "Z"
  check(TactaraCharDB.binds.main == "F", "a real copy, not linked to the other character")
  TactaraCharDB.keyIcons = 3
  SlashCmdList.TACTARA("copy alt")
  check(TactaraCharDB.keyIcons == 0, "/tac copy alt")
  chat = {}
  SlashCmdList.TACTARA("copy nobody")
  check(table.concat(chat, " "):find("No character called"), "/tac copy with an unknown name")
  -- default for new characters
  SlashCmdList.TACTARA("defaults")
  check(TactaraDB.defaultSettings and TactaraDB.defaultSettings.binds.main == "Z", "/tac defaults saves this character's settings")
  local saved = TactaraCharDB
  TactaraCharDB = nil
  fire("ADDON_LOADED", "Tactara")
  check(ns.startedFromDefault and TactaraCharDB.binds.main == "Z" and TactaraCharDB.keyIcons == 0 and TactaraCharDB.active == "auto"
    and TactaraCharDB.talentBuild == nil, "a new character starts from your defaults")
  TactaraCharDB = saved
  fire("ADDON_LOADED", "Tactara")
  check(ns.startedFromDefault == false, "an existing character isn't touched")
  SlashCmdList.TACTARA("defaults clear")
  check(TactaraDB.defaultSettings == nil, "/tac defaults clear")
  -- The game sometimes gives an empty realm name (seen in 0.19.3: a "Von" entry
  -- next to "Von - <realm>"). Settings stay under the full name.
  TactaraDB.characters["Zud - Forever"] = nil
  TactaraCharDB.charKey = nil
  GetRealmName = function() return "" end
  Pr.Save()
  check(TactaraDB.characters["Zud"] and not TactaraCharDB.charKey, "nothing known yet: saved under the name alone")
  GetRealmName = function() return "Forever" end
  Pr.Save()
  check(TactaraCharDB.charKey == "Zud - Forever" and TactaraDB.characters["Zud - Forever"],
    "the full name is remembered once the realm can be read")
  check(TactaraDB.characters["Zud"] == nil, "and the entry without the realm is cleaned up")
  GetRealmName = function() return "" end
  TactaraDB.characters["Zud - Forever"].saved = 5
  Pr.Save()
  check(TactaraDB.characters["Zud"] == nil and TactaraDB.characters["Zud - Forever"].saved ~= 5,
    "realm empty: still saved under the full name")
  check(Pr.CharKey() == "Zud - Forever", "and that's the name used for 'your other characters'")
  local listed = false
  for _, o in ipairs(Pr.Others()) do if o.key:find("^Zud") then listed = true end end
  check(not listed, "this character isn't listed as one of your others")
  -- an older save (before Tactara remembered the name): the one entry with this name and class
  TactaraCharDB.charKey = nil
  check(Pr.CharKey() == "Zud - Forever", "not remembered yet: finds your one entry with this name and class")
  TactaraDB.characters["Zud - Other Realm"] = { class = "WARRIOR", saved = 1, settings = {} }
  check(Pr.CharKey() == "Zud", "two possible entries: can't tell, uses the name alone")
  TactaraDB.characters["Zud - Other Realm"] = nil
  local realSecret = issecretvalue
  issecretvalue = function(v) return v == "SECRET" end
  GetRealmName = function() return "SECRET" end
  TactaraCharDB.charKey = "Zud - Forever"
  local okK, key = pcall(Pr.CharKey)
  check(okK and key == "Zud - Forever", "realm hidden by the game: the remembered name, no error")
  issecretvalue = realSecret
  -- /tac probe shows what the game says, to track this down
  GetRealmName = function() return "" end
  chat = {}
  SlashCmdList.TACTARA("probe")
  check(table.concat(chat, "\n"):find('you %(name, realm, Tactara saves as%): "Zud", "", "Zud %- Forever"'),
    "probe shows name, realm and the saved name")
  UnitName, GetRealmName = nil, nil
end

-- trainer reminder: spells you can learn now, the ones your rotation uses first
do
  local R = ns.Reminders
  local realSB, realRotSpells, realLevel = C_SpellBook, ns.RotationSpells, UnitLevel
  local LEVELS = { [6343] = 6, [1715] = 8, [72] = 10, [12294] = 40, [6552] = 4 }
  local ITEMS = {
    [1] = { itemType = 1, name = "Heroic Strike", spellID = 78 },
    [2] = { itemType = 2, name = "Thunder Clap", spellID = 6343 },
    [3] = { itemType = 2, name = "Hamstring", spellID = 1715 },
    [4] = { itemType = 2, name = "Mortal Strike", spellID = 12294 },
    [5] = { itemType = 2, name = "Shield Bash", spellID = 72 },
    [6] = { itemType = 2, name = "Pummel", spellID = 6552 },   -- other spec's line
  }
  Enum.SpellBookSpellBank = { Player = 0 }
  C_SpellBook = {
    FindSpellBookSlotForSpell = realSB.FindSpellBookSlotForSpell,
    GetNumSpellBookSkillLines = function() return 2 end,
    GetSpellBookSkillLineInfo = function(i)
      if i == 1 then return { name = "Warrior", itemIndexOffset = 0, numSpellBookItems = 5 } end
      return { name = "Fury", itemIndexOffset = 5, numSpellBookItems = 1, offSpecID = 72 }
    end,
    GetSpellBookItemInfo = function(slot) return ITEMS[slot] or { itemType = 1 } end,
  }
  C_Spell.GetSpellLevelLearned = function(id) return LEVELS[id] or 0 end
  ns.RotationSpells = function() return { "Heroic Strike" }, { "Thunder Clap", "Mortal Strike" } end
  UnitLevel = function() return 12 end
  ns.ClearKnownCache()

  local list = R.TrainerSpells(12)
  local names = {}
  for _, x in ipairs(list) do names[#names + 1] = x.name end
  check(table.concat(names, ",") == "Thunder Clap,Hamstring,Shield Bash", "waiting at level 12, rotation first: " .. table.concat(names, ","))
  local msg = R.TrainerMessage(list)
  check(msg:find("^3 spells are waiting at your class trainer") and msg:find("Thunder Clap|r %(in your rotation%); Hamstring, Shield Bash%.$"),
    "trainer message: " .. msg)
  check(#R.TrainerSpells(5) == 0 and #R.TrainerSpells(40) == 4, "learn levels decide what's waiting")
  check(R.FutureSpells()[1].line == "Warrior" and #R.FutureSpells() == 4, "other spec's spells left out")
  local okP, probe = pcall(ns.ProbeReminders)
  check(okP and probe:find("waiting at the trainer now %(3") and probe:find("Thunder Clap%*"), "/tac probe reminders: " .. tostring(probe))
  check(okP and probe:find("== Supplies ==") and probe:find("running low now %(both%): nothing"), "/tac probe reminders: supplies too")

  chat = {}
  TactaraCharDB.trainerReminder = true
  R.HandleEvent("PLAYER_LEVEL_UP", 12)
  runTimers()
  check(table.concat(chat, " "):find("3 spells are waiting at your class trainer"), "a line after a level-up")
  chat = {}
  TactaraCharDB.trainerReminder = false
  R.HandleEvent("PLAYER_LEVEL_UP", 12)
  runTimers()
  check(#chat == 0, "turned off: nothing")
  SlashCmdList.TACTARA("trainer")
  check(table.concat(chat, " "):find("waiting at your class trainer"), "/tac trainer lists them anyway")
  SlashCmdList.TACTARA("trainer on")
  check(TactaraCharDB.trainerReminder == true, "/tac trainer on")
  check(R.CheckTrainer(12, true) == true, "at login when your rotation is waiting on a spell")
  ns.RotationSpells = function() return {}, {} end
  check(R.CheckTrainer(12, true) == false and R.CheckTrainer(12) == true, "at login quiet when it's only other spells")
  LEVELS = {}
  chat = {}
  SlashCmdList.TACTARA("trainer")
  check(table.concat(chat, " "):find("Nothing new is waiting"), "nothing waiting")

  -- older spellbook functions
  C_SpellBook = { FindSpellBookSlotForSpell = realSB.FindSpellBookSlotForSpell, GetSpellBookItemInfo = realSB.GetSpellBookItemInfo }
  GetNumSpellTabs = function() return 1 end
  GetSpellTabInfo = function() return "Arms", "tex", 0, 3, false, 0 end
  GetSpellBookItemInfo = function(slot) if slot == 2 then return "FUTURESPELL", 6343 end return "SPELL", 78 end
  GetSpellBookItemName = function(slot) return slot == 2 and "Thunder Clap" or "Heroic Strike" end
  GetSpellAvailableLevel = function(slot) return slot == 2 and 6 or 1 end
  C_Spell.GetSpellLevelLearned = nil
  local old = R.TrainerSpells(12)
  check(#old == 1 and old[1].name == "Thunder Clap" and old[1].level == 6, "older spellbook functions work too")
  GetNumSpellTabs, GetSpellTabInfo, GetSpellBookItemInfo, GetSpellBookItemName, GetSpellAvailableLevel = nil, nil, nil, nil, nil

  C_SpellBook, ns.RotationSpells, UnitLevel = realSB, realRotSpells, realLevel
  Enum.SpellBookSpellBank = nil
  ns.ClearKnownCache()
end

-- before the pull: missing buffs, pet, poisons and imbues (Tactara only says so)
do
  local R = ns.Reminders
  local env = { isKnown = function() return true end, hasBuff = function() return nil end }
  local comp = ns.Compile(ns.Parse([[
name: prep test
[priority]
/cast Call Pet @nopet
/cast Demon Armor @missing Demon Armor
/cast Searing Totem @missing Searing Totem
/cast Slice and Dice @missing Slice and Dice @combo 1
/cast Battle Shout @missing Battle Shout
/cast Ice Barrier @missing Ice Barrier
/cast Shadow Bolt
]]), "main", env)
  local realMain = ns.compiled.main
  local realExists, realClass, realInv, realItem = UnitExists, UnitClass, GetInventoryItemID, C_Item
  local petUp = false
  UnitExists = function(u) if u == "pet" then return petUp end return realExists(u) end
  for k in pairs(playerAuras) do playerAuras[k] = nil end
  for k in pairs(usable) do usable[k] = nil end
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  C_Spell.GetSpellPowerCost = function(name) if name == "Battle Shout" then return { { type = 1, name = "RAGE" } } end return { { type = 0 } } end
  usable["Battle Shout"] = { false, true }   -- no rage before a fight
  cooldowns["Ice Barrier"] = { isActive = true, isOnGCD = false, startTime = now - 1, duration = 1000 }

  local function texts(list) local t = {} for _, x in ipairs(list) do t[#t + 1] = x.text end return table.concat(t, ",") end
  check(texts(R.PrePullList(comp)) == "your pet,Demon Armor", "pet first, then buffs; no totems, combat lines, rage-less shouts or cooldowns: " .. texts(R.PrePullList(comp)))
  check(R.PrePullList(comp)[1].spell == "Call Pet", "the pet reminder has the spell's icon")
  usable["Battle Shout"] = nil
  check(texts(R.PrePullList(comp)) == "your pet,Demon Armor,Battle Shout", "a shout counts when you have the rage")
  usable["Battle Shout"] = { false, true }
  petUp = true
  playerAuras["Demon Armor"] = { expirationTime = now + 600, duration = 1800 }
  check(#R.PrePullList(comp) == 0, "all set: nothing")
  playerAuras["Demon Armor"] = "hidden"
  check(#R.PrePullList(comp) == 0, "hidden by the game: no guess")
  playerAuras["Demon Armor"] = nil

  -- under the helper popup and in chat
  ns.compiled.main = comp
  inCombat, hasTarget = false, true
  TactaraCharDB.prePull = "both"
  check(R.PrePullText() and R.PrePullText():find("Before the pull:|r Demon Armor$"), "popup line: " .. tostring(R.PrePullText()))
  TactaraCharDB.showHelper, TactaraCharDB.locked = true, true
  ns.UpdateHelperPopup()
  check(ns.helperPopup.label._text:find("Before the pull"), "shown under the helper popup")
  -- hide while mounted (off unless you turn it on)
  TactaraCharDB.showDisplay = true
  ns.compiled.main = realMain      -- a rotation with key steps, so the key bar has something to show
  local mounted, taxi = true, false
  IsMounted = function() return mounted end
  UnitOnTaxi = function() return taxi end
  ns.UpdateHelperPopup(); ns.UpdateDisplay()
  check(ns.helperPopup:IsShown() and ns.display:IsShown(), "mounted, setting off: both displays stay")
  SlashCmdList.TACTARA("mounted on")
  check(TactaraCharDB.hideMounted == true and not ns.helperPopup:IsShown() and not ns.display:IsShown(), "/tac mounted on: both hide on a mount")
  mounted = false
  ns.HelperRefresh()
  check(ns.helperPopup:IsShown() and ns.display:IsShown(), "off the mount: back")
  taxi = true
  ns.HelperRefresh()
  check(not ns.helperPopup:IsShown() and not ns.display:IsShown(), "on a flight path: hidden")
  taxi, mounted = false, true
  inCombat = true
  ns.HelperRefresh()
  check(ns.helperPopup:IsShown() and ns.display:IsShown(), "mounted in a fight: shown")
  inCombat = false
  TactaraCharDB.locked = false
  ns.HelperRefresh()
  check(ns.helperPopup:IsShown(), "unlocked to move them: shown")
  TactaraCharDB.locked = true
  SlashCmdList.TACTARA("mounted off")
  ns.HelperRefresh()
  check(TactaraCharDB.hideMounted == false and ns.helperPopup:IsShown(), "/tac mounted off")
  IsMounted, UnitOnTaxi = nil, nil
  ns.compiled.main = comp
  hasTarget = false
  check(R.PrePullText() == nil, "no enemy picked: nothing")
  ns.UpdateHelperPopup()
  hasTarget = true
  inCombat = true
  check(R.PrePullText() == nil, "in a fight: nothing")
  inCombat = false
  R.ResetChatThrottle()
  chat = {}
  R.HandleEvent("PLAYER_TARGET_CHANGED")
  check(table.concat(chat, " "):find("Before you pull: Demon Armor%."), "chat line when you pick an enemy: " .. table.concat(chat, " | "))
  check(R.ChatPrePull() == false, "not again right away")
  now = now + 61
  check(R.ChatPrePull() == false, "the same reminder waits five minutes")
  petUp = false
  check(R.ChatPrePull() == true, "something new after a minute")
  now = now + 301
  check(R.ChatPrePull() == true, "the same again after five minutes")
  IsMounted = function() return true end
  now = now + 301
  check(R.ChatPrePull() == false and R.PrePullText() ~= nil, "mounted: no chat, the popup line stays")
  IsMounted = nil
  SlashCmdList.TACTARA("prepull helper")
  check(TactaraCharDB.prePull == "helper" and R.ChatPrePull() == false and R.PrePullText() ~= nil, "helper only: no chat")
  SlashCmdList.TACTARA("prepull off")
  check(TactaraCharDB.prePull == "off" and R.PrePullText() == nil, "off")
  SlashCmdList.TACTARA("prepull")
  check(TactaraCharDB.prePull == "both", "/tac prepull turns it back on")
  petUp = true

  -- poisons and weapon imbues
  local inv = { [16] = 1002, [17] = 1002 }
  local LOC = { [1002] = "INVTYPE_WEAPON", [1003] = "INVTYPE_SHIELD" }
  GetInventoryItemID = function(_, slot) return inv[slot] end
  C_Item = { GetItemInfoInstant = function(id) return id, "Weapon", "x", LOC[id] end }
  local mh, oh = false, false
  GetWeaponEnchantInfo = function() return mh, 0, 0, 0, oh, 0, 0, 0 end
  UnitClass = function() return "Rogue", "ROGUE", 4 end
  known["Deadly Poison"] = true
  ns.ClearKnownCache()
  local function weapon() local l = R.PrePullList(comp); return l[#l] and l[#l].kind == "weapon" and l[#l] end
  check(weapon() and weapon().text == "a poison on your weapons" and weapon().spell == "Deadly Poison", "rogue: no poison on")
  mh = true
  check(weapon(), "off hand still bare")
  oh = true
  check(not weapon(), "both coated")
  mh, oh = false, false
  playerAuras["Deadly Poison"] = { expirationTime = now + 3000, duration = 3600 }
  check(not weapon(), "poison as a buff on you counts")
  playerAuras["Deadly Poison"] = nil
  UnitClass = function() return "Shaman", "SHAMAN", 7 end
  known["Rockbiter Weapon"] = true
  inv[17] = 1003
  mh = true
  ns.ClearKnownCache()
  check(not weapon(), "shaman with a shield: main hand is enough")
  mh = false
  check(weapon() and weapon().text == "a weapon imbue" and weapon().spell == "Rockbiter Weapon", "shaman: no imbue")
  GetWeaponEnchantInfo = function() error("secret value") end
  check(not weapon(), "hidden: no guess")
  known["Rockbiter Weapon"], known["Deadly Poison"] = nil, nil
  ns.ClearKnownCache()
  GetWeaponEnchantInfo = function() return false end
  check(not weapon(), "no imbue learned yet: nothing")

  UnitExists, UnitClass, GetInventoryItemID, C_Item = realExists, realClass, realInv, realItem
  GetWeaponEnchantInfo, C_Spell.GetSpellPowerCost = nil, nil
  ns.compiled.main = realMain
  for k in pairs(usable) do usable[k] = nil end
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  hasTarget = false
  R.ResetChatThrottle()
end

-- buffs running low, and the check after a fight (every class)
do
  local R = ns.Reminders
  local env = { isKnown = function() return true end, hasBuff = function() return nil end }
  local function texts(list) local t = {} for _, x in ipairs(list or {}) do t[#t + 1] = x.text end return table.concat(t, ",") end
  local realExists, realClass, realInv, realItem, realMain = UnitExists, UnitClass, GetInventoryItemID, C_Item, ns.compiled.main
  local petUp = true
  UnitExists = function(u) if u == "pet" then return petUp end return realExists(u) end
  for k in pairs(playerAuras) do playerAuras[k] = nil end
  for k in pairs(usable) do usable[k] = nil end
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  now = now + 10000      -- Tactara's own timers from earlier casts are long gone
  inCombat, hasTarget = false, false
  local comp = ns.Compile(ns.Parse([[
name: after test
[priority]
/cast Call Pet @nopet
/cast Seal of Righteousness @missing Seal of Righteousness
/cast Blessing of Might @missing Blessing of Might
/cast Battle Shout @missing Battle Shout
/cast Searing Totem @missing Searing Totem
/cast Shadow Bolt
]]), "main", env)

  check(ns.BuffLowAt(3600) == 300 and ns.BuffLowAt(1800) == 120 and ns.BuffLowAt(600) == 60
    and ns.BuffLowAt(120) == 30 and ns.BuffLowAt(30) == 3 and ns.BuffLowAt(math.huge) == 0, "when a buff counts as running low")
  -- everything up with plenty left
  playerAuras["Seal of Righteousness"] = { expirationTime = now + 25, duration = 30 }
  playerAuras["Blessing of Might"] = { expirationTime = now + 3000, duration = 3600 }
  playerAuras["Battle Shout"] = { expirationTime = now + 100, duration = 120 }
  check(texts(R.PrePullList(comp)) == "" and texts(R.AfterFightList(comp)) == "", "all up: nothing before or after")
  local left, full = ns.BuffTimeLeft("Blessing of Might")
  check(math.floor(left) == 3000 and full == 3600, "time left and full length from the game")
  -- running low
  playerAuras["Blessing of Might"] = { expirationTime = now + 200, duration = 3600 }
  playerAuras["Battle Shout"] = { expirationTime = now + 20, duration = 120 }
  playerAuras["Seal of Righteousness"] = { expirationTime = now + 20, duration = 30 }
  check(texts(R.PrePullList(comp)) == "Blessing of Might (4 min left),Battle Shout (20 sec left)",
    "before the pull: an hour-long Blessing under 5 minutes, a shout under 30 seconds: " .. texts(R.PrePullList(comp)))
  check(texts(R.AfterFightList(comp)) == "Blessing of Might (4 min left),Battle Shout (20 sec left)", "after the fight: the same")
  playerAuras["Blessing of Might"] = { expirationTime = now + 500, duration = 3600 }
  check(not texts(R.PrePullList(comp)):find("Blessing"), "8 minutes left: fine")
  SlashCmdList.TACTARA("buffs low early")
  check(TactaraCharDB.buffLow == "early" and ns.BuffLowAt(3600) == 600 and texts(R.PrePullList(comp)):find("Blessing of Might %(9 min left%)"),
    "/tac buffs low early: an hour-long buff under 10 minutes")
  SlashCmdList.TACTARA("buffs low late")
  check(ns.BuffLowAt(3600) == 150 and ns.BuffLowAt(120) == 15, "late: half")
  SlashCmdList.TACTARA("buffs low off")
  playerAuras["Blessing of Might"] = { expirationTime = now + 60, duration = 3600 }
  check(ns.BuffLowAt(3600) == 0 and not texts(R.PrePullList(comp)):find("Blessing"), "off: a minute left isn't a reminder")
  check(ns.BuffLowAt(30) == 3, "Seals: about to drop, whatever the setting")
  SlashCmdList.TACTARA("buffs low normal")
  check(TactaraCharDB.buffLow == "normal", "back to normal")
  playerAuras["Blessing of Might"] = { expirationTime = 0, duration = 0 }
  check(not texts(R.PrePullList(comp)):find("Blessing") and select(1, ns.BuffTimeLeft("Blessing of Might")) == math.huge,
    "no end time: it stays until you change it")
  -- missing
  for k in pairs(playerAuras) do playerAuras[k] = nil end
  petUp = false
  check(texts(R.PrePullList(comp)) == "your pet,Seal of Righteousness,Blessing of Might,Battle Shout", "before the pull: all of it")
  check(texts(R.AfterFightList(comp)) == "your pet,Blessing of Might,Battle Shout", "after the fight: no Seal (30 seconds), no totem")
  usable["Battle Shout"] = { false, true }
  check(not texts(R.AfterFightList(comp)):find("Battle Shout"), "no rage left over: no shout")
  usable["Battle Shout"] = nil
  playerAuras["Blessing of Might"] = "hidden"
  check(not texts(R.AfterFightList(comp)):find("Blessing"), "hidden by the game: no guess")
  playerAuras["Blessing of Might"] = nil

  -- the reminder itself: a couple of seconds after the fight
  ns.compiled.main = comp
  TactaraCharDB.prePull = "both"
  R.ResetChatThrottle()
  chat = {}
  R.HandleEvent("PLAYER_REGEN_ENABLED"); runTimers()
  check(table.concat(chat, " "):find("After the fight: your pet, Blessing of Might, Battle Shout%."), "chat after the fight: " .. table.concat(chat, " | "))
  check(R.PrePullText() and R.PrePullText():find("After the fight:|r your pet, Blessing of Might, Battle Shout"), "under the helper, no target needed")
  hasTarget = true
  check(R.PrePullText():find("Before the pull:|r your pet, Seal of Righteousness"), "pick an enemy: the before-the-pull line instead")
  check(R.ChatPrePull() == false, "no before-the-pull chat line right on top of it")
  hasTarget = false
  chat = {}
  check(R.AfterFight() == false and #chat == 0, "the same after the next fight: quiet")
  now = now + 31
  check(R.PrePullText() == nil, "the line goes after 30 seconds")
  now = now + 100
  check(R.AfterFight() == true and table.concat(chat, " "):find("After the fight"), "two minutes later: again")
  petUp = true
  chat = {}
  check(R.AfterFight() == true, "something changed: right away")
  playerAuras["Blessing of Might"] = { expirationTime = now + 3000, duration = 3600 }
  playerAuras["Battle Shout"] = { expirationTime = now + 100, duration = 120 }
  check(R.AfterFight() == false and R.PrePullText() == nil, "all set: nothing")
  playerAuras["Blessing of Might"], playerAuras["Battle Shout"] = nil, nil
  TactaraCharDB.prePull = "helper"
  R.ResetChatThrottle()
  chat = {}
  check(R.AfterFight() == false and #chat == 0 and R.PrePullText():find("After the fight"), "helper only: the line, no chat")
  TactaraCharDB.prePull = "off"
  R.ResetChatThrottle()
  check(R.AfterFight() == false and R.PrePullText() == nil, "off: nothing")
  TactaraCharDB.prePull = "both"
  inCombat = true
  R.ResetChatThrottle()
  check(R.AfterFight() == false, "a new fight already started: nothing")
  inCombat = false
  UnitIsDeadOrGhost = function() return true end
  check(R.AfterFight() == false, "dead: nothing")
  UnitIsDeadOrGhost = nil
  -- the optional sound
  local played = {}
  PlaySound = function(id) played[#played + 1] = id; return true end
  SlashCmdList.TACTARA("sound buffs ready")
  check(TactaraCharDB.buffSound == "ready" and #played == 1, "/tac sound buffs ready")
  played = {}
  R.ResetChatThrottle()
  R.AfterFight()
  check(#played == 1 and played[1] == 8960, "a sound with the after-the-fight reminder")
  played = {}
  R.AfterFight()
  check(#played == 0, "not again for the same reminder")
  R.ResetChatThrottle()
  hasTarget = true
  R.ChatPrePull()
  check(#played == 1, "and with the before-the-pull one")
  hasTarget = false
  SlashCmdList.TACTARA("sound buffs off")
  PlaySound = nil
  SlashCmdList.TACTARA("buffs helper")
  check(TactaraCharDB.prePull == "helper", "/tac buffs works like /tac prepull")
  SlashCmdList.TACTARA("buffs on")

  -- you click a buff off in a fight (or it's dispelled): Tactara's timer can't
  -- see that; the game can, once the fight is over and it's showing your buffs
  ns.SetTrackedSpells(ns.Parse("[priority]\n/cast Frost Armor @missing Frost Armor"))
  local frost = ns.Compile(ns.Parse("name: frost\n[priority]\n/cast Frost Armor @missing Frost Armor"), "main", env)
  for k in pairs(playerAuras) do playerAuras[k] = nil end
  ns.auraLookupsWork = nil
  inCombat = true
  ns.TrackCast("Frost Armor")
  check(ns.CheckLive({ kind = "missing", arg = "Frost Armor" }) == false, "in a fight: Tactara's timer says it's up")
  inCombat = false
  now = now + 5
  check(texts(R.AfterFightList(frost)) == "", "the game hasn't shown a buff this session: the timer still wins")
  playerAuras["Arcane Intellect"] = { name = "Arcane Intellect", expirationTime = now + 1700, duration = 1800 }
  ns.BuffTimeLeft("Arcane Intellect")
  check(ns.auraLookupsWork == true, "the game showed one of your buffs: lookups work")
  check(texts(R.AfterFightList(frost)) == "Frost Armor", "after the fight: Frost Armor, taken off")
  check(ns.TrackedRemaining("player", "Frost Armor") == nil, "and Tactara's timer for it is dropped")
  hasTarget = true
  check(texts(R.PrePullList(frost)) == "Frost Armor", "before the next pull too")
  check(ns.HasBuff("Frost Armor") == false, "and the opener puts it back up")
  hasTarget = false
  ns.TrackCast("Frost Armor")
  check(ns.CheckLive({ kind = "missing", arg = "Frost Armor" }) == false, "cast this very moment and not showing yet: up")
  now = now + 5
  C_Secrets = { ShouldSpellAuraBeSecret = function() return true end }
  check(texts(R.AfterFightList(frost)) == "", "the game says it hides that buff: the timer")
  C_Secrets = { ShouldSpellAuraBeSecret = function() return false end }
  check(texts(R.AfterFightList(frost)) == "Frost Armor", "and when it doesn't: gone")
  C_Secrets = nil
  ns.auraLookupsWork = nil
  C_UnitAuras.GetAuraDataByIndex = function(_, i) if i == 1 then return { name = "Arcane Intellect" } end end
  check(ns.AuraReadable("Frost Armor") == true, "a buff the game lists right now: lookups work")
  C_UnitAuras.GetAuraDataByIndex = function() error("secret value") end
  ns.auraLookupsWork = nil
  check(ns.AuraReadable("Frost Armor") == nil, "the list is hidden: can't tell")
  C_UnitAuras.GetAuraDataByIndex = nil
  inCombat = true
  check(ns.AuraReadable("Frost Armor") == false, "in a fight: never")
  inCombat = false
  playerAuras["Arcane Intellect"] = nil
  ns.auraLookupsWork = nil

  -- buffs that replace each other: the old one's timer goes
  ns.SetTrackedSpells(ns.Parse("[priority]\n/cast Aspect of the Hawk @missing Aspect of the Hawk\n/cast Ice Armor @missing Ice Armor"))
  ns.TrackCast("Aspect of the Hawk")
  check((ns.TrackedRemaining("player", "Aspect of the Hawk") or 0) > 0, "Hawk timed from your cast")
  ns.TrackCast("Aspect of the Cheetah")
  check(ns.TrackedRemaining("player", "Aspect of the Hawk") == nil, "switch to Cheetah: Hawk is gone")
  ns.TrackCast("Ice Armor"); ns.TrackCast("Mage Armor")
  check(ns.TrackedRemaining("player", "Ice Armor") == nil, "Mage Armor ends Ice Armor")

  -- a buff you had before you logged in (reported: a low-level Hunter's helper
  -- stuck on Aspect of the Monkey with the aspect on). In a fight the game
  -- hides it, so Tactara remembers it from before the fight.
  do
    local M, H = { kind = "missing", arg = "Aspect of the Monkey" }, { kind = "missing", arg = "Aspect of the Hawk" }
    local A = "Aspect of the Monkey"
    local affecting, fighting = UnitAffectingCombat, false
    UnitAffectingCombat = function() return fighting end
    local rot = ns.Parse("[priority]\n/cast Aspect of the Hawk @missing Aspect of the Hawk\n/cast Aspect of the Monkey @missing Aspect of the Monkey\n/cast Battle Shout @missing Battle Shout")
    local function login()          -- nothing known, as after logging in
      now = now + 20000
      for k in pairs(playerAuras) do playerAuras[k] = nil end
      ns.ForgetTracked("player", A); ns.auraLookupsWork = nil
    end
    local function fight(on) fighting, inCombat = on, on end
    login(); playerAuras[A] = { expirationTime = 0, duration = 0 }
    ns.SetTrackedSpells(rot)        -- the rotation is built at login: buffs are looked at then
    playerAuras[A] = nil; fight(true)
    check(ns.CheckLive(M) == false, "on since before the login, hidden in the fight: not suggested")
    now = now + 8000
    check(ns.CheckLive(M) ~= true, "nor after hours without a break")
    fight(false)
    -- the fight starts: the game hides buffs just before it locks addons
    login(); playerAuras[A] = { expirationTime = 0, duration = 0 }; ns.ScanBuffs()
    playerAuras[A] = nil; fighting = true
    check(ns.CheckLive(M) == false, "hidden the moment the fight starts: still up")
    ns.ScanBuffs(); inCombat = true
    check(ns.CheckLive(M) == false, "and during it")
    -- another aspect in the fight: this one is gone, and that's known
    ns.TrackCast("Aspect of the Hawk")
    check(ns.CheckLive(H) == false and ns.CheckLive(M) == true, "Hawk instead: Monkey is off")
    fight(false)
    -- taken off before the fight, while the game shows buffs: asked for in it
    login(); playerAuras[A] = { expirationTime = 0, duration = 0 }; ns.ScanBuffs()
    now = now + 10; playerAuras[A] = nil; ns.ScanBuffs(); fight(true)
    check(ns.CheckLive(M) == true, "taken off before the fight: suggested")
    ns.TrackCast(A)
    check(ns.CheckLive(M) == false, "cast it: done")
    fight(false)
    -- the game never showed a thing: no telling, so no asking forever
    login(); ns.TrackCast(A); now = now + 8000; fight(true)
    check(ns.CheckLive(M) == nil and ns.BuffTimeLeft(A) == nil, "nothing known about an aspect in a fight: can't tell")
    check(ns.CheckLive({ kind = "missing", arg = "Battle Shout" }) == true, "a shout is asked for: one cast settles it")
    fight(false)
    -- with an end: the time the game gave counts on
    login(); playerAuras["Battle Shout"] = { expirationTime = now + 40, duration = 120 }; ns.ScanBuffs()
    playerAuras["Battle Shout"] = nil; fight(true)
    check(ns.CheckLive({ kind = "missing", arg = "Battle Shout" }) == false, "40 seconds left when the fight starts: up")
    now = now + 39
    check(ns.CheckLive({ kind = "missing", arg = "Battle Shout" }) == true, "and running out 39 seconds later")
    fight(false); login(); UnitAffectingCombat = affecting
  end

  -- every class: what each built-in rotation keeps up is checked before and after
  GetInventoryItemID = function(_, slot) if slot == 16 then return 1002 end end
  C_Item = { GetItemInfoInstant = function(id) return id, "Weapon", "x", "INVTYPE_WEAPON" end }
  GetWeaponEnchantInfo = function() return false, 0, 0, 0, false, 0, 0, 0 end
  known["Instant Poison"], known["Rockbiter Weapon"] = true, true
  ns.ClearKnownCache()
  petUp = false
  for k in pairs(playerAuras) do playerAuras[k] = nil end
  now = now + 10000
  local classes = 0
  for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    UnitClass = function() return class, class, 1 end
    local rotations = 0
    for _, r in ipairs(ns.ListRotations(class)) do
      if r.builtin then
        rotations = rotations + 1
        local c = ns.Compile(ns.Parse(ns.GetRotationText(r.name)), "main", env)
        local wantBefore, wantAfter = {}, {}
        for _, e in ipairs(c.priority or {}) do
          local only, pet, buff = #e.live > 0, false, nil
          for _, cond in ipairs(e.live) do
            if cond.kind ~= "missing" and cond.kind ~= "nopet" then only = false end
            if cond.kind == "nopet" then pet = true end
            if cond.kind == "missing" then buff = cond.arg end
          end
          if only and not e.spell:find("Totem$") then
            local key = pet and "your pet" or e.spell
            wantBefore[key] = true
            if pet or ns.BuffDuration(buff) >= 60 then wantAfter[key] = true end
          end
        end
        local function keyed(list)
          local t = {}
          for _, x in ipairs(list) do t[x.kind == "pet" and "your pet" or (x.kind == "weapon" and "weapon") or x.spell] = x end
          return t
        end
        local okB, before = pcall(R.PrePullList, c)
        local okA, after = pcall(R.AfterFightList, c)
        check(okB and okA, r.name .. ": the checks run")
        before, after = keyed(okB and before or {}), keyed(okA and after or {})
        local missed = {}
        for k in pairs(wantBefore) do if not before[k] then missed[#missed + 1] = "before:" .. k end end
        for k in pairs(wantAfter) do if not after[k] then missed[#missed + 1] = "after:" .. k end end
        for k, x in pairs(after) do if x.kind == "buff" and not wantAfter[k] then missed[#missed + 1] = "extra after:" .. k end end
        check(#missed == 0, r.name .. ": every buff it keeps up is checked (" .. table.concat(missed, ", ") .. ")")
        check(next(after) ~= nil, r.name .. ": something to check after a fight")
      end
    end
    check(rotations >= 3, class .. ": all its rotations (" .. rotations .. ")")
    classes = classes + 1
  end
  check(classes == 9, "all nine classes")

  known["Instant Poison"], known["Rockbiter Weapon"] = nil, nil
  UnitExists, UnitClass, GetInventoryItemID, C_Item = realExists, realClass, realInv, realItem
  GetWeaponEnchantInfo = nil
  ns.compiled.main = realMain
  ns.ClearKnownCache()
  R.ResetChatThrottle()
  for k in pairs(usable) do usable[k] = nil end
  inCombat = false
  ns.Rebuild("test")
  hasTarget = false
end

-- supplies: ammo, Soul Shards, reagents and totems (Tactara only says so)
do
  local R = ns.Reminders
  local realClass, realInv, realItem, realRotSpells = UnitClass, GetInventoryItemID, C_Item, ns.RotationSpells
  local inv, counts, bags = {}, {}, {}
  -- class/subclass: 3001 bow, 3002 gun, 3003 thrown, 2512 Rough Arrow, 2516 Light Shot, 2519 Heavy Shot
  local INFO = { [3001] = { 2, 2 }, [3002] = { 2, 3 }, [3003] = { 2, 16 }, [2512] = { 6, 2 }, [2516] = { 6, 3 }, [2519] = { 6, 3 } }
  GetInventoryItemID = function(_, slot) return inv[slot] end
  C_Item = {
    GetItemInfoInstant = function(id)
      local i = INFO[id]
      if i then return id, "x", "y", "INVTYPE_RANGED", 1, i[1], i[2] end
      return id, "x", "y", "", 1, 15, 0
    end,
    GetItemCount = function(id) return counts[id] or 0 end,
  }
  C_Container = {
    GetContainerNumSlots = function(bag) return bags[bag] and 16 or 0 end,
    GetContainerItemInfo = function(bag, slot) return bags[bag] and bags[bag][slot] end,
  }
  local rotUses = {}
  ns.RotationSpells = function() return rotUses, {} end
  local function texts() R.MarkSupplies(); local t = {} for _, x in ipairs(R.Supplies()) do t[#t + 1] = x.text end return table.concat(t, ",") end
  local function said() local s = table.concat(chat, " | "); chat = {}; return s end

  -- Hunter: arrows for a bow, bullets for a gun
  UnitClass = function() return "Hunter", "HUNTER", 3 end
  check(TactaraCharDB.supplies == "both", "supply reminders start on")
  inv[18], inv[0], counts[2512] = 3001, 2512, 1000
  check(R.AmmoKind() == 2 and texts() == "", "a quiver full of arrows: nothing")
  counts[2512] = 150
  check(texts() == "150 arrows left", "low on arrows: " .. texts())
  counts[2512] = 1
  check(texts() == "1 arrow left", "one arrow")
  counts[2512] = 0
  check(texts() == "no arrows left", "out of arrows")
  -- your own limit
  counts[2512] = 250
  check(texts() == "", "250 arrows: fine at the normal 200")
  SlashCmdList.TACTARA("supplies ammo 300")
  check(TactaraCharDB.ammoLow == 300 and texts() == "250 arrows left", "/tac supplies ammo 300: 250 is low now")
  SlashCmdList.TACTARA("supplies ammo 0")
  counts[2512] = 5
  check(texts() == "", "limit 0: 5 arrows isn't a warning")
  counts[2512] = 0
  check(texts() == "no arrows left", "limit 0: out still is")
  SlashCmdList.TACTARA("supplies ammo 5000")
  check(TactaraCharDB.ammoLow == 2000, "the limit has a top")
  TactaraCharDB.ammoLow = 200
  inv[0] = nil
  bags[0] = { { itemID = 2512, stackCount = 120 }, { itemID = 2516, stackCount = 400 }, nil, { itemID = 99, stackCount = 5 } }
  check(R.AmmoCount(2) == 120 and texts() == "120 arrows left", "no ammo slot: arrows in your bags (bullets don't count): " .. texts())
  inv[18] = 3002
  check(R.AmmoKind() == 3 and texts() == "", "a gun: 400 bullets is plenty")
  bags[0][2] = { itemID = 2519, stackCount = 30 }
  check(texts() == "30 bullets left", "low on bullets")
  inv[18] = 3003
  check(R.AmmoKind() == false and texts() == "", "thrown weapons need no ammo")
  inv[18] = nil
  check(texts() == "", "no ranged weapon: nothing")
  inv[18] = 3001
  C_Item.GetItemInfoInstant = function() error("secret value") end
  check(R.AmmoKind() == nil and texts() == "", "hidden: no guess")
  C_Item.GetItemInfoInstant = function(id) local i = INFO[id]; if i then return id, "x", "y", "", 1, i[1], i[2] end return id end
  bags = {}
  check(texts() == "", "bags can't be read: no guess")
  bags[0] = {}
  check(texts() == "no arrows left", "empty bags: out")

  -- under the helper popup, with the before-the-pull line
  inCombat, hasTarget = false, true
  check(R.PrePullText() and R.PrePullText():find("Supplies:|r no arrows left$"), "popup line: " .. tostring(R.PrePullText()))
  TactaraCharDB.supplies = "off"
  check(R.PrePullText() == nil or not R.PrePullText():find("Supplies"), "off: no supply line")
  TactaraCharDB.supplies = "both"
  inCombat = true
  check(R.PrePullText() == nil, "in a fight: nothing under the popup")
  inCombat = false

  -- chat: when it runs low or out, not every arrow, and not again for ten minutes
  R.ResetSupplyChat()
  bags[0] = { { itemID = 2512, stackCount = 150 } }
  chat = {}
  check(R.CheckSupplyChat() and said():find("Low on arrows: 150 left%."), "chat when it runs low")
  bags[0][1].stackCount = 149
  check(not R.CheckSupplyChat() and said() == "", "one arrow less: quiet")
  bags[0][1].stackCount = 0
  check(R.CheckSupplyChat() and said():find("You're out of arrows"), "chat when it runs out")
  bags[0][1].stackCount = 1000
  check(not R.CheckSupplyChat(), "restocked: quiet")
  bags[0][1].stackCount = 150
  check(not R.CheckSupplyChat() and said() == "", "low again within ten minutes: quiet")
  bags[0][1].stackCount = 1000; R.CheckSupplyChat()
  now = now + 601
  bags[0][1].stackCount = 150
  check(R.CheckSupplyChat() and said():find("Low on arrows"), "low again later: chat")
  TactaraCharDB.supplies = "helper"
  R.ResetSupplyChat()
  check(not R.CheckSupplyChat() and said() == "", "helper only: no chat")
  TactaraCharDB.supplies = "both"

  -- the bag events wait for login, then look once things settle
  R.ResetSupplyChat()
  R.HandleEvent("BAG_UPDATE_DELAYED"); runTimers()
  check(said() == "", "before login: quiet")
  R.HandleEvent("PLAYER_LOGIN"); runTimers()
  check(said():find("Low on arrows"), "after login: one look")
  bags[0][1].stackCount = 0
  R.HandleEvent("BAG_UPDATE_DELAYED"); R.HandleEvent("BAG_UPDATE_DELAYED"); runTimers()
  local s = said()
  check(select(2, s:gsub("out of arrows", "")) == 1, "bag updates come together into one look: " .. s)

  -- at a vendor that sells what you're low on
  local stock = { 2512, 159, 2516 }
  GetMerchantNumItems = function() return #stock end
  GetMerchantItemID = function(i) return stock[i] end
  local SOLD = { [2512] = "Rough Arrow", [159] = "Refreshing Spring Water", [2516] = "Light Shot", [6265] = "Soul Shard" }
  C_MerchantFrame = { GetItemInfo = function(i) return { name = SOLD[stock[i]] } end }
  R.HandleEvent("MERCHANT_SHOW")
  check(said():find("This vendor sells what you're low on: Rough Arrow%."), "vendor sells arrows (not bullets, not water)")
  stock = { 159 }
  R.HandleEvent("MERCHANT_SHOW")
  check(said() == "", "vendor with nothing you need: quiet")
  TactaraCharDB.supplies = "helper"
  stock = { 2512 }
  R.HandleEvent("MERCHANT_SHOW")
  check(said() == "", "helper only: quiet at vendors too")
  TactaraCharDB.supplies = "both"
  inv[18] = nil

  -- Warlock: Soul Shards once you have Drain Soul
  UnitClass = function() return "Warlock", "WARLOCK", 9 end
  counts[6265] = 1
  check(texts() == "", "no Drain Soul yet: nothing")
  known["Drain Soul"] = true; ns.ClearKnownCache()
  check(texts() == "1 Soul Shard left", "one shard: " .. texts())
  counts[6265] = 0
  check(texts() == "no Soul Shards", "no shards")
  counts[6265] = 4
  check(texts() == "", "four shards: fine")
  SlashCmdList.TACTARA("supplies shards 5")
  check(TactaraCharDB.shardLow == 5 and texts() == "4 Soul Shards left", "/tac supplies shards 5: four is low now")
  SlashCmdList.TACTARA("supplies shards 0")
  counts[6265] = 1
  check(texts() == "", "limit 0: one shard isn't a warning")
  counts[6265] = 0
  check(texts() == "no Soul Shards", "limit 0: none still is")
  TactaraCharDB.shardLow = 2
  counts[6265] = 4
  stock = { 6265 }
  counts[6265] = 0
  R.HandleEvent("MERCHANT_SHOW")
  check(said():find("Soul Shard"), "a vendor with the item you're out of")
  counts[6265] = 4
  known["Drain Soul"] = nil

  -- reagents: only for spells your rotation casts (an Ankh always)
  UnitClass = function() return "Rogue", "ROGUE", 4 end
  known["Vanish"], known["Blind"] = true, true; ns.ClearKnownCache()
  check(texts() == "", "rotation doesn't cast Vanish: nothing")
  rotUses = { "Vanish" }
  check(texts() == "no Flash Powder (Vanish)", "Vanish in the rotation, no Flash Powder: " .. texts())
  counts[5140] = 3
  check(texts() == "", "Flash Powder in your bags")
  rotUses = { "Vanish", "Blind" }
  check(texts() == "no Blinding Powder (Blind)", "Blind too")
  counts[5530] = 1
  known["Vanish"], known["Blind"] = nil, nil
  rotUses = {}

  UnitClass = function() return "Shaman", "SHAMAN", 7 end
  known["Reincarnation"], known["Searing Totem"] = true, true; ns.ClearKnownCache()
  check(texts() == "no Ankh (Reincarnation),no Fire Totem", "shaman: Ankh and the Fire Totem: " .. texts())
  counts[17030], counts[5176] = 2, 1
  check(texts() == "", "both in your bags")
  C_Item.GetItemCount = function() error("secret value") end
  check(texts() == "", "counts hidden: no guess")
  C_Item.GetItemCount = function(id) return counts[id] or 0 end
  known["Reincarnation"], known["Searing Totem"] = nil, nil

  -- ranks: Rebirth's seed for the highest rank you have
  UnitClass = function() return "Druid", "DRUID", 11 end
  known["Rebirth"] = true; ns.ClearKnownCache()
  rotUses = { "Rebirth" }
  local ranks = { [20484] = true, [20739] = true }
  IsPlayerSpell = function(id) return ranks[id] or false end
  counts[17034] = 5
  check(texts() == "no Stranglethorn Seed (Rebirth)", "rank 2 needs a Stranglethorn Seed: " .. texts())
  counts[17035] = 1
  check(texts() == "", "and has one")
  counts[17035] = nil
  IsPlayerSpell = nil
  check(texts() == "", "ranks hidden: any seed counts")
  known["Rebirth"] = nil
  rotUses = {}

  -- /tac supplies
  UnitClass = function() return "Hunter", "HUNTER", 3 end
  inv[18] = 3001
  SlashCmdList.TACTARA("supplies")
  check(said():find("Supplies: no arrows left%."), "/tac supplies lists them")
  SlashCmdList.TACTARA("supplies off")
  check(TactaraCharDB.supplies == "off" and said():find("Supply reminders off"), "/tac supplies off")
  SlashCmdList.TACTARA("supplies helper")
  check(TactaraCharDB.supplies == "helper", "/tac supplies helper")
  SlashCmdList.TACTARA("supplies on")
  check(TactaraCharDB.supplies == "both", "/tac supplies on")
  inv[18] = nil
  SlashCmdList.TACTARA("supplies")
  check(said():find("nothing is running low"), "/tac supplies: all stocked up")

  UnitClass, GetInventoryItemID, C_Item, ns.RotationSpells = realClass, realInv, realItem, realRotSpells
  C_Container, GetMerchantNumItems, GetMerchantItemID, C_MerchantFrame = nil, nil, nil, nil
  ns.ClearKnownCache()
  R.MarkSupplies()
  R.ResetSupplyChat()
  hasTarget = false
end

-- a game in another language: rotations and builds are written in English,
-- Tactara uses the spell IDs to find each name in the game's language
do
  local L, T = ns.Locale, ns.Talents
  local realGetName, realSB, realCT, realTraits, realClass, realCreature = C_Spell.GetSpellName, C_SpellBook, C_ClassTalents, C_Traits, UnitClass, C_CreatureInfo
  local EN = {}
  for _, tbl in pairs({ ns.SPELL_IDS.WARRIOR, ns.TALENT_IDS.WARRIOR }) do
    for name, id in pairs(tbl) do EN[id] = EN[id] or name end
  end
  C_Spell.GetSpellName = function(id) local n = EN[id]; return n and ("DE " .. n) or nil end
  -- the spellbook only knows the German names
  C_SpellBook = setmetatable({
    FindSpellBookSlotForSpell = function(name, ...)
      if type(name) == "string" and name:find("^DE ") then return realSB.FindSpellBookSlotForSpell(name:sub(4), ...) end
      return nil
    end,
  }, { __index = realSB })
  C_CreatureInfo = { GetCreatureTypeInfo = function(id) return { name = ({ [3] = "Dämon", [6] = "Untoter" })[id] } end }
  L.force = true
  ns.ClearKnownCache()

  check(L.Spell("Heroic Strike") == "DE Heroic Strike" and L.Spell("Not A Spell") == "Not A Spell", "English name -> the game's name, unknown ones unchanged")
  check(L.English("DE Rend") == "Rend", "and back")
  check(L.Command("/cast [@focus,exists] Pummel; Shield Bash") == "/cast [@focus,exists] DE Pummel; DE Shield Bash", "conditions kept: " .. L.Command("/cast [@focus,exists] Pummel; Shield Bash"))
  check(L.Command("/cast !Battle Stance") == "/cast !DE Battle Stance" and L.Command("/startattack") == "/startattack", "! kept, other commands untouched")
  check(L.Creature("Undead") == "Untoter", "creature types in the game's language")

  local rot = ns.Parse("name: t\nclass: WARRIOR\n[priority]\n/cast Battle Shout @missing Battle Shout\n/cast Execute @creature Undead, Demon\n[loop]\n/cast Heroic Strike\n")
  local p1, p2 = rot.sections.priority[1], rot.sections.priority[2]
  check(p1.spells[1] == "DE Battle Shout" and p1.conds[1].arg == "DE Battle Shout" and p2.conds[1].arg == "Untoter, Dämon",
    "rotation lines read in the game's language")
  check(ns.IsKnown("DE Heroic Strike") and not ns.IsKnown("Heroic Strike"), "the spellbook answers to the German name")
  local comp = ns.Compile(ns.Parse(ns.GetRotationText("Warrior - Arms")), "main", ns.MakeEnv())
  local text = {}
  for _, st in ipairs(comp.steps) do text[#text + 1] = st.text end
  text = table.concat(text, "\n")
  check(#comp.steps > 0 and text:find("/cast DE Heroic Strike", 1, true) and not text:find("/cast Heroic Strike", 1, true),
    "Arms compiles to German macros: " .. text:sub(1, 80))

  -- talent builds by spell ID, trees named by their place
  local FIX = dofile(root .. "/../tests/talent_fixtures/warrior.lua")
  local byId, order = {}, {}
  for _, n in ipairs(FIX) do byId[n.id] = n; order[#order + 1] = n.id end
  UnitClass = function() return "Krieger", "WARRIOR", 1 end
  C_ClassTalents = { GetActiveConfigID = function() return 1 end, CanChangeTalents = function() return true, true end }
  C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 1 } } end,
    GetTreeNodes = function() return order end,
    GetNodeInfo = function(_, id)
      local n = byId[id]
      local edges = {}
      for _, t in ipairs(n.to) do edges[#edges + 1] = { targetNode = t } end
      return { ID = id, posX = n.x, posY = n.y, maxRanks = n.max, ranksPurchased = 0, entryIDs = { id }, visibleEdges = edges, subTreeID = 0 }
    end,
    GetEntryInfo = function(_, id) return { definitionID = id, maxRanks = byId[id].max } end,
    GetDefinitionInfo = function(id) return { spellID = byId[id].spell, overrideName = "DE " .. byId[id].name } end,
    GetTreeCurrencyInfo = function() return { { maxQuantity = 0 } } end,
  }
  local tree = T.ReadTree()
  local names = {}
  for i, tr in ipairs(tree.trees) do names[i] = tr.name end
  check(table.concat(names, "/") == "Arms/Fury/Protection", "German talents: trees named by their place: " .. table.concat(names, "/"))
  check(T.FindNode(tree, "Mortal Strike") and T.FindNode(tree, "Mortal Strike").name == "DE Mortal Strike", "a build's English talent finds the German one")
  local all = true
  for _, b in ipairs(T.BuildsForClass("WARRIOR")) do
    if T.IsBuiltin(b.name) and b.source then
      local sim = T.Simulate(b.picks, tree)
      if not (sim.ok and sim.total == 51) then all = false; print("  " .. b.name .. ": " .. tostring(sim.firstError and sim.firstError.err)) end
    end
  end
  check(all, "every Warrior build works on the German trees")
  local talents = ns.ReadTalents("WARRIOR")
  local tn = {}
  for i, t in ipairs(talents.trees) do tn[i] = t.name end
  check(table.concat(tn, "/") == "Arms/Fury/Protection", "rotation pick sees the trees by their place too: " .. table.concat(tn, "/"))

  L.force = nil
  C_Spell.GetSpellName, C_SpellBook, C_ClassTalents, C_Traits, UnitClass, C_CreatureInfo = realGetName, realSB, realCT, realTraits, realClass, realCreature
  ns.ClearKnownCache()
  check(L.Spell("Heroic Strike") == "Heroic Strike" and L.Command("/cast Rend") == "/cast Rend", "English game: nothing changes")
end

-- settings as text: export, import, keys only when asked
do
  local S = ns.Share
  local shown
  StaticPopupDialogs = {}
  StaticPopup_Show = function(which, text) shown = { which = which, text = text } end
  local saved = {}
  for _, k in ipairs(ns.Profiles.KEYS) do saved[k] = TactaraCharDB[k] end
  TactaraCharDB.binds = { main = "F", aoe = "SHIFT-F" }
  TactaraCharDB.helperPos = { point = "CENTER", x = 12.5, y = -40 }
  TactaraCharDB.helperScale, TactaraCharDB.showHelper, TactaraCharDB.prePull = 1.25, true, "helper"
  local text = S.Export()
  check(text:find("^Tactara settings 1") and text:find("\nend$") and text:find("helperPos.x=n:12.5", 1, true)
    and text:find("binds.main=s:F", 1, true) and text:find("prePull=s:helper", 1, true), "export as plain lines: " .. text:sub(1, 60))
  local parsed, n = S.Parse(text)
  check(parsed and n > 5 and parsed.helperPos.y == -40 and parsed.helperScale == 1.25 and parsed.showHelper == true and parsed.binds.aoe == "SHIFT-F",
    "the text reads back the same")
  check(S.Parse("hello") == nil and S.Parse(text:gsub("\nend$", "")) == nil, "not Tactara text, or cut off: refused")
  local evil = "Tactara settings 1\nactive=s:Warrior - Fury\nloadstring=s:os.exit()\nhelperScale=n:2\nend"
  local p2 = S.Parse(evil)
  check(p2 and p2.helperScale == 2 and p2.active == nil and p2.loadstring == nil, "only Tactara's own settings are taken (not rotation or anything else)")

  -- import onto another setup: asked first, keys only with "With keys"
  TactaraCharDB.binds = { main = "Q" }
  TactaraCharDB.helperScale, TactaraCharDB.prePull = 1, "both"
  S.Confirm(parsed)
  local d = StaticPopupDialogs.TACTARA_IMPORT
  check(shown and shown.which == "TACTARA_IMPORT" and shown.text:find("F, SHIFT%-F") and d.button1 == "Import" and d.button3 == "With keys", "asked first, with the keys named")
  check(TactaraCharDB.helperScale == 1, "nothing changes before you answer")
  d.OnAccept()
  check(TactaraCharDB.helperScale == 1.25 and TactaraCharDB.prePull == "helper" and TactaraCharDB.binds.main == "Q", "Import: settings, but your keys stay")
  S.Confirm(parsed)
  StaticPopupDialogs.TACTARA_IMPORT.OnAlt()
  check(TactaraCharDB.binds.main == "F" and TactaraCharDB.binds.aoe == "SHIFT-F", "With keys: keys too")
  TactaraCharDB.showHelper = true
  S.Apply(S.Parse("Tactara settings 1\nshowHelper=n:5\nend"), false)
  check(TactaraCharDB.showHelper == true, "a setting of the wrong kind is left out")
  -- the paste window: wrong text keeps the window open
  S.ShowImport()
  local f = _G.TactaraCopyFrame
  check(f and f.onAccept and f.onAccept("nope") == false, "wrong text: the window stays open")
  check(f.onAccept(text) == true and shown.which == "TACTARA_IMPORT", "right text: asked to import")
  SlashCmdList.TACTARA("export")
  check(_G.TactaraCopyFrame.text:find("^Tactara settings 1"), "/tac export shows the text")
  for _, k in ipairs(ns.Profiles.KEYS) do TactaraCharDB[k] = saved[k] end
  StaticPopupDialogs, StaticPopup_Show = nil, nil
  local okP, probe = pcall(ns.ProbeLocale)
  check(okP and probe:find("IDs checked"), "/tac probe locale runs: " .. tostring(probe):sub(1, 60))
end

-- every spell the built-in rotations use has an ID (for games in other languages)
do
  local L = ns.Locale
  -- corrections from a live /tac probe locale (tests/make_spell_ids.py)
  check(ns.SPELL_IDS.DRUID["Feral Charge"] == 1238122, "Feral Charge is the talent's own charge (Cat and Bear)")
  check(not ns.SPELL_IDS.ROGUE["Improved Sinister Strike"] and not ns.SPELL_IDS.WARRIOR["Raging Blows"]
    and not ns.SPELL_IDS.PALADIN["Blessing of Salvation"] and not ns.SPELL_IDS.MAGE["Polymorph: Pig"], "old names and IDs dropped")
  check(ns.TALENT_IDS.ROGUE["Efficient Strikes"] == 13732 and ns.TALENT_IDS.WARRIOR["Improved Whirlwind"] == 1310315, "the talents keep their IDs")
  local GAPS = {}   -- spells with no ID found yet (none now)
  local NAMES = { ["if"] = true, ["unless"] = true, ["ifmissing"] = true, ["missing"] = true, ["nodebuff"] = true }
  local missing = {}
  for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    for _, r in ipairs(ns.ListRotations(class)) do
      local rot = ns.Parse(ns.GetRotationText(r.name))
      local function want(n)
        if n and n ~= "" and not GAPS[n] and not L.IdFor(n, class) then missing[#missing + 1] = class .. ": " .. n end
      end
      want(rot.meta.detect)
      for t in (rot.meta.prefer or ""):gmatch("[^,]+") do want(ns.trim(t)) end
      local function line(l)
        for _, sp in ipairs(l.spells or {}) do want(sp) end
        for _, c in ipairs(l.conds or {}) do if NAMES[c.kind] then want(c.arg) end end
      end
      for _, list in pairs(rot.sections) do
        for _, item in ipairs(list) do
          if item.lines then for _, l in ipairs(item.lines) do line(l) end else line(item) end
        end
      end
    end
  end
  check(#missing == 0, "rotation spells without an ID (add them to tests/spell_ids/icy_veins.json, run tests/make_spell_ids.py): "
    .. table.concat(missing, ", "))
end

-- A display at a size other than 100% stays where you put it across logins
-- (the size goes on before the saved position; reported by a player in 0.19.1)
do
  local function FakeFrame()
    local f = { scale = 1 }
    function f:SetScale(v) self.scale = v end
    function f:GetScale() return self.scale end
    function f:ClearAllPoints() self.pt = nil end
    function f:SetPoint(p, rel, rp, x, y) self.pt = { p, rel, rp, x, y } end
    function f:GetPoint() if self.pt then return self.pt[1], self.pt[2], self.pt[3], self.pt[4], self.pt[5] end end
    function f:SetClampedToScreen() end
    function f:SetMovable() end
    function f:SetScript() end
    return f
  end
  local saved = { TactaraCharDB.display, TactaraCharDB.helperPos, TactaraCharDB.displayScale, TactaraCharDB.helperScale,
    ns.display, ns.helperPopup }
  for _, scale in ipairs({ 1.5, 0.75, 1 }) do
    TactaraCharDB.display = { point = "CENTER", relPoint = "CENTER", x = 120, y = -240 }
    TactaraCharDB.helperPos = { point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 300, y = 200 }
    TactaraCharDB.displayScale, TactaraCharDB.helperScale = scale, scale
    for login = 1, 3 do
      -- what Core.lua does at login: make both displays, then apply the sizes
      ns.display, ns.helperPopup = FakeFrame(), FakeFrame()
      ns.MakeMovable(ns.display, "display", 0, -180)
      ns.MakeMovable(ns.helperPopup, "helperPos", 0, -110)
      ns.ApplyDisplayScales()
    end
    local d, h = ns.display, ns.helperPopup
    check(d.scale == scale and h.scale == scale, ("size %s is applied"):format(scale))
    check(d.pt[4] == 120 and d.pt[5] == -240 and TactaraCharDB.display.x == 120 and TactaraCharDB.display.y == -240,
      ("key bar at size %s stays put after 3 logins (%s, %s)"):format(scale, tostring(d.pt[4]), tostring(d.pt[5])))
    check(h.pt[4] == 300 and h.pt[5] == 200 and TactaraCharDB.helperPos.x == 300 and TactaraCharDB.helperPos.y == 200,
      ("helper popup at size %s stays put after 3 logins (%s, %s)"):format(scale, tostring(h.pt[4]), tostring(h.pt[5])))
  end
  -- changing the size from the options still keeps the display in place on screen
  TactaraCharDB.displayScale = 2
  ns.ApplyDisplayScales()
  check(ns.display.scale == 2 and ns.display.pt[4] == 60 and ns.display.pt[5] == -120,
    "size slider: the key bar keeps its spot on screen")
  TactaraCharDB.display, TactaraCharDB.helperPos, TactaraCharDB.displayScale, TactaraCharDB.helperScale,
    ns.display, ns.helperPopup = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6]
end

-- A Hunter near and far (reported: stuck on Aspect of the Monkey until Arcane
-- Shot at level 6, and shots suggested to a Hunter an enemy had reached).
do
  local D = dofile("tests/class_data.lua")
  local saved = { UnitClass = UnitClass, comp = ns.HelperComp, range = C_Spell.IsSpellInRange, combat = inCombat, target = hasTarget,
    affecting = UnitAffectingCombat, exists = UnitExists, plates = nameplates }
  nameplates = 0
  UnitExists = function(u) if u == "pet" then return true end return saved.exists(u) end
  local yards, hidden, lies = 20, false, nil
  local MELEE = { ["Raptor Strike"] = true, ["Wing Clip"] = true, ["Mongoose Bite"] = true, ["Strider Kick"] = true, ["Counterattack"] = true, [6603] = true }
  local SHOTS = { ["Arcane Shot"] = true, ["Serpent Sting"] = true, ["Aimed Shot"] = true, ["Multi-Shot"] = true, ["Sniper Shot"] = true, ["Summon Hawk"] = true }
  C_Spell.IsSpellInRange = function(s)
    if hidden then return nil end
    if s == 75 then return yards >= 8 and yards <= 35 end
    if MELEE[s] then
      if lies == "always" then return true elseif lies == "never" then return nil end
      return yards <= 5
    end
    if SHOTS[s] then return yards >= 8 and yards <= 35 end
    if s == "Hunter's Mark" then return yards <= 100 end
  end
  UnitClass = function() return "Hunter", "HUNTER", 3 end
  UnitAffectingCombat = function() return inCombat end
  local comp
  ns.HelperComp = function() return comp end
  local function at(name, level)
    local known = {}
    for _, e in ipairs(D.BY_LEVEL.HUNTER) do if e[1] <= level then known[e[2]] = true end end
    for _, e in ipairs(D.TALENTS[D.SPEC_OF[name]] or {}) do if e[1] <= level then known[e[2]] = true end end
    local e = { isKnown = function(s) return known[s] == true end, hasBuff = function() return false end, level = level }
    inCombat = false
    for k in pairs(playerAuras) do playerAuras[k] = nil end
    for k in pairs(targetAuras) do targetAuras[k] = nil end
    for k in pairs(cooldowns) do cooldowns[k] = nil end
    for k in pairs(usable) do usable[k] = nil end
    usable["Mongoose Bite"], usable["Counterattack"] = { false, false }, { false, false }
    local rot = ns.Parse(ns.GetRotationText(name)); ns.SetTrackedSpells(rot)
    comp = ns.Compile(rot, "main", e)
    hasTarget, inCombat, hidden = true, true, false
    now = now + 20000
    for _, l in ipairs(comp.priority) do for _, c in ipairs(l.live) do
      if c.kind == "missing" then playerAuras[c.arg] = { expirationTime = 0, duration = 0 } end
      if c.kind == "nodebuff" and c.arg ~= "Wing Clip" then targetAuras[c.arg] = { expirationTime = now + 60, duration = 60 } end
    end end
  end
  local function top()
    local q, _, _, e = ns.HelperQueue(1, true, "priority")
    return q[1], e, ns.PickReason(e)
  end
  local BM, MM, SV = "Hunter - Beast Mastery", "Hunter - Marksmanship", "Hunter - Survival"

  for _, name in ipairs({ BM, MM }) do
    for level = 4, 5 do
      at(name, level)
      local s, e, why = top()
      check(s == "Serpent Sting" and e.idle and why == "Serpent Sting: it's on the target, nothing else to press yet", name .. " " .. level .. ", sting and aspect up: nothing to press: " .. tostring(why))
      check(ns.HelperPick() == nil, "so nothing glows on the bars")
      targetAuras["Serpent Sting"] = nil
      check(top() == "Serpent Sting" and ns.HelperPick() == "Serpent Sting", "the sting ran out: put it back")
      yards = 3
      s, e, why = top()
      check(s == "Raptor Strike" and not e.idle and why == "Raptor Strike: your target is close", "it reached you: Raptor Strike, not a shot: " .. tostring(why))
      cooldowns["Raptor Strike"] = { isActive = true, isOnGCD = false, startTime = now, duration = 6 }
      s, e, why = top()
      check(s == "Raptor Strike" and e.notReady, "on cooldown: still Raptor Strike, never a shot you're too close for: " .. tostring(s))
      yards = 20
    end
    at(name, 24); usable["Mongoose Bite"] = nil
    check(SHOTS[top()], "24, at range: shoot: " .. tostring(top()))
    yards = 4
    check(top() == "Mongoose Bite", "24, up close after a dodge: Mongoose Bite")
    usable["Mongoose Bite"] = { false, false }
    check(top() == "Raptor Strike", "then Raptor Strike")
    cooldowns["Raptor Strike"] = { isActive = true, isOnGCD = false, startTime = now, duration = 6 }
    check(top() == "Wing Clip", "then Wing Clip, to get away")
    targetAuras["Wing Clip"] = { expirationTime = now + 10, duration = 10 }
    for _, s in ipairs((ns.HelperQueue(6, true, "priority"))) do check(not SHOTS[s], "up close no shot is listed: " .. s) end
    yards = 7
    check(SHOTS[top()], "between melee and shooting range: the next shot, shown out of range: " .. tostring(top()))
    check(select(3, top()):find("out of range"), "and the line says so: " .. tostring(select(3, top())))
    yards, hidden = 3, true
    check(SHOTS[top()], "the game hides the range: as before, no melee guess: " .. tostring(top()))
    yards, hidden = 20, false
  end
  at(SV, 40)
  local first = ns.HelperQueue(1, true, "priority")[1]
  cooldowns["Rapid Fire"] = { isActive = true, isOnGCD = false, startTime = now, duration = 60 }
  cooldowns["Summon Hawk"] = cooldowns["Rapid Fire"]
  check(first == "Rapid Fire" and SHOTS[top()], "Survival on the way in: shots: " .. tostring(top()))
  yards = 2
  check(top() == "Strider Kick" or top() == "Raptor Strike", "and in melee: melee: " .. tostring(top()))
  yards = 20
  -- reported in test 131: Raptor Strike first, at range. Whatever the game says
  -- about a melee spell, Auto Shot reaching means you aren't in melee.
  for _, how in ipairs({ "always", "never" }) do
    lies = how
    for _, name in ipairs({ BM, SV }) do
      at(name, 24)
      for _, y in ipairs({ 20, 34, 8 }) do
        yards = y
        check(SHOTS[top()], name .. ", Raptor Strike's range is " .. how .. " true, " .. y .. " yards: a shot, not " .. tostring(top()))
      end
    end
    at(BM, 24); yards = 60
    check(top() ~= "Raptor Strike", how .. ": nor from far away: " .. tostring(top()))
    -- the game's own error settles it, until a shot reaches again
    yards = 3
    check(top() ~= "Raptor Strike", how .. ": up close, nothing says so")
    SPELL_FAILED_TOO_CLOSE = "Target too close"
    ns.NoteTooClose("Out of range."); check(ns.TargetClose() == nil, "another error says nothing")
    ns.NoteTooClose("Target too close")
    check(top() == "Raptor Strike", how .. ": \"Target too close\": Raptor Strike: " .. tostring(top()))
    yards = 12; check(SHOTS[top()], "room again: shoot")
    yards = 3; check(ns.TargetClose() == nil, "and the old error doesn't count anymore")
    ns.NoteTooClose("Target too close"); ns.NoteTooClose(nil)
    check(ns.TargetClose() == nil, "nor on a new target")
    yards = 20
  end
  lies = nil
  -- right after a press the glow follows the key: not to a melee step at range
  at(BM, 8)
  for i = 1, #comp.steps do
    ns.HelperSync({ GetAttribute = function(_, k) if k == "idx" then return i end end }); yards = 20
    local s = ns.HelperQueue(1)[1]
    check(s ~= "Raptor Strike", "step " .. i .. " of the key, at range: " .. tostring(s))
    yards = 3; ns.NoteTooClose("Target too close")
    s = ns.HelperQueue(1)[1]
    check(s == "Raptor Strike" or s == "Hunter's Mark", "and up close: " .. tostring(s))
  end
  yards = 20; ns.HelperSync(ns.mainButton); ns.HelperReset()
  at(BM, 3); check(select(3, top()) == "Raptor Strike: once your target is close" and select(2, top()).idle, "level 3 at range: only Raptor Strike, dimmed")
  -- before the fight the key marks once and waits on the shot that starts it
  -- (reported: Hunter's Mark again and again until the first arrow landed)
  do
    local was = { known = ns.IsKnown, class = ns.GetClassToken, active = TactaraCharDB.active, comp = ns.HelperComp }
    ns.HelperComp = saved.comp
    local key = ns.mainButton
    local function cast()          -- the skill the press is for, and it's in the macro it ran
      local macro = click(key, true) or ""
      local s = ns.compiled.main.steps[key:GetAttribute("lastIdx")].spells[1]
      check(macro:find("/cast " .. s, 1, true) or macro:find("/castsequence reset=%S+ " .. s:gsub("%p", "%%%0") .. ", null"), "the macro casts it: " .. macro)
      return s
    end
    for name, starts in pairs({ [BM] = "Serpent Sting", [MM] = "Aimed Shot", [SV] = "Serpent Sting" }) do
      at(name, 24)
      local level = {}
      for _, e in ipairs(D.BY_LEVEL.HUNTER) do if e[1] <= 24 then level[e[2]] = true end end
      ns.IsKnown = function(s) return level[s] == true end
      ns.GetClassToken = function() return "HUNTER" end
      TactaraCharDB.active = name
      inCombat = false; targetAuras["Hunter's Mark"] = nil; ns.ForgetTracked("target", "Hunter's Mark")
      ns.Rebuild("test")
      check(key:GetAttribute("holdStep") == 2, name .. ": waits on step 2: " .. tostring(key:GetAttribute("holdStep")))
      check(cast():find("Hunter's Mark", 1, true), name .. ": the first press marks")
      for i = 1, 6 do local c = cast(); check(c:find(starts, 1, true), name .. ": then " .. starts .. " until the fight starts: " .. c) end
      inCombat = true
      local third = cast()
      check(not third:find("Hunter's Mark", 1, true) and key:GetAttribute("lastIdx") == 3, name .. ": the fight goes on with step 3: " .. third)
      inCombat = false; ns.Rebuild("combat ended")
      check(cast():find("Hunter's Mark", 1, true), "after the fight: from the start")
      -- another enemy: marked too
      ns.AimKey(true); check(cast():find("Hunter's Mark", 1, true), "a new target is marked")
      -- one that's marked already isn't marked again
      targetAuras["Hunter's Mark"] = { expirationTime = now + 100, duration = 120 }
      ns.AimKey(true); check(cast():find(starts, 1, true), "marked already: straight to " .. starts)
      targetAuras["Hunter's Mark"] = nil; ns.ForgetTracked("target", "Hunter's Mark"); ns.AimKey(true)
      targetAuras["Hunter's Mark"] = { expirationTime = now + 100, duration = 120 }
      ns.AimKey(); check(cast():find(starts, 1, true), "you marked it yourself: the key goes on")
      -- no enemy: stays at the start
      hasTarget = false; cast(); hasTarget = true
      check(key:GetAttribute("idx") == 1, "no enemy targeted: at the start")
      targetAuras["Hunter's Mark"] = nil
    end
    -- before the Mark at level 6 the first step starts the fight, as ever
    at(BM, 5); ns.IsKnown = function(s) return s == "Serpent Sting" or s == "Raptor Strike" end
    inCombat = false; ns.Rebuild("test")
    check(key:GetAttribute("holdStep") == 1 and cast():find("Serpent Sting", 1, true) and cast():find("Serpent Sting", 1, true), "level 5: Serpent Sting starts it")
    ns.IsKnown, ns.GetClassToken, TactaraCharDB.active, ns.HelperComp = was.known, was.class, was.active, function() return comp end
    ns.Rebuild("test")
  end

  -- a recorded pull, Paladin level 17: running up to the enemy the key cast the
  -- 30-second Seal three times in 2.5 seconds, and once more early in the fight
  do
    local was = { known = ns.IsKnown, class = ns.GetClassToken, active = TactaraCharDB.active, comp = ns.HelperComp, press = TactaraCharDB.pressEvery }
    ns.HelperComp = saved.comp
    ns.GetClassToken = function() return "PALADIN" end
    local key = ns.mainButton
    for name, seals in pairs({ ["Paladin - Retribution"] = { [17] = "Seal of Righteousness", [60] = "Seal of Command" },
      ["Paladin - Protection"] = { [17] = "Seal of Fury", [60] = "Seal of Fury" }, ["Paladin - Holy"] = { [60] = "Seal of Righteousness" } }) do
      for lvl, seal in pairs(seals) do
        local tag = name .. " " .. lvl
        local level = {}
        for _, e in ipairs(D.BY_LEVEL.PALADIN) do if e[1] <= lvl then level[e[2]] = true end end
        for _, e in ipairs(D.TALENTS[D.SPEC_OF[name]] or {}) do if e[1] <= lvl then level[e[2]] = true end end
        ns.IsKnown = function(s) return level[s] == true end
        TactaraCharDB.active, TactaraCharDB.pressEvery = name, 0.31
        for k in pairs(playerAuras) do playerAuras[k] = nil end
        ns.ForgetTracked("player", seal); ns.auraLookupsWork = nil
        playerAuras["Righteous Fury"] = { expirationTime = now + 1700, duration = 1800 }
        inCombat, hasTarget = false, true
        ns.Rebuild("test")
        local function casts(s)              -- the press's skill goes off
          ns.TrackCast(s)
          playerAuras[s] = { expirationTime = now + 30, duration = 30 }
          ns.AimKey(); ns.OpenerCast(s, "done")
          now = now + 0.5                    -- the key is rebuilt half a second after a buff
          fire("UNIT_AURA", "player")
        end
        local macro = click(key, true)
        check(macro:find("/cast " .. seal, 1, true), tag .. ": the Seal first: " .. macro)
        casts(seal)
        for i = 1, 20 do                     -- 6 seconds of running up to it
          now = now + 0.31
          macro = click(key, true)
          check(not macro:find(seal, 1, true), tag .. ": press " .. i .. " doesn't cast the Seal again: " .. macro)
        end
        -- the fight: not until it's about to run out, and then it is
        fire("PLAYER_REGEN_DISABLED"); inCombat = true
        local first
        for i = 1, 100 do
          now = now + 0.31
          macro = click(key, true)
          if macro:find(seal, 1, true) and not first then first = i end
        end
        check(first and first * 0.31 > 12 and first * 0.31 < 26, tag .. ": the Seal again after " .. tostring(first and first * 0.31) .. " sec of the fight, 24 left at its start")
        -- the next pull, 12 seconds later: still up, so straight to the attack
        inCombat = false; playerAuras[seal].expirationTime = now + 18
        fire("PLAYER_REGEN_ENABLED")
        check(not click(key, true):find(seal, 1, true), tag .. ": the next pull, 18 sec left: not again")
        playerAuras[seal] = nil; now = now + 20; fire("UNIT_AURA", "player")
        check(click(key, true):find("/cast " .. seal, 1, true), tag .. ": it has run out: the Seal first")
      end
    end
    ns.IsKnown, ns.GetClassToken, TactaraCharDB.active, ns.HelperComp, TactaraCharDB.pressEvery = was.known, was.class, was.active, function() return comp end, was.press
    for k in pairs(playerAuras) do playerAuras[k] = nil end
    ns.Rebuild("test")
  end

  -- Slice and Dice and Rupture last as long as the combo points they spent
  do
    local was = { gcp = GetComboPoints, build = ns.ReadBuild, up = UnitPower }
    local points, talents = 0, {}
    GetComboPoints = function() return points end
    ns.ReadBuild = function() return { talents = { talents = talents } } end
    local tf = ns.trackerFrame._scripts.OnEvent
    local function set(n) points = n; tf(ns.trackerFrame, "UNIT_POWER_UPDATE", "player") end
    ns.SetTrackedSpells(ns.Parse("[priority]\n/cast Slice and Dice @missing Slice and Dice @combo 1\n/cast Rupture @nodebuff Rupture @combo 5"))
    local function left(unit, s) return ns.TrackedRemaining(unit, s) end
    set(0)
    for n, secs in ipairs({ 9, 12, 15, 18, 21 }) do
      now = now + 5; set(n); ns.TrackCast("Slice and Dice"); set(0)            -- the cast is told first
      check(left("player", "Slice and Dice") == secs, n .. " points: " .. tostring(left("player", "Slice and Dice")))
      now = now + 5; set(n); set(0); ns.TrackCast("Slice and Dice")            -- the points are told first
      check(left("player", "Slice and Dice") == secs, n .. " points, already gone: " .. tostring(left("player", "Slice and Dice")))
    end
    now = now + 5; set(5); set(1); ns.TrackCast("Slice and Dice")
    check(left("player", "Slice and Dice") == 21, "Ruthlessness gives one back: still 5 spent")
    now = now + 5; set(5); ns.TrackCast("Rupture"); set(0)
    check(left("target", "Rupture") == 16, "Rupture with 5: 16 sec: " .. tostring(left("target", "Rupture")))
    talents = { ["Improved Slice and Dice"] = 2, ["Blood Splatter"] = 1 }
    now = now + 5; set(2); ns.TrackCast("Slice and Dice"); set(0)
    check(math.abs(left("player", "Slice and Dice") - 15.6) < 0.01, "2 points, Improved Slice and Dice 2/3: 15.6 sec")
    now = now + 5; set(5); ns.TrackCast("Rupture"); set(0)
    check(left("target", "Rupture") == 22, "Blood Splatter: 6 more")
    talents = {}
    -- another target has no points on it: nothing was spent
    now = now + 5; set(4); points = 0; tf(ns.trackerFrame, "PLAYER_TARGET_CHANGED"); set(1); ns.TrackCast("Slice and Dice")
    check(left("player", "Slice and Dice") == 9, "points on the last target don't count: " .. tostring(left("player", "Slice and Dice")))
    -- a length the game showed once isn't used for the next one
    ns.LearnDuration("Slice and Dice", 21); now = now + 5; set(1); ns.TrackCast("Slice and Dice")
    check(left("player", "Slice and Dice") == 9, "the length is never learned")
    -- the helper: asks for it again when it runs out, not at a fixed time
    playerAuras["Slice and Dice"] = nil; inCombat = true
    now = now + 5; set(5); ns.TrackCast("Slice and Dice"); set(2)
    now = now + 16; check(ns.CheckLive({ kind = "missing", arg = "Slice and Dice" }) == false, "5 points, 16 sec later: still up")
    now = now + 3; check(ns.CheckLive({ kind = "missing", arg = "Slice and Dice" }) == true, "3 sec later: running out")
    -- the recorder says how many it took
    local text; local show = ns.ShowCopyText; ns.ShowCopyText = function(_, x) text = x end
    local name = C_Spell.GetSpellName; C_Spell.GetSpellName = function(id) return id == 5171 and "Slice and Dice" or name(id) end
    ns.KeyProbe.Start(); set(2); ns.TrackCast("Slice and Dice"); ns.KeyProbe.Event("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 5171)
    now = now + 4; inCombat = false; playerAuras["Slice and Dice"] = { expirationTime = now + 8, duration = 12 }
    ns.KeyProbe.fought = true; ns.KeyProbe.Event("PLAYER_REGEN_ENABLED"); runTimers()
    check(text and text:find("CAST Slice and Dice (2 combo points, 12.0 sec by Tactara's count)", 1, true)
      and text:find("Slice and Dice: 8.0 sec left by Tactara's count, in the game: 8.0 sec", 1, true), "in the report: " .. tostring(text))
    C_Spell.GetSpellName, ns.ShowCopyText = name, show
    playerAuras["Slice and Dice"] = nil; ns.ForgetTracked("player", "Slice and Dice"); ns.ForgetTracked("target", "Rupture")
    GetComboPoints, ns.ReadBuild, UnitPower = was.gcp, was.build, was.up
    ns.Rebuild("test")
  end

  -- the key bar doesn't show a Seal that's still up as the next press
  do
    local real, left = ns.TrackedRemaining, nil
    ns.TrackedRemaining = function() return left end
    local seal = { spells = { "Seal of Command", "Judgement" }, icon = "Seal of Command", upkeep = { spell = "Seal of Command", unit = "player", seconds = 30 } }
    local alone = { spells = { "Rend" }, icon = "Rend", upkeep = { spell = "Rend", unit = "target", seconds = 15 } }
    local c = { steps = { seal, alone, { spells = { "Holy Strike" }, icon = "Holy Strike" } }, loopStart = 1 }
    check(ns.StepIcon(seal) == "Seal of Command" and ns.PickForStep(c, 1) == "Seal of Command" and ns.StepIcon(alone) == "Rend", "not up: shown")
    left = 20
    check(ns.StepIcon(seal) == "Judgement" and ns.PickForStep(c, 1) == "Judgement" and ns.StepIcon(alone) == nil, "up: the step's fallback, or nothing")
    left = 2
    check(ns.StepIcon(seal) == "Seal of Command", "running out: shown again")
    ns.TrackedRemaining = real
  end
  -- the recorder writes range changes down for a Hunter
  at(BM, 24)
  C_Spell.IsAutoRepeatSpell = C_Spell.IsAutoRepeatSpell or function() return true end
  ns.KeyProbe.Start(); ns.KeyProbe.Range(); ns.KeyProbe.Range(); yards = 3; ns.KeyProbe.Range()
  local shownText; local realShow = ns.ShowCopyText; ns.ShowCopyText = function(_, x) shownText = x end
  ns.KeyProbe.Stop(); ns.ShowCopyText = realShow
  local n = select(2, (shownText or ""):gsub("RANGE in range: Auto Shot", ""))
  check(n == 2 and shownText:find("Auto Shot yes") and shownText:find("Auto Shot no") and shownText:find("Auto Attack"), "/tac probe key: range written down when it changes: " .. n)
  yards = 20
  -- the key: melee has steps of its own, and so do Survival's shots
  for name, want in pairs({ [BM] = "Raptor Strike", [MM] = "Raptor Strike", [SV] = "Arcane Shot" }) do
    at(name, 30)
    local n = 0
    for _, st in ipairs(comp.steps) do if st.spells and st.spells[1] == want then n = n + 1 end end
    check(n >= 2, name .. ": " .. want .. " has its own steps: " .. n)
  end

  -- every class, every level: with every buff up, every debuff on and nothing
  -- else ready, a buff is never suggested as if you needed it
  C_Spell.IsSpellInRange = function() return true end
  local real, bad = ns.CheckLive, {}
  ns.CheckLive = function() return false end
  for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    UnitClass = function() return class, class, 1 end
    for _, r in ipairs(ns.ListRotations(class)) do if r.builtin then
      for level = 1, 60 do
        local known = {}
        for _, e in ipairs(D.BY_LEVEL[class]) do if e[1] <= level then known[e[2]] = true end end
        for _, e in ipairs(D.TALENTS[D.SPEC_OF[r.name]] or {}) do if e[1] <= level then known[e[2]] = true end end
        comp = ns.Compile(ns.Parse(ns.GetRotationText(r.name)), "main", { isKnown = function(s) return known[s] == true end, hasBuff = function() return false end, level = level })
        for _, e in ipairs(comp.priority or {}) do cooldowns[e.spell] = { isActive = true, isOnGCD = false, startTime = now, duration = 60 } end
        if #(comp.priority or {}) > 0 then
          local s, e = top()
          local prep = false
          for _, l in ipairs(comp.priority) do if l.spell == s then for _, c in ipairs(l.live) do if c.kind == "missing" or c.kind == "nopet" then prep = true end end break end end
          if prep and not (e and e.idle) then bad[#bad + 1] = r.name .. " " .. level .. " " .. tostring(s) end
          if e and e.idle and ns.HelperPick() then bad[#bad + 1] = r.name .. " " .. level .. " glows" end
        end
      end
    end end
  end
  check(#bad == 0, "nothing to press is never a buff you have: " .. table.concat(bad, ", ", 1, math.min(#bad, 5)))
  ns.CheckLive = real
  for k in pairs(playerAuras) do playerAuras[k] = nil end
  for k in pairs(targetAuras) do targetAuras[k] = nil end
  for k in pairs(cooldowns) do cooldowns[k] = nil end
  for k in pairs(usable) do usable[k] = nil end
  UnitClass, ns.HelperComp, C_Spell.IsSpellInRange, inCombat, hasTarget, UnitAffectingCombat, UnitExists, nameplates = saved.UnitClass, saved.comp, saved.range, saved.combat, saved.target, saved.affecting, saved.exists, saved.plates
end

-- Hidden values as the game hands them over: no error, just a value Tactara
-- may not compare or use as a key. Each check treats it as "can't tell".
do
  local realSecret = issecretvalue
  local saved = { UnitExists = UnitExists, UnitCreatureType = UnitCreatureType, GetComboPoints = GetComboPoints,
    UnitPower = UnitPower, GetSpellCooldown = C_Spell.GetSpellCooldown, IsSpellInRange = C_Spell.IsSpellInRange,
    lookups = ns.auraLookupsWork }
  issecretvalue = function(v) return type(v) == "string" and v:find("SECRET", 1, true) ~= nil end
  check(ns.IsSecret("SECRET-x") and not ns.IsSecret("Undead") and not ns.IsSecret(nil), "ns.IsSecret asks the game")
  UnitExists = function() return true end
  UnitCreatureType = function() return "SECRET-Undead" end
  check(ns.CheckLive({ kind = "creature", arg = "Undead" }) == nil, "@creature: hidden type -> can't tell")
  GetComboPoints = function() return "SECRET-5" end
  UnitPower = function() return "SECRET-5" end
  local okC, cp = pcall(ns.ComboPoints)
  check(okC and type(cp) == "number", "combo points hidden -> counted from casts: " .. tostring(cp))
  C_Spell.GetSpellCooldown = function() return { startTime = "SECRET-1", duration = "SECRET-2", isOnGCD = false } end
  check(ns.IconCooldown("Rend") == nil, "cooldown hidden -> no sweep")
  C_Spell.IsSpellInRange = function() return "SECRET-true" end
  check(ns.IconInRange("Rend") == nil, "range hidden -> plain")
  ns.auraLookupsWork = nil
  local wasCombat = inCombat; inCombat = false
  ns.NoteAuraSeen({ name = "SECRET-Battle Shout" })
  check(not ns.auraLookupsWork, "a hidden buff name doesn't count as 'the game shows buffs'")
  ns.NoteAuraSeen({ name = "Battle Shout" })
  check(ns.auraLookupsWork == true, "a readable buff name does")
  inCombat = wasCombat
  issecretvalue = realSecret
  UnitExists, UnitCreatureType, GetComboPoints, UnitPower = saved.UnitExists, saved.UnitCreatureType, saved.GetComboPoints, saved.UnitPower
  C_Spell.GetSpellCooldown, C_Spell.IsSpellInRange, ns.auraLookupsWork = saved.GetSpellCooldown, saved.IsSpellInRange, saved.lookups
end

-- 18e) /tac probe taint: after "execution tainted by 'Tactara'" inside
-- Blizzard code (reported on nameplates, 0.19.5), list every value in the
-- game's own tables that addon code tainted, with the addon the game blames.
do
  local realSecret, realNext = issecretvalue, next
  local saved = { CVarCallbackRegistry, NamePlateDriverFrame, C_NamePlate, UISpecialFrames, StaticPopupDialogs,
    OtherAddonList, issecurevariable, TactaraDB.taintCheck }
  issecretvalue = function(v) return v == "SECRET" end
  local tainted = setmetatable({}, { __mode = "k" })
  local function taint(t, k, by) tainted[t] = tainted[t] or {}; tainted[t][k] = by end
  -- no issecurevariable: says so
  issecurevariable = nil
  local shownTitle, shownText
  local realShow = ns.ShowCopyText
  ns.ShowCopyText = function(title, text) shownTitle, shownText = title, text end
  chat = {}
  local ok0, e0 = pcall(SlashCmdList.TACTARA, "probe taint")
  check(ok0 and shownText and shownText:find("doesn't let addons check taint", 1, true),
    "probe taint without issecurevariable: says so: " .. tostring(e0))
  issecurevariable = function(t, k)
    if k == nil then t, k = _G, t end
    if type(k) == "table" then error("bad argument") end
    local by = tainted[t] and tainted[t][k]
    if by then return false, by end
    return true
  end
  CVarCallbackRegistry = { cachable = { nameplateShowAll = true }, cvarValueCache = { nameplateShowAll = "1", nameplateMaxDistance = "40" } }
  taint(CVarCallbackRegistry.cvarValueCache, "nameplateShowAll", "Tactara")
  local locked = { a = 1 }
  NamePlateDriverFrame = { pools = { locked = locked, open = { x = 1 } } }
  next = function(t, k) if t == locked then error("attempted to index a table that cannot be accessed while tainted") end return realNext(t, k) end
  local plate = { UnitFrame = { AurasFrame = { isActive = true, SECRET = true } } }
  taint(plate.UnitFrame.AurasFrame, "SECRET", "Tactara")
  C_NamePlate = { GetNamePlates = function() return { plate } end }
  UISpecialFrames = { "PlayerFrame", "TactaraCopyFrame" }
  taint(UISpecialFrames, 2, "Tactara")
  StaticPopupDialogs = { TACTARA_IMPORT = { text = "x", inner = {} } }
  taint(StaticPopupDialogs, "TACTARA_IMPORT", "Tactara")
  taint(StaticPopupDialogs.TACTARA_IMPORT, "inner", "Tactara")
  OtherAddonList = { entry = true }
  taint(OtherAddonList, "entry", "SomeOtherAddon")
  -- a big addon (Questie taints thousands of globals) must not crowd
  -- Tactara's own out of the report
  BusyAddonList = {}
  for i = 1, 50 do BusyAddonList["k" .. i] = true; taint(BusyAddonList, "k" .. i, "BusyAddon") end
  WeirdKeysList = { [{}] = true }
  taint(_G, "BINDING_NAME_CLICK TactaraMainButton:LeftButton", "Tactara")
  -- the scan itself, in slices
  local job = ns.TaintScan({ maxHits = 10 })
  job.Step(0.2)
  check(not job.done, "the scan works in slices, not all at once")
  local n = 1
  while not job.done and n < 10000 do job.Step(8); n = n + 1 end
  check(job.done, "the scan finishes")
  local paths = {}
  for _, h in ipairs(job.hits) do paths[h.path] = h.by end
  check(paths["CVarCallbackRegistry.cvarValueCache.nameplateShowAll"] == "Tactara", "finds a tainted cached setting")
  check(paths["nameplate1.UnitFrame.AurasFrame[hidden]"] == "Tactara", "looks inside nameplates; a hidden key shows as [hidden]")
  check(paths["UISpecialFrames[2]"] and paths["StaticPopupDialogs.TACTARA_IMPORT"], "finds Tactara's own entries in Blizzard lists")
  check(not paths["StaticPopupDialogs.TACTARA_IMPORT.inner"], "doesn't look inside a value an addon put there")
  check(paths["BINDING_NAME_CLICK TactaraMainButton:LeftButton"], "global names show as written")
  local other, busy = job.others.SomeOtherAddon, job.others.BusyAddon
  check(other and other.count == 1 and other.examples[1] == "OtherAddonList.entry", "says which addon tainted it")
  check(busy and busy.count == 50 and #busy.examples == 8 and not paths["BusyAddonList.k1"] and #job.hits == 5,
    "other addons are counted with a few examples; every Tactara one is kept")
  check((job.uncheckedTypes.table or 0) >= 1 and job.uncheckedTypes.table == job.unchecked,
    "counts the keys the game won't check, by kind")
  check(job.unreadable >= 1, "a table locked to addons is skipped, not an error")
  local text, count = ns.TaintReport(job, 2.5)
  check(count == 2 and text:find("not expected (2): look here first ==\nCVarCallbackRegistry.cvarValueCache.nameplateShowAll\nnameplate1.UnitFrame.AurasFrame[hidden]", 1, true),
    "report: the unexpected ones first: " .. text)
  check(text:find("expected (3)", 1, true) and text:find("UISpecialFrames[2]", 1, true), "report: the expected ones listed apart: " .. text)
  check(text:find("SomeOtherAddon: 1\n   OtherAddonList.entry", 1, true), "report: other addons grouped")
  check(text:find("BusyAddon: 50\n", 1, true) and text:find("   ... and 42 more", 1, true), "report: a big addon is summed up")
  check(text:find("couldn't be checked (" .. job.unchecked .. " table keys)", 1, true), "report: says which keys couldn't be checked")
  -- through the slash command
  shownText = nil
  chat = {}
  local ok1, e1 = pcall(SlashCmdList.TACTARA, "probe taint")
  check(ok1, "/tac probe taint runs: " .. tostring(e1))
  local tf = frames.TactaraTaintCheck
  local m = 0
  while tf and tf:GetScript("OnUpdate") and m < 10000 do tf:GetScript("OnUpdate")(tf, 0.01); m = m + 1 end
  local out = table.concat(chat, "\n")
  check(shownTitle == "Tactara taint check" and shownText and shownText:find("look here first", 1, true),
    "shows the report in a window to copy")
  check(out:find("2 value(s) in the game's tables tainted by Tactara", 1, true), "says how many in chat: " .. out)
  check(TactaraDB.taintCheck and TactaraDB.taintCheck.text == shownText, "saves the report so it survives a /reload")
  -- nothing unexpected
  tainted[CVarCallbackRegistry.cvarValueCache] = nil
  tainted[plate.UnitFrame.AurasFrame] = nil
  chat = {}
  pcall(SlashCmdList.TACTARA, "probe taint")
  m = 0
  while tf and tf:GetScript("OnUpdate") and m < 10000 do tf:GetScript("OnUpdate")(tf, 0.01); m = m + 1 end
  check(table.concat(chat, "\n"):find("nothing unexpected is tainted by Tactara", 1, true), "says when nothing unexpected is tainted")
  ns.ShowCopyText = realShow
  next, issecretvalue = realNext, realSecret
  CVarCallbackRegistry, NamePlateDriverFrame, C_NamePlate, UISpecialFrames, StaticPopupDialogs, OtherAddonList,
    issecurevariable, TactaraDB.taintCheck = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6], saved[7], saved[8]
  BusyAddonList, WeirdKeysList = nil, nil
end

print(fails == 0 and "\nHELPER TEST PASSED" or ("\n" .. fails .. " FAILURE(S)"))
os.exit(fails == 0 and 0 or 1)
