-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Shaman rotations.
--
-- From the Icy Veins Midnight Elemental rotation page (Farseer, patch
-- 12.1.7, checked December 21 2026), turned into a one-button sequence.
-- Every spell name is the game's own, from /tac probe spells on a level 80
-- Elemental Shaman (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Shaman mid-fight yet (/tac probe combat), so there's no
-- helper [priority] list: the helper shows the key's next step. The game
-- hides your debuffs mid-fight, so Flame Shock is recast on a count.
-- Elemental Blast needs Maelstrom, so it falls back to Lava Burst and
-- Lightning Bolt when you're short. Lightning Bolt turns into Tempest by
-- itself when it procs.
-- Earthquake is placed on the ground, so the key leaves it to you (press
-- it on groups). Talents you haven't taken are skipped automatically
-- (Voltaic Blaze, Ancestral Swiftness, Earth Shock).
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Shaman - Elemental
class: SHAMAN
game: retail
spec: 262
notes: Flame Shock kept up, Lava Burst, Elemental Blast to spend Maelstrom, Stormkeeper and Ascendance on cooldown, Lightning Bolt to fill. AoE button: Chain Lightning. Earthquake is yours to place; keep Lightning Shield and Flametongue Weapon up.

# Icy Veins' opener: Stormkeeper, Lava Burst, Ancestral Swiftness,
# Ascendance, Lightning Bolt, Lava Burst, Elemental Blast (with Flame Shock
# early so Lava Burst crits).
[opener]
/cast Stormkeeper
/cast Flame Shock
/cast Lava Burst
/cast Ancestral Swiftness
    /cast Ascendance
/cast Ascendance
    /cast Lightning Bolt
/cast Lightning Bolt
/cast Lava Burst
    /cast Lightning Bolt
/cast Elemental Blast
    /cast Earth Shock
    /cast Lightning Bolt

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Maelstrom, cooldown, no charges), the next line is tried.
[loop]
1x /cast Stormkeeper
    /cast Lava Burst
    /cast Lightning Bolt
1x /cast Ascendance
    /cast Lava Burst
    /cast Lightning Bolt
1x /cast Ancestral Swiftness
    /cast Lava Burst
    /cast Lightning Bolt
2x /cast Flame Shock
    /cast Lava Burst
    /cast Lightning Bolt
3x /cast Lava Burst
    /cast Elemental Blast
    /cast Lightning Bolt
3x /cast Elemental Blast
    /cast Earth Shock
    /cast Lava Burst
    /cast Lightning Bolt
5x /cast Lightning Bolt

# AoE button: Chain Lightning fills, Elemental Blast spends, Flame Shock
# (Voltaic Blaze if you took it) on your target.
[aoe]
1x /cast Stormkeeper
    /cast Chain Lightning
1x /cast Ascendance
    /cast Chain Lightning
1x /cast Voltaic Blaze
    /cast Flame Shock
    /cast Chain Lightning
2x /cast Elemental Blast
    /cast Earth Shock
    /cast Chain Lightning
1x /cast Lava Burst
    /cast Chain Lightning
6x /cast Chain Lightning

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Wind Shear

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Astral Shift @health 40
/cast Healing Surge @health 45
/cast Earth Elemental @health 30
]=])
