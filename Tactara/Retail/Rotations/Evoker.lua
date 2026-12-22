-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Evoker rotations.
--
-- From the Icy Veins Midnight Devastation rotation page (patch 12.1.7,
-- checked December 21 2026), turned into a one-button sequence. Every spell
-- name is the game's own, from /tac probe spells on a level 71 Devastation
-- Evoker (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at an Evoker mid-fight yet (/tac probe combat), so there's
-- no helper [priority] list: the helper shows the key's next step.
-- Fire Breath and Eternity Surge are empowered: tap the key for level 1,
-- which is what Icy Veins asks for on one target. Tip the Scales (AoE
-- button) makes the next Eternity Surge instant at full power.
-- Disintegrate needs 3 Essence (or Essence Burst), so it falls back to
-- Living Flame when you're short. Deep Breath and Hover move you, so the
-- key leaves them to you.
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Evoker - Devastation
class: EVOKER
game: retail
spec: 1467
notes: Fire Breath and Eternity Surge on cooldown (tap for level 1), Disintegrate to spend Essence, Dragonrage on cooldown, Living Flame to fill. AoE button: Pyre and Tip the Scales. Deep Breath and Hover are yours to press.

# Icy Veins' opener: Living Flame, Dragonrage, Eternity Surge, Fire Breath,
# Disintegrate until you're out of Essence (their Deep Breath is yours).
[opener]
/cast Living Flame
/cast Dragonrage
    /cast Eternity Surge
/cast Eternity Surge
    /cast Fire Breath
/cast Fire Breath
    /cast Disintegrate
/cast Disintegrate
    /cast Living Flame
/cast Disintegrate
    /cast Living Flame

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Essence, cooldown), the next line is tried.
[loop]
1x /cast Dragonrage
    /cast Fire Breath
    /cast Living Flame
2x /cast Fire Breath
    /cast Eternity Surge
    /cast Disintegrate
    /cast Living Flame
2x /cast Eternity Surge
    /cast Fire Breath
    /cast Disintegrate
    /cast Living Flame
4x /cast Disintegrate
    /cast Living Flame
4x /cast Living Flame
    /cast Azure Strike

# AoE button (Icy Veins: Pyre from 5 enemies, Disintegrate below): Tip the
# Scales makes Eternity Surge instant and full power.
[aoe]
1x /cast Dragonrage
    /cast Fire Breath
    /cast Pyre
1x /cast Tip the Scales
    /cast Eternity Surge
    /cast Fire Breath
    /cast Pyre
2x /cast Fire Breath
    /cast Eternity Surge
    /cast Pyre
2x /cast Eternity Surge
    /cast Fire Breath
    /cast Pyre
4x /cast Pyre
    /cast Living Flame
    /cast Azure Strike
2x /cast Living Flame
    /cast Azure Strike
3x /cast Azure Strike

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Quell
/cast Tail Swipe

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Obsidian Scales @health 50
/cast Verdant Embrace @health 45
/cast Emerald Blossom @health 60
]=])
