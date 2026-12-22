-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Hunter rotations.
--
-- From the Icy Veins Midnight Beast Mastery rotation page (patch 12.1.7,
-- checked December 21 2026), turned into a one-button sequence. Every spell
-- name is the game's own, from /tac probe spells on a level 80 Beast Mastery
-- Hunter (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Hunter mid-fight yet (/tac probe combat), so there's no
-- helper [priority] list: the helper shows the key's next step.
-- Kill Command and Cobra Shot need Focus, so they fall back to Barbed Shot
-- when you're short. Every press sends your pet in. Call your pet and put
-- Hunter's Mark on the target before the pull. Talents you haven't taken are
-- skipped automatically (Black Arrow is Dark Ranger's).
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Hunter - Beast Mastery
class: HUNTER
game: retail
spec: 253
notes: Bestial Wrath on cooldown, Barbed Shot before both charges are back, Kill Command on cooldown, Cobra Shot with the Focus left over. AoE button: Wild Thrash keeps Beast Cleave up. Call your pet and use Hunter's Mark before the pull.

[keypress]
/petattack [harm,nodead]

# Icy Veins' opener: Barbed Shot twice, Bestial Wrath, Kill Command, Black
# Arrow, Kill Command.
[opener]
/cast Barbed Shot
/cast Barbed Shot
    /cast Kill Command
/cast Bestial Wrath
    /cast Kill Command
/cast Kill Command
    /cast Cobra Shot
/cast Black Arrow
    /cast Kill Command
    /cast Cobra Shot
/cast Kill Command
    /cast Cobra Shot

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Focus, cooldown, no charges), the next line is tried.
[loop]
1x /cast Bestial Wrath
    /cast Barbed Shot
    /cast Kill Command
3x /cast Barbed Shot
    /cast Kill Command
    /cast Cobra Shot
4x /cast Kill Command
    /cast Barbed Shot
    /cast Cobra Shot
3x /cast Cobra Shot
    /cast Kill Command
    /cast Barbed Shot
1x /cast Black Arrow
    /cast Kill Command
    /cast Cobra Shot

# AoE button (Icy Veins: Wild Thrash from 2 enemies, which turns on Beast
# Cleave for 10 seconds).
[aoe]
2x /cast Wild Thrash
    /cast Kill Command
    /cast Barbed Shot
1x /cast Bestial Wrath
    /cast Wild Thrash
    /cast Kill Command
4x /cast Kill Command
    /cast Wild Thrash
    /cast Barbed Shot
    /cast Cobra Shot
2x /cast Barbed Shot
    /cast Kill Command
    /cast Cobra Shot
1x /cast Black Arrow
    /cast Kill Command
    /cast Cobra Shot
2x /cast Cobra Shot
    /cast Kill Command
    /cast Barbed Shot

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Counter Shot
/cast Intimidation

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Exhilaration @health 50
/cast Survival of the Fittest @health 45
/cast Aspect of the Turtle @health 20
]=])
