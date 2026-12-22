-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Monk rotations.
--
-- From the Icy Veins Midnight Windwalker rotation page (Conduit of the
-- Celestials, patch 12.1.7, checked December 21 2026), turned into a
-- one-button sequence. Every spell name is the game's own, from /tac probe
-- spells on a level 80 Windwalker Monk (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Monk mid-fight yet (/tac probe combat), so there's no
-- helper [priority] list: the helper shows the key's next step.
-- Your spenders need Chi, so they fall back to Tiger Palm when you're short.
-- The steps are spread so the same spell rarely comes twice in a row (Hit
-- Combo), but a fallback can still repeat one.
-- Flying Serpent Kick moves you, so the key leaves it to you. Talents you
-- haven't taken are skipped automatically (Whirling Dragon Punch).
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Monk - Windwalker
class: MONK
game: retail
spec: 269
notes: Invoke Xuen and Zenith on cooldown, Strike of the Windlord and Fists of Fury, Rising Sun Kick and Blackout Kick to spend Chi, Tiger Palm to build it, Touch of Death when it's ready. AoE button: Spinning Crane Kick.

[keypress]
/startattack [harm,nodead]

# Icy Veins' opener: Tiger Palm, Invoke Xuen, Zenith, Strike of the
# Windlord, Fists of Fury, Rising Sun Kick, Fists of Fury again if it reset.
[opener]
/cast Tiger Palm
/cast Invoke Xuen, the White Tiger
    /cast Blackout Kick
/cast Zenith
    /cast Rising Sun Kick
/cast Strike of the Windlord
    /cast Whirling Dragon Punch
    /cast Rising Sun Kick
/cast Fists of Fury
    /cast Tiger Palm
/cast Rising Sun Kick
    /cast Blackout Kick
/cast Fists of Fury
    /cast Blackout Kick
    /cast Tiger Palm

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Chi or Energy, cooldown), the next line is tried.
[loop]
1x /cast Invoke Xuen, the White Tiger
    /cast Tiger Palm
1x /cast Zenith
    /cast Rising Sun Kick
    /cast Blackout Kick
1x /cast Touch of Death
    /cast Blackout Kick
    /cast Tiger Palm
1x /cast Strike of the Windlord
    /cast Whirling Dragon Punch
    /cast Rising Sun Kick
    /cast Tiger Palm
2x /cast Fists of Fury
    /cast Rising Sun Kick
    /cast Tiger Palm
3x /cast Rising Sun Kick
    /cast Blackout Kick
    /cast Tiger Palm
4x /cast Tiger Palm
    /cast Blackout Kick
4x /cast Blackout Kick
    /cast Tiger Palm

# AoE button (Icy Veins: from 2 enemies): Spinning Crane Kick spends Chi,
# Fists of Fury and Strike of the Windlord on cooldown.
[aoe]
1x /cast Invoke Xuen, the White Tiger
    /cast Spinning Crane Kick
1x /cast Zenith
    /cast Fists of Fury
    /cast Spinning Crane Kick
1x /cast Strike of the Windlord
    /cast Whirling Dragon Punch
    /cast Fists of Fury
2x /cast Fists of Fury
    /cast Spinning Crane Kick
    /cast Tiger Palm
4x /cast Spinning Crane Kick
    /cast Tiger Palm
3x /cast Tiger Palm
    /cast Blackout Kick
2x /cast Rising Sun Kick
    /cast Spinning Crane Kick
    /cast Tiger Palm
2x /cast Blackout Kick
    /cast Tiger Palm

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Spear Hand Strike
/cast Leg Sweep
/cast Paralysis

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Touch of Karma @health 50
/cast Fortifying Brew @health 35
]=])
