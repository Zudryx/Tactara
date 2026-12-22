-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Druid rotations.
--
-- From the Icy Veins Midnight Feral rotation page (Wildstalker, patch
-- 12.1.5, checked December 21 2026), turned into a one-button sequence.
-- Every spell name is the game's own, from /tac probe spells on a level 80
-- Feral Druid (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Druid mid-fight yet (/tac probe combat), so there's no
-- helper [priority] list: the helper shows the key's next step. It doesn't
-- know yet whether the game shows your combo points mid-fight, so the key
-- spends them on a count: about four builders per finisher.
-- Moonfire and Regrowth would take you out of Cat Form without Lunar
-- Inspiration, so the key leaves them out. Talents you haven't taken are
-- skipped automatically (Primal Wrath, Feral Frenzy, Convoke the Spirits).
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Druid - Feral
class: DRUID
game: retail
spec: 103
notes: Tiger's Fury and Berserk on cooldown, Rake and Rip kept up, Shred to build combo points, Ferocious Bite to spend them. AoE button: Swipe to build, Primal Wrath if you took it. Cat Form when you're in no form.

[keypress]
/cast [noform] Cat Form
/startattack [harm,nodead]

# Icy Veins' opener: Tiger's Fury and Rake, Berserk, Feral Frenzy, Rip,
# Convoke the Spirits, Ferocious Bite. Without Feral Frenzy the key builds
# with Shred before the Rip.
[opener]
/cast Tiger's Fury
    /cast Rake
/cast Berserk
    /cast Shred
/cast Feral Frenzy
    /cast Shred
/cast Shred
/cast Shred
/cast Rip
/cast Convoke the Spirits
    /cast Shred
/cast Shred
/cast Ferocious Bite

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Energy, cooldown), the next line is tried. Tiger's Fury and
# Berserk don't use the global cooldown, so the line under them goes out
# in the same press.
[loop]
1x /cast Tiger's Fury
    /cast Rake
    /cast Shred
1x /cast Berserk
    /cast Shred
1x /cast Feral Frenzy
    /cast Shred
1x /cast Convoke the Spirits
    /cast Shred
2x /cast Rake
    /cast Shred
1x /cast Rip
    /cast Ferocious Bite
3x /cast Ferocious Bite
    /cast Shred
9x /cast Shred

# AoE button: Swipe builds, Primal Wrath spreads Rip (Rip on your target if
# you didn't take it), Rake on your target.
[aoe]
1x /cast Tiger's Fury
    /cast Swipe
1x /cast Berserk
    /cast Swipe
1x /cast Feral Frenzy
    /cast Swipe
1x /cast Convoke the Spirits
    /cast Swipe
2x /cast Primal Wrath
    /cast Rip
1x /cast Ferocious Bite
    /cast Swipe
2x /cast Rake
    /cast Swipe
7x /cast Swipe

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Skull Bash

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Survival Instincts @health 40
/cast Barkskin @health 55
]=])
