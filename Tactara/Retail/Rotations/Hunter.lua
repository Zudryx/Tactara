-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Hunter rotations.
--
-- From the Icy Veins Midnight rotation pages for Beast Mastery,
-- Marksmanship and Survival (patch 12.1.7, checked December 21 2026), turned
-- into one-button sequences. Every spell name is the game's own, from /tac
-- probe spells on a level 80 Hunter (tests/retail_spells).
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

ns.RegisterBuiltin([=[
name: Hunter - Marksmanship
class: HUNTER
game: retail
spec: 254
notes: Aimed Shot and Rapid Fire on cooldown, Arcane Shot to spend Precise Shots, Trueshot and Explosive Shot on cooldown, Steady Shot to fill, Volley where your mouse points. AoE button: Multi-Shot for Trick Shots.

# Icy Veins' opener (Sentinel): Aimed Shot, Black Arrow, Explosive Shot
# twice, Volley, Trueshot, then Aimed Shot.
[opener]
/cast Aimed Shot
/cast Black Arrow
    /cast Explosive Shot
    /cast Arcane Shot
/cast Explosive Shot
    /cast Rapid Fire
/cast [@cursor] Volley
    /cast Trueshot
/cast Trueshot
    /cast Aimed Shot
/cast Aimed Shot
    /cast Arcane Shot
/cast Arcane Shot
    /cast Steady Shot

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Focus, cooldown, no charges), the next line is tried. Volley is
# placed on the ground, so it goes where your mouse points ([@cursor]).
# Kill Shot turns into Black Arrow by itself for Dark Ranger.
[loop]
1x /cast Trueshot
    /cast Aimed Shot
    /cast Steady Shot
2x /cast Explosive Shot
    /cast Aimed Shot
    /cast Steady Shot
1x /cast [@cursor] Volley
    /cast Aimed Shot
    /cast Steady Shot
1x /cast Moonlight Chakram
    /cast Steady Shot
3x /cast Aimed Shot
    /cast Rapid Fire
    /cast Steady Shot
2x /cast Rapid Fire
    /cast Aimed Shot
    /cast Steady Shot
4x /cast Arcane Shot
    /cast Steady Shot
1x /cast Kill Shot
    /cast Black Arrow
    /cast Arcane Shot
    /cast Steady Shot
3x /cast Steady Shot

# AoE button (Icy Veins): Multi-Shot spends Precise Shots and starts Trick
# Shots, then Rapid Fire and Aimed Shot hit several enemies.
[aoe]
1x /cast Trueshot
    /cast Multi-Shot
2x /cast Explosive Shot
    /cast Multi-Shot
    /cast Steady Shot
1x /cast [@cursor] Volley
    /cast Multi-Shot
1x /cast Moonlight Chakram
    /cast Multi-Shot
4x /cast Multi-Shot
    /cast Steady Shot
2x /cast Rapid Fire
    /cast Aimed Shot
    /cast Steady Shot
3x /cast Aimed Shot
    /cast Rapid Fire
    /cast Steady Shot
2x /cast Steady Shot

[interrupt]
/cast Counter Shot
/cast Intimidation

[defensive]
/cast Exhilaration @health 50
/cast Survival of the Fittest @health 45
/cast Aspect of the Turtle @health 20
]=])

ns.RegisterBuiltin([=[
name: Hunter - Survival
class: HUNTER
game: retail
spec: 255
notes: Kill Command for Tip of the Spear, Wildfire Bomb, Boomstick and Takedown on cooldown, Raptor Strike to fill. Every press sends your pet in. Call your pet before the pull; Harpoon is yours to press.

[keypress]
/startattack [harm,nodead]
/petattack [harm,nodead]

# Icy Veins' opener: Wildfire Bomb, Kill Command, Takedown, Kill Command,
# Wildfire Bomb twice, Boomstick, Raptor Strike.
[opener]
/cast Wildfire Bomb
    /cast Kill Command
/cast Kill Command
    /cast Raptor Strike
/cast Takedown
    /cast Raptor Strike
/cast Kill Command
    /cast Raptor Strike
/cast Wildfire Bomb
    /cast Raptor Strike
/cast Boomstick
    /cast Raptor Strike
/cast Raptor Strike
    /cast Kill Command

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Focus, cooldown, no charges), the next line is tried.
[loop]
1x /cast Takedown
    /cast Kill Command
    /cast Raptor Strike
2x /cast Wildfire Bomb
    /cast Kill Command
    /cast Raptor Strike
1x /cast Boomstick
    /cast Kill Command
    /cast Raptor Strike
1x /cast Moonlight Chakram
    /cast Raptor Strike
4x /cast Kill Command
    /cast Raptor Strike
5x /cast Raptor Strike
    /cast Kill Command

# AoE button: Wildfire Bomb and Boomstick first.
[aoe]
1x /cast Takedown
    /cast Wildfire Bomb
    /cast Raptor Strike
3x /cast Wildfire Bomb
    /cast Kill Command
    /cast Raptor Strike
2x /cast Boomstick
    /cast Wildfire Bomb
    /cast Raptor Strike
3x /cast Kill Command
    /cast Raptor Strike
4x /cast Raptor Strike
    /cast Kill Command

[interrupt]
/cast Muzzle
/cast Intimidation

[defensive]
/cast Exhilaration @health 50
/cast Survival of the Fittest @health 45
/cast Aspect of the Turtle @health 20
]=])
