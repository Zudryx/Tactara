-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Evoker rotations.
--
-- From the Icy Veins Midnight Devastation and Augmentation rotation pages
-- and the Preservation leveling guide's damage rotation (patch 12.1.7,
-- checked December 21 2026), turned into one-button sequences. Every spell
-- name is the game's own, from /tac probe spells on a level 71 Evoker
-- (tests/retail_spells). Preservation gets the solo damage you level with;
-- healing needs you to pick who to heal, so that stays with you.
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at an Evoker mid-fight yet (/tac probe combat), so there's
-- no helper [priority] list: the helper shows the key's next step.
-- Fire Breath and Eternity Surge are empowered: tap the key for level 1,
-- which is what Icy Veins asks for on one target. Tip the Scales (AoE
-- button) makes the next Eternity Surge instant at full power.
-- Disintegrate needs 3 Essence (or Essence Burst), so it falls back to
-- Living Flame when you're short. Deep Breath flies you to where your
-- mouse points ([@cursor]): a macro can't aim it at your target. Hover is
-- yours to press.
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Evoker - Devastation
class: EVOKER
game: retail
spec: 1467
notes: Fire Breath and Eternity Surge on cooldown (tap for level 1), Disintegrate to spend Essence, Dragonrage on cooldown, Living Flame to fill, Deep Breath toward your mouse. AoE button: Pyre and Tip the Scales. Hover is yours to press.

# Icy Veins' opener: Living Flame, Deep Breath, Dragonrage, Eternity Surge,
# Fire Breath, Disintegrate until you're out of Essence.
[opener]
/cast Living Flame
/cast [@cursor] Deep Breath
    /cast Dragonrage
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
1x /cast [@cursor] Deep Breath
    /cast Disintegrate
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
1x /cast [@cursor] Deep Breath
    /cast Pyre
    /cast Azure Strike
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

ns.RegisterBuiltin([=[
name: Evoker - Augmentation
class: EVOKER
game: retail
spec: 1473
notes: Ebon Might kept up, Prescience, Fire Breath and Upheaval on cooldown (Tip the Scales for a full-power Fire Breath), Eruption to spend Essence, Living Flame to fill, Breath of Eons toward your mouse. AoE button: Azure Strike to fill.

# Icy Veins' priority: Ebon Might, Breath of Eons, Prescience, Tip the
# Scales with Fire Breath, Upheaval, Eruption, then fillers.
[opener]
/cast Living Flame
/cast Ebon Might
    /cast Living Flame
/cast Prescience
    /cast Living Flame
/cast Tip the Scales
    /cast Fire Breath
/cast Fire Breath
    /cast Upheaval
/cast Upheaval
    /cast Eruption
/cast Eruption
    /cast Living Flame

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Essence, cooldown), the next line is tried. Tip the Scales doesn't
# use the global cooldown, so Fire Breath goes out instantly at full power
# in the same press. Fire Breath and Upheaval are empowered: tap for level
# 1. Breath of Eons flies you toward your mouse ([@cursor]): a macro can't
# aim it at your target.
[loop]
2x /cast Ebon Might
    /cast Eruption
    /cast Living Flame
1x /cast [@cursor] Breath of Eons
    /cast Living Flame
1x /cast Prescience
    /cast Living Flame
1x /cast Tip the Scales
    /cast Fire Breath
    /cast Upheaval
    /cast Living Flame
2x /cast Fire Breath
    /cast Upheaval
    /cast Eruption
    /cast Living Flame
2x /cast Upheaval
    /cast Fire Breath
    /cast Eruption
    /cast Living Flame
1x /cast Time Skip
    /cast Living Flame
3x /cast Eruption
    /cast Living Flame
5x /cast Living Flame
    /cast Azure Strike

# AoE button: Azure Strike instead of Living Flame (Icy Veins: from 2
# enemies, without Pupil of Alexstrasza).
[aoe]
2x /cast Ebon Might
    /cast Eruption
    /cast Azure Strike
1x /cast [@cursor] Breath of Eons
    /cast Azure Strike
1x /cast Prescience
    /cast Azure Strike
1x /cast Tip the Scales
    /cast Fire Breath
    /cast Upheaval
2x /cast Fire Breath
    /cast Upheaval
    /cast Eruption
2x /cast Upheaval
    /cast Fire Breath
    /cast Eruption
1x /cast Time Skip
    /cast Azure Strike
3x /cast Eruption
    /cast Azure Strike
4x /cast Azure Strike
1x /cast Living Flame
    /cast Azure Strike

[interrupt]
/cast Quell
/cast Tail Swipe

[defensive]
/cast Obsidian Scales @health 50
/cast Verdant Embrace @health 45
/cast Emerald Blossom @health 60
]=])

ns.RegisterBuiltin([=[
name: Evoker - Preservation
class: EVOKER
game: retail
spec: 1468
notes: Solo damage for a Preservation Evoker: Fire Breath on cooldown, Disintegrate when you have the Essence, Living Flame to fill, Deep Breath toward your mouse. Healing your group (Echo, Reversion, Dream Breath) is up to you.

# Icy Veins (Preservation leveling guide, damage rotation): Deep Breath and
# Fire Breath on cooldown, Disintegrate with Essence, Living Flame when you
# have none and Fire Breath is on cooldown. Deep Breath flies you toward
# your mouse ([@cursor]); Fire Breath is empowered: tap for level 1.
[opener]
/cast Living Flame
/cast Fire Breath
    /cast Living Flame
/cast Disintegrate
    /cast Living Flame

[loop]
1x /cast [@cursor] Deep Breath
    /cast Fire Breath
    /cast Living Flame
2x /cast Fire Breath
    /cast Disintegrate
    /cast Living Flame
3x /cast Disintegrate
    /cast Living Flame
6x /cast Living Flame
    /cast Azure Strike

# AoE button: Azure Strike to fill.
[aoe]
1x /cast [@cursor] Deep Breath
    /cast Fire Breath
    /cast Azure Strike
2x /cast Fire Breath
    /cast Disintegrate
    /cast Azure Strike
2x /cast Disintegrate
    /cast Azure Strike
5x /cast Azure Strike
    /cast Living Flame

[interrupt]
/cast Quell
/cast Tail Swipe

[defensive]
/cast Obsidian Scales @health 50
/cast Verdant Embrace @health 50
/cast Emerald Blossom @health 60
]=])
