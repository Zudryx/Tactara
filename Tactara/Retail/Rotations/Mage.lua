-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Mage rotations.
--
-- From the Icy Veins Midnight rotation pages for Arcane, Fire (Sunfury) and
-- Frost (Frostfire) (patch 12.1.7, checked December 21 2026), turned into
-- one-button sequences. Every spell name is the game's own, from /tac probe
-- spells on a level 80 Mage (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Mage mid-fight yet (/tac probe combat), so there's no
-- helper [priority] list: the helper shows the key's next step. It doesn't
-- know yet whether the game shows your Arcane Charges mid-fight, so the key
-- spends them on a count: about four Arcane Blasts per Arcane Barrage.
-- Arcane Missiles falls back to Arcane Blast when the game won't cast it.
-- Talents you haven't taken are skipped automatically (Evocation, Presence
-- of Mind; Arcane Explosion turns into Arcane Pulse by itself if you take it).
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Mage - Arcane
class: MAGE
game: retail
spec: 62
notes: Arcane Blast to build Arcane Charges, Arcane Barrage to spend them, Arcane Missiles on Clearcasting, Touch of the Magi and Arcane Surge on cooldown. AoE button: Arcane Explosion (stand close) and Arcane Orb. Keep Arcane Intellect up yourself.

# Icy Veins' opener: Arcane Surge, Arcane Missiles, Arcane Barrage, then
# Touch of the Magi before the Barrage lands.
[opener]
/cast Arcane Surge
    /cast Arcane Blast
/cast Arcane Missiles
    /cast Arcane Blast
/cast Arcane Barrage
/cast Touch of the Magi
    /cast Arcane Blast
/cast Arcane Blast
/cast Arcane Blast

# Indented lines are fallbacks: when the first spell can't be cast
# (cooldown, no Clearcasting), the next line is tried.
[loop]
1x /cast Arcane Surge
    /cast Arcane Blast
1x /cast Touch of the Magi
    /cast Arcane Blast
6x /cast Arcane Blast
2x /cast Arcane Missiles
    /cast Arcane Blast
2x /cast Arcane Barrage
1x /cast Arcane Orb
    /cast Arcane Blast

# AoE button: Arcane Explosion hits enemies around you, Arcane Orb and
# Arcane Barrage hit the ones in its way.
[aoe]
1x /cast Arcane Surge
    /cast Arcane Explosion
1x /cast Touch of the Magi
    /cast Arcane Explosion
2x /cast Arcane Orb
    /cast Arcane Explosion
5x /cast Arcane Explosion
2x /cast Arcane Barrage
2x /cast Arcane Missiles
    /cast Arcane Explosion

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Counterspell

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Prismatic Barrier @health 70
/cast Mirror Image @health 50
/cast Ice Block @health 15
]=])

ns.RegisterBuiltin([=[
name: Mage - Fire
class: MAGE
game: retail
spec: 63
notes: Fireball to fill, Fire Blast to turn Heating Up into Hot Streak, Pyroblast, Combustion on cooldown, Meteor where your mouse points. AoE button: Flamestrike where your mouse points. Keep Arcane Intellect up yourself.

[opener]
/cast Fireball
/cast Combustion
    /cast Fire Blast
    /cast Pyroblast
/cast Fire Blast
    /cast Pyroblast
/cast Pyroblast
    /cast Fireball
/cast [@cursor] Meteor
    /cast Fireball

# Indented lines are fallbacks: when the first spell can't be cast
# (cooldown, no charges), the next line is tried. Fire Blast and Combustion
# don't use the global cooldown and Fire Blast can go out while you cast,
# so the line under them goes out in the same press. Tactara can't tell yet
# whether you have Hot Streak, so Pyroblast comes on a count: a few
# Fireballs, a Fire Blast, then Pyroblast. Meteor and Flamestrike are placed
# on the ground, so they go where your mouse points ([@cursor]).
[loop]
1x /cast Combustion
    /cast Fire Blast
    /cast Fireball
1x /cast [@cursor] Meteor
    /cast Fireball
3x /cast Pyroblast
    /cast Fireball
3x /cast Fire Blast
    /cast Fireball
1x /cast Scorch
    /cast Fireball
5x /cast Fireball

# AoE button (Icy Veins: Flamestrike instead of Pyroblast from 4 enemies).
[aoe]
1x /cast Combustion
    /cast Fire Blast
    /cast Fireball
1x /cast [@cursor] Meteor
    /cast Fireball
3x /cast [@cursor] Flamestrike
    /cast Pyroblast
    /cast Fireball
3x /cast Fire Blast
    /cast Fireball
1x /cast Dragon's Breath
    /cast Fireball
4x /cast Fireball

[interrupt]
/cast Counterspell

[defensive]
/cast Blazing Barrier @health 70
/cast Mirror Image @health 50
/cast Ice Block @health 15
]=])

ns.RegisterBuiltin([=[
name: Mage - Frost
class: MAGE
game: retail
spec: 64
notes: Flurry, Frozen Orb, Ray of Frost and Comet Storm on cooldown, Ice Lance for Fingers of Frost, Frostfire Bolt to fill (it turns into Glacial Spike by itself). AoE button: Blizzard where your mouse points. Keep Arcane Intellect up yourself.

# Icy Veins' opener (Frostfire): Frostfire Bolt, Ray of Frost, Flurry,
# Frozen Orb.
[opener]
/cast Frostfire Bolt
/cast Ray of Frost
    /cast Frostfire Bolt
/cast Flurry
    /cast Ice Lance
/cast Frozen Orb
    /cast Frostfire Bolt
/cast Ice Lance
    /cast Frostfire Bolt

# Indented lines are fallbacks: when the first spell can't be cast
# (cooldown, no charges), the next line is tried. Tactara can't tell yet
# whether you have Fingers of Frost or Brain Freeze, so Ice Lance and Flurry
# come on a count. Blizzard is placed on the ground, so it goes where your
# mouse points ([@cursor]).
[loop]
1x /cast Ray of Frost
    /cast Frostfire Bolt
1x /cast Comet Storm
    /cast Frostfire Bolt
1x /cast Frozen Orb
    /cast Frostfire Bolt
2x /cast Flurry
    /cast Ice Lance
    /cast Frostfire Bolt
3x /cast Ice Lance
    /cast Frostfire Bolt
6x /cast Frostfire Bolt

# AoE button: Blizzard on cooldown, more Frozen Orb.
[aoe]
1x /cast Ray of Frost
    /cast Frostfire Bolt
1x /cast Comet Storm
    /cast Frostfire Bolt
2x /cast Frozen Orb
    /cast [@cursor] Blizzard
    /cast Frostfire Bolt
2x /cast [@cursor] Blizzard
    /cast Frostfire Bolt
2x /cast Flurry
    /cast Ice Lance
    /cast Frostfire Bolt
3x /cast Ice Lance
    /cast Frostfire Bolt
4x /cast Frostfire Bolt

[interrupt]
/cast Counterspell

[defensive]
/cast Ice Barrier @health 70
/cast Mirror Image @health 50
/cast Ice Block @health 15
]=])
