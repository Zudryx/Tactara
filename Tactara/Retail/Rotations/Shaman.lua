-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Shaman rotations.
--
-- From the Icy Veins Midnight rotation pages for Elemental (Farseer) and
-- Enhancement (Stormbringer) and the Restoration damage guide (patch
-- 12.1.7, checked December 21 2026), turned into one-button sequences.
-- Every spell name is the game's own, from /tac probe spells on a level 80
-- Shaman (tests/retail_spells). Restoration gets the solo damage; healing
-- needs you to pick who to heal, so that stays with you.
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Shaman mid-fight yet (/tac probe combat), so there's no
-- helper [priority] list: the helper shows the key's next step. The game
-- hides your debuffs mid-fight, so Flame Shock is recast on a count.
-- Elemental Blast needs Maelstrom, so it falls back to Lava Burst and
-- Lightning Bolt when you're short. Lightning Bolt turns into Tempest by
-- itself when it procs.
-- Earthquake is cast plainly: with its targeted version (the talent
-- choice) it lands on your target. Talents you haven't taken are skipped
-- automatically (Voltaic Blaze, Ancestral Swiftness, Earth Shock).
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Shaman - Elemental
class: SHAMAN
game: retail
spec: 262
notes: Flame Shock kept up, Lava Burst, Elemental Blast to spend Maelstrom, Stormkeeper and Ascendance on cooldown, Lightning Bolt to fill. AoE button: Earthquake (its targeted version) and Chain Lightning. Keep Lightning Shield and Flametongue Weapon up.

# Icy Veins' opener: Stormkeeper, Lava Burst, Ancestral Swiftness,
# Ascendance, Lightning Bolt, Lava Burst, Elemental Blast. Out of a fight
# the key repeats its first step until the fight starts, so it opens with
# Flame Shock on your target (Stormkeeper alone is a buff on you and would
# never start it); Flame Shock also makes Lava Burst crit.
[opener]
/cast Flame Shock
    /cast Lightning Bolt
/cast Stormkeeper
    /cast Lava Burst
/cast Lava Burst
    /cast Lightning Bolt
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

# AoE button: Earthquake spends Maelstrom (Icy Veins: from 4 enemies,
# Elemental Blast below), Chain Lightning fills, Flame Shock (Voltaic Blaze
# if you took it) on your target.
[aoe]
1x /cast Stormkeeper
    /cast Chain Lightning
1x /cast Ascendance
    /cast Chain Lightning
1x /cast Voltaic Blaze
    /cast Flame Shock
    /cast Chain Lightning
3x /cast Earthquake
    /cast Elemental Blast
    /cast Chain Lightning
1x /cast Elemental Blast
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

ns.RegisterBuiltin([=[
name: Shaman - Enhancement
class: SHAMAN
game: retail
spec: 263
notes: Stormstrike, Lava Lash and Crash Lightning on cooldown, Voltaic Blaze or Flame Shock, Lightning Bolt to spend Maelstrom Weapon, Doom Winds, Sundering and Ascendance when they're ready. AoE button: Chain Lightning. Keep your weapon imbues and Lightning Shield up.

[keypress]
/startattack [harm,nodead]

# Surging Totem lands at your feet ([@player]): you're in melee.
[opener]
/cast Voltaic Blaze
    /cast Flame Shock
/cast [@player] Surging Totem
    /cast Stormstrike
/cast Sundering
    /cast Stormstrike
/cast Doom Winds
    /cast Stormstrike
/cast Stormstrike
    /cast Lava Lash
/cast Crash Lightning
    /cast Lava Lash

# Indented lines are fallbacks: when the first spell can't be cast
# (cooldown), the next line is tried. Doom Winds doesn't use the global
# cooldown, so the line under it goes out in the same press. Tactara can't
# tell yet how many Maelstrom Weapon stacks you have, so Lightning Bolt
# comes on a count (Icy Veins: at 10 stacks; it turns into Tempest by
# itself). Stormstrike turns into Windstrike during Ascendance.
[loop]
1x /cast Voltaic Blaze
    /cast Flame Shock
    /cast Stormstrike
1x /cast [@player] Surging Totem
    /cast Stormstrike
1x /cast Sundering
    /cast Stormstrike
1x /cast Doom Winds
    /cast Stormstrike
1x /cast Ascendance
    /cast Stormstrike
1x /cast Primordial Storm
    /cast Stormstrike
2x /cast Crash Lightning
    /cast Stormstrike
    /cast Lava Lash
2x /cast Lightning Bolt
    /cast Stormstrike
4x /cast Stormstrike
    /cast Lava Lash
    /cast Crash Lightning
3x /cast Lava Lash
    /cast Stormstrike
    /cast Crash Lightning
1x /cast Flame Shock
    /cast Lava Lash

# AoE button (Icy Veins): Crash Lightning, Sundering and Chain Lightning
# come first.
[aoe]
1x /cast Voltaic Blaze
    /cast Flame Shock
    /cast Crash Lightning
1x /cast [@player] Surging Totem
    /cast Crash Lightning
1x /cast Sundering
    /cast Crash Lightning
1x /cast Ascendance
    /cast Crash Lightning
1x /cast Doom Winds
    /cast Crash Lightning
1x /cast Primordial Storm
    /cast Crash Lightning
3x /cast Crash Lightning
    /cast Stormstrike
    /cast Lava Lash
2x /cast Chain Lightning
    /cast Lightning Bolt
    /cast Stormstrike
3x /cast Stormstrike
    /cast Lava Lash
2x /cast Lava Lash
    /cast Stormstrike

[interrupt]
/cast Wind Shear

[defensive]
/cast Astral Shift @health 40
/cast Healing Surge @health 45
/cast Earth Elemental @health 30
]=])

ns.RegisterBuiltin([=[
name: Shaman - Restoration
class: SHAMAN
game: retail
spec: 264
notes: Solo damage for a Restoration Shaman: Flame Shock kept up, Lava Burst whenever it's ready, Lightning Bolt to fill, Healing Rain (Acid Rain) where your mouse points. AoE button: Chain Lightning. Healing your group is up to you.

# Icy Veins' damage rotation: Healing Rain with Acid Rain on cooldown, Flame
# Shock on each target, Lava Burst whenever it's ready, Lightning Bolt
# otherwise (Chain Lightning on groups). Healing Rain is placed on the
# ground, so it goes where your mouse points ([@cursor]); it only hurts
# enemies with Acid Rain. Flame Shock is recast on a count because the game
# hides your debuffs mid-fight.
[opener]
/cast Flame Shock
/cast Lava Burst
    /cast Lightning Bolt
/cast Lightning Bolt

[loop]
1x /cast [@cursor] Healing Rain
    /cast Lava Burst
    /cast Lightning Bolt
2x /cast Flame Shock
    /cast Lava Burst
    /cast Lightning Bolt
3x /cast Lava Burst
    /cast Lightning Bolt
7x /cast Lightning Bolt

[aoe]
2x /cast [@cursor] Healing Rain
    /cast Chain Lightning
2x /cast Flame Shock
    /cast Chain Lightning
1x /cast Lava Burst
    /cast Chain Lightning
7x /cast Chain Lightning

[interrupt]
/cast Wind Shear

[defensive]
/cast Astral Shift @health 40
/cast [@player] Riptide @health 70
/cast [@player] Healing Wave @health 45
/cast Earth Elemental @health 30
]=])
