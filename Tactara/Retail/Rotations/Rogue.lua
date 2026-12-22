-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Rogue rotations.
--
-- From the Icy Veins Midnight Assassination rotation page (Fatebound, patch
-- 12.1.7, checked December 21 2026), turned into a one-button sequence.
-- Every spell name is the game's own, from /tac probe spells on a level 80
-- Assassination Rogue (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Rogue mid-fight yet (/tac probe combat), so there's no
-- helper [priority] list: the helper shows the key's next step. It doesn't
-- know yet whether the game shows your combo points mid-fight, so the key
-- spends them on a count: about two Mutilates (4 or more combo points) per
-- Envenom or Rupture.
-- Icy Veins Vanishes for a stronger Garrote before Deathmark; Vanish drops
-- you out of the fight, so the key leaves it to you. Apply Deadly and
-- Amplifying Poison yourself. Talents you haven't taken are skipped
-- automatically (Crimson Tempest, Thistle Tea).
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Rogue - Assassination
class: ROGUE
game: retail
spec: 259
notes: Garrote and Rupture kept up, Mutilate to build combo points, Envenom to spend them, Deathmark and Kingsbane together with Shiv. AoE button: Fan of Knives (Crimson Tempest first if you took it). Poisons and Vanish are yours.

[keypress]
/startattack [harm,nodead]

# Opener from stealth: Garrote, Mutilate, Rupture, Deathmark with Kingsbane
# and Shiv, then Mutilate into Envenom.
[opener]
/cast Garrote
/cast Mutilate
/cast Rupture
/cast Deathmark
    /cast Kingsbane
/cast Kingsbane
    /cast Mutilate
/cast Shiv
    /cast Mutilate
/cast Mutilate
/cast Envenom

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Energy, cooldown), the next line is tried.
[loop]
1x /cast Deathmark
    /cast Mutilate
1x /cast Kingsbane
    /cast Mutilate
1x /cast Shiv
    /cast Mutilate
1x /cast Garrote
    /cast Mutilate
1x /cast Rupture
    /cast Envenom
3x /cast Envenom
    /cast Mutilate
6x /cast Mutilate
1x /cast Thistle Tea
    /cast Mutilate

# AoE button: Crimson Tempest spreads your bleeds if you took it, Fan of
# Knives builds combo points.
[aoe]
1x /cast Crimson Tempest
    /cast Fan of Knives
1x /cast Deathmark
    /cast Fan of Knives
1x /cast Kingsbane
    /cast Fan of Knives
1x /cast Garrote
    /cast Fan of Knives
1x /cast Rupture
    /cast Envenom
2x /cast Envenom
    /cast Fan of Knives
1x /cast Shiv
    /cast Fan of Knives
6x /cast Fan of Knives

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Kick
/cast Kidney Shot

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Crimson Vial @health 50
/cast Feint @health 45
/cast Evasion @health 35
/cast Cloak of Shadows @health 30
]=])
