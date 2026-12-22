-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Demon Hunter rotations.
--
-- From the Icy Veins Midnight Havoc rotation page (patch 12.1.5, checked
-- December 21 2026), turned into a one-button sequence. Every spell name is
-- the game's own, from /tac probe spells on a level 80 Havoc Demon Hunter
-- (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Demon Hunter mid-fight yet (/tac probe combat), so
-- there's no helper [priority] list: the helper shows the key's next step.
-- Blade Dance and Chaos Strike need Fury, so they fall back to Felblade and
-- Immolation Aura when you're short. In Metamorphosis they turn into Death
-- Sweep and Annihilation by themselves.
-- Metamorphosis is cast at your feet ([@player]) so you land where you
-- stand. Fel Rush and Vengeful Retreat move you, so the key leaves them to
-- you. Talents you haven't taken are skipped automatically.
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Demon Hunter - Havoc
class: DEMONHUNTER
game: retail
spec: 577
notes: The Hunt and Eye Beam on cooldown, Metamorphosis, Blade Dance and Essence Break, Chaos Strike to spend Fury, Felblade and Immolation Aura to build it. AoE button: more Eye Beam and Blade Dance. Fel Rush and Vengeful Retreat are yours to press.

[keypress]
/startattack [harm,nodead]

# Icy Veins' opener: Immolation Aura, The Hunt, Felblade, Immolation Aura,
# Eye Beam, then Metamorphosis (their Fel Rush and Vengeful Retreat are left
# to you).
[opener]
/cast Immolation Aura
    /cast Felblade
/cast The Hunt
    /cast Felblade
/cast Felblade
    /cast Chaos Strike
/cast Immolation Aura
    /cast Chaos Strike
/cast Eye Beam
/cast [@player] Metamorphosis
    /cast Blade Dance
/cast Blade Dance
    /cast Chaos Strike

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Fury, cooldown), the next line is tried.
[loop]
1x /cast The Hunt
    /cast Eye Beam
    /cast Chaos Strike
1x /cast [@player] Metamorphosis
    /cast Blade Dance
    /cast Chaos Strike
2x /cast Eye Beam
    /cast Blade Dance
    /cast Chaos Strike
1x /cast Essence Break
    /cast Blade Dance
    /cast Chaos Strike
1x /cast Immolation Aura
    /cast Felblade
    /cast Chaos Strike
3x /cast Blade Dance
    /cast Chaos Strike
    /cast Felblade
    /cast Throw Glaive
4x /cast Chaos Strike
    /cast Felblade
    /cast Immolation Aura
    /cast Throw Glaive
2x /cast Felblade
    /cast Immolation Aura
    /cast Chaos Strike
    /cast Throw Glaive

# AoE button: Eye Beam, Blade Dance and Immolation Aura come first.
[aoe]
1x /cast [@player] Metamorphosis
    /cast Blade Dance
    /cast Chaos Strike
1x /cast The Hunt
    /cast Eye Beam
    /cast Blade Dance
3x /cast Eye Beam
    /cast Blade Dance
    /cast Chaos Strike
2x /cast Immolation Aura
    /cast Blade Dance
    /cast Felblade
1x /cast Essence Break
    /cast Blade Dance
    /cast Chaos Strike
4x /cast Blade Dance
    /cast Chaos Strike
    /cast Felblade
    /cast Throw Glaive
3x /cast Chaos Strike
    /cast Felblade
    /cast Throw Glaive
2x /cast Throw Glaive
    /cast Felblade
    /cast Chaos Strike

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Disrupt
/cast Chaos Nova

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Blur @health 50
/cast Darkness @health 35
]=])
