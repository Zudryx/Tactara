-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Warlock rotations.
--
-- From the Icy Veins Midnight Destruction rotation page (patch 12.1.7,
-- checked December 21 2026), turned into a one-button sequence. Every spell
-- name is the game's own, from /tac probe spells on a level 77 Hellcaller
-- Destruction Warlock (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Warlock mid-fight yet (/tac probe combat), so there's
-- no helper [priority] list: the helper shows the key's next step. The game
-- hides your debuffs mid-fight, so Wither is recast on a count.
-- Chaos Bolt and Shadowburn need Soul Shards, so they fall back to
-- Conflagrate and Incinerate when you're short.
-- Summon Infernal, Rain of Fire and Cataclysm are placed on the ground and
-- Havoc goes on a second target, so the key leaves them to you. Summon your
-- demon before the pull. Talents you haven't taken are skipped
-- automatically (Malevolence, Channel Demonfire).
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Warlock - Destruction
class: WARLOCK
game: retail
spec: 267
notes: Wither kept up, Conflagrate and Soul Fire for Soul Shards, Chaos Bolt and Shadowburn to spend them, Incinerate to fill. AoE button: more Wither and Conflagrate. Summon Infernal, Rain of Fire, Cataclysm and Havoc are yours to place.

[keypress]
/petattack [harm,nodead]

# Icy Veins' opener: Soul Fire, Incinerate, Wither, Conflagrate, Summon
# Infernal (yours), Malevolence, Chaos Bolt, Conflagrate.
[opener]
/cast Soul Fire
    /cast Incinerate
/cast Incinerate
/cast Wither
/cast Conflagrate
    /cast Incinerate
/cast Malevolence
    /cast Chaos Bolt
/cast Chaos Bolt
    /cast Incinerate
/cast Conflagrate
    /cast Incinerate

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Soul Shards, cooldown, no charges), the next line is tried.
[loop]
1x /cast Malevolence
    /cast Conflagrate
    /cast Incinerate
2x /cast Wither
    /cast Conflagrate
    /cast Incinerate
2x /cast Shadowburn
    /cast Conflagrate
    /cast Incinerate
1x /cast Soul Fire
    /cast Conflagrate
    /cast Incinerate
3x /cast Chaos Bolt
    /cast Conflagrate
    /cast Incinerate
2x /cast Conflagrate
    /cast Incinerate
1x /cast Channel Demonfire
    /cast Incinerate
5x /cast Incinerate

# AoE button: Wither and Conflagrate (which spreads your fire with the
# right talents) come first; Rain of Fire and Havoc are yours.
[aoe]
1x /cast Malevolence
    /cast Wither
    /cast Incinerate
2x /cast Wither
    /cast Conflagrate
    /cast Incinerate
3x /cast Conflagrate
    /cast Incinerate
2x /cast Shadowburn
    /cast Incinerate
2x /cast Chaos Bolt
    /cast Incinerate
1x /cast Soul Fire
    /cast Incinerate
1x /cast Channel Demonfire
    /cast Incinerate
4x /cast Incinerate

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Mortal Coil

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Dark Pact @health 50
/cast Mortal Coil @health 55
/cast Unending Resolve @health 35
]=])
