-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Mage rotations.
--
-- From the Icy Veins Midnight Arcane rotation page (patch 12.1.7, checked
-- December 21 2026), turned into a one-button sequence. Every spell name is
-- the game's own, from /tac probe spells on a level 80 Arcane Mage
-- (tests/retail_spells).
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
