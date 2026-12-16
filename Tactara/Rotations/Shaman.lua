-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: built-in Shaman rotations for WoW Forever.
--
-- Based on the WoW Forever Shaman guides on Warcraft Tavern, wowtbc.gg and
-- Mobalytics, and Blizzard's Forever class deep dive (checked November
-- 2026). Forever changes that matter here:
--   * Totems have a 1-second global cooldown; buff totems last 5 minutes.
--     Fire Nova is now a spell that erupts from your Fire totem.
--   * Weapon imbues last 60 minutes: put yours on before you go out.
--   * Elemental: Lightning Mastery (40, 2-minute cooldown since December 7) is
--     15 seconds of faster Lightning Bolts and Chain Lightning without a
--     cooldown. Lava Burst isn't in the game (not in the talent tree, and no
--     guide lists it). Call of Thunder halves the Mana cost of both Lightning
--     spells since December 7.
--   * Enhancement: Stormstrike every 8 seconds, Rage of the Farseer (40).
--     Icy Veins' leveling build (November 13) skips Rage of the Farseer and
--     takes Water Shield at 46 for Mana instead.
--   * Restoration: Water Shield and Riptide.
--
-- Restoration has no healing button: healing needs you to pick who to heal,
-- so that rotation is the solo damage you level with and you heal your
-- group by hand. Totem timers are Tactara's own: if you walk away from a
-- totem, it's gone before the helper knows.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Shaman - Enhancement
class: SHAMAN
detect: Stormstrike
tree: Enhancement
weapon: two-hand
default: yes
notes: Melee. Pull with Lightning Bolt, then Lightning Shield (Water Shield once you take it, 46 in the leveling build) and Searing Totem up, Stormstrike on cooldown, Flame Shock and Earth Shock between, Rage of the Farseer if you take it. Put your weapon imbue (Rockbiter, later Windfury) on yourself: it lasts an hour. Before Earth Shock (4) there's nothing else to cast: the key pulls and you auto-attack.

# Every press: pull with Lightning Bolt when out of combat (Icy Veins' first
# step at every level: "to pull enemies out of range"), start auto-attack.
# Icy Veins pulls with rank 1 to save Mana; Tactara can't pick a rank, so the
# game casts your highest.
[keypress]
/cast [nocombat,harm,nodead] Lightning Bolt
/startattack [harm,nodead]

[opener]
/cast Water Shield @ifmissing Water Shield
    /cast Lightning Shield @ifmissing Lightning Shield @unless Water Shield
    /cast Searing Totem
/cast Searing Totem
    /cast Stormstrike
    /cast Flame Shock
/cast Stormstrike
    /cast Flame Shock
    /cast Earth Shock

# The Shocks share a cooldown, so a Shock step falls through to the other.
[loop]
3x /cast Stormstrike
    /cast Earth Shock
    /cast Flame Shock
2x /cast Earth Shock
    /cast Stormstrike
    /cast Flame Shock
1x /cast Flame Shock
    /cast Stormstrike
    /cast Earth Shock
1x /cast Rage of the Farseer
    /cast Stormstrike
    /cast Earth Shock
1x /cast Searing Totem
    /cast Stormstrike
    /cast Earth Shock

[aoe]
1x /cast Magma Totem
    /cast Searing Totem
2x /cast Fire Nova
    /cast Stormstrike
    /cast Earth Shock
2x /cast Stormstrike
    /cast Flame Shock
    /cast Earth Shock
1x /cast Chain Lightning
    /cast Stormstrike

[priority]
# Icy Veins' leveling build takes Water Shield at 46 for Mana; it replaces
# Lightning Shield (you can only have one).
/cast Water Shield @missing Water Shield
/cast Lightning Shield @missing Lightning Shield @unless Water Shield
/cast Strength of Earth Totem @missing Strength of Earth Totem
/cast Windfury Totem @missing Windfury Totem
/cast Searing Totem @missing Searing Totem
/cast Magma Totem @enemies 3 @missing Magma Totem
/cast Fire Nova @enemies 3
# At 60 Flame Shock goes up first (Icy Veins and Wowhead, December 2026).
# While leveling it waits for Stormstrike, to save Mana.
/cast Flame Shock @nodebuff Flame Shock @level 60
/cast Rage of the Farseer
/cast Stormstrike
/cast Flame Shock @nodebuff Flame Shock @level below 60
# Icy Veins also casts Lightning Bolt at 5 Maelstrom Weapon stacks. The game
# hides your buffs in a fight, so the helper can't count them: watch for it.
/cast Earth Shock

[interrupt]
/cast Earth Shock

[defensive]
/cast [@player] Healing Wave @health 35
/cast [@player] Lesser Healing Wave @health 45
]=])

ns.RegisterBuiltin([=[
name: Shaman - Elemental
class: SHAMAN
detect: Lightning Mastery
tree: Elemental
weapon: shield
notes: Caster. Searing Totem and Flame Shock up, then Lightning Mastery (40) whenever it's ready and Lightning Bolt to fill. Chain Lightning now and then on one target (not during Lightning Mastery) and all the time on groups.

[opener]
/cast Flame Shock
    /cast Lightning Bolt
/cast Searing Totem
    /cast Lightning Bolt
/cast Lightning Mastery
    /cast Lightning Bolt

[loop]
7x /cast Lightning Bolt
1x /cast Lightning Mastery
    /cast Lightning Bolt
1x /cast Flame Shock
    /cast Lightning Bolt
1x /cast Chain Lightning
    /cast Lightning Bolt
1x /cast Earth Shock
    /cast Lightning Bolt

[aoe]
1x /cast Magma Totem
    /cast Searing Totem
1x /cast Lightning Mastery
    /cast Chain Lightning
    /cast Lightning Bolt
2x /cast Fire Nova
    /cast Chain Lightning
    /cast Lightning Bolt
3x /cast Chain Lightning
    /cast Lightning Bolt
1x /cast Flame Shock
    /cast Lightning Bolt

[priority]
/cast Lightning Shield @missing Lightning Shield
/cast Searing Totem @missing Searing Totem
/cast Magma Totem @enemies 3 @missing Magma Totem
/cast Lightning Mastery @enemies 2
/cast Fire Nova @enemies 3
/cast Chain Lightning @enemies 2
/cast Flame Shock @nodebuff Flame Shock
/cast Lightning Mastery
# On one target Chain Lightning is for between Lightning Masteries: while it's
# up, faster Lightning Bolts do more. (@enemies 1 keeps this line out of the
# buff reminders, which list plain @missing lines.)
/cast Chain Lightning @enemies 1 @missing Lightning Mastery
/cast Lightning Bolt

[interrupt]
/cast Earth Shock

[defensive]
/cast [@player] Healing Wave @health 35
/cast [@player] Lesser Healing Wave @health 45
# Crowd control is off by default. Remove the # to turn it on:
# /cast Earthbind Totem @health 40
]=])

ns.RegisterBuiltin([=[
name: Shaman - Restoration
class: SHAMAN
detect: Riptide
tree: Restoration
weapon: shield
notes: Solo damage for a Restoration Shaman: Water Shield (Lightning Shield before) up, Flame Shock, Lightning Bolt and Earth Shock. Group healing (Riptide, Chain Heal, Healing Wave) is up to you.

[opener]
/cast Water Shield @ifmissing Water Shield
    /cast Lightning Shield @ifmissing Lightning Shield @unless Water Shield
/cast Flame Shock
    /cast Lightning Bolt
/cast Lightning Bolt

[loop]
5x /cast Lightning Bolt
1x /cast Flame Shock
    /cast Lightning Bolt
1x /cast Earth Shock
    /cast Lightning Bolt
1x /cast Searing Totem
    /cast Lightning Bolt

[aoe]
2x /cast Fire Nova
    /cast Chain Lightning
    /cast Lightning Bolt
3x /cast Chain Lightning
    /cast Lightning Bolt
1x /cast Searing Totem
    /cast Lightning Bolt

[priority]
/cast Water Shield @missing Water Shield
/cast Lightning Shield @missing Lightning Shield @unless Water Shield
/cast Mana Spring Totem @missing Mana Spring Totem
/cast Searing Totem @missing Searing Totem
/cast Fire Nova @enemies 3
/cast Chain Lightning @enemies 2
/cast Flame Shock @nodebuff Flame Shock
/cast Lightning Bolt

[interrupt]
/cast Earth Shock

[defensive]
/cast [@player] Riptide @health 60
/cast [@player] Healing Wave @health 35
/cast [@player] Lesser Healing Wave @health 45
]=])
