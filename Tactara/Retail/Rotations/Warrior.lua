-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Warrior rotations.
--
-- From the Icy Veins Midnight Fury rotation page (patch 12.1.5, checked
-- December 21 2026), turned into a one-button sequence. Every spell name is
-- the game's own, from /tac probe spells on a level 80 Fury Warrior
-- (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Warrior mid-fight yet (/tac probe combat), so there's
-- no helper [priority] list: the helper shows the key's next step.
-- Rampage needs 80 Rage, so it falls back to Bloodthirst or Raging Blow when
-- you're short. Execute only goes off below 20% or on a Sudden Death proc.
-- Talents you haven't taken are skipped automatically (Avatar, Bladestorm,
-- Thunder Clap). Bloodbath and Crushing Blow replace Bloodthirst and Raging
-- Blow by themselves during Recklessness, if you have the talent.
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Warrior - Fury
class: WARRIOR
game: retail
spec: 72
notes: Rampage when you have the Rage, Bloodthirst and Raging Blow to build it, Execute below 20% or on Sudden Death, Recklessness and Odyn's Fury on cooldown. AoE button: Whirlwind first so Bloodthirst and Raging Blow hit everything. Keep Battle Shout up yourself.

[keypress]
/startattack [harm,nodead]

# Icy Veins' opener: Charge, Recklessness, Avatar, Rampage, Bladestorm,
# then Rampage and Execute. Charge falls back to Bloodthirst when you're
# already in melee range.
[opener]
/cast Charge
    /cast Bloodthirst
/cast Recklessness
    /cast Bloodthirst
/cast Avatar
    /cast Rampage
    /cast Raging Blow
/cast Rampage
    /cast Raging Blow
/cast Bladestorm
    /cast Odyn's Fury
    /cast Bloodthirst
/cast Rampage
    /cast Execute
    /cast Raging Blow
/cast Execute
    /cast Bloodthirst

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Rage, cooldown, wrong target health), the next line is tried.
# Recklessness and Avatar don't use the global cooldown, so the line under
# them goes out in the same press.
[loop]
1x /cast Recklessness
    /cast Rampage
    /cast Bloodthirst
1x /cast Avatar
    /cast Rampage
    /cast Bloodthirst
1x /cast Odyn's Fury
    /cast Rampage
    /cast Raging Blow
1x /cast Bladestorm
    /cast Rampage
    /cast Raging Blow
3x /cast Rampage
    /cast Execute
    /cast Bloodthirst
    /cast Raging Blow
2x /cast Execute
    /cast Raging Blow
    /cast Bloodthirst
3x /cast Bloodthirst
    /cast Raging Blow
    /cast Rampage
3x /cast Raging Blow
    /cast Bloodthirst
    /cast Rampage
    /cast Whirlwind

# AoE button: Whirlwind makes your next Bloodthirsts and Raging Blows hit
# nearby enemies too (Improved Whirlwind), Thunder Clap if you took it.
[aoe]
1x /cast Recklessness
    /cast Whirlwind
2x /cast Whirlwind
    /cast Rampage
1x /cast Odyn's Fury
    /cast Rampage
    /cast Whirlwind
1x /cast Bladestorm
    /cast Rampage
    /cast Whirlwind
1x /cast Thunder Clap
    /cast Whirlwind
2x /cast Rampage
    /cast Bloodthirst
    /cast Raging Blow
2x /cast Bloodthirst
    /cast Raging Blow
    /cast Whirlwind
2x /cast Raging Blow
    /cast Bloodthirst
    /cast Whirlwind
1x /cast Execute
    /cast Bloodthirst
    /cast Whirlwind

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Pummel
/cast Storm Bolt
/cast Shockwave

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Enraged Regeneration @health 40
/cast Impending Victory @health 60
/cast Rallying Cry @health 30
]=])
