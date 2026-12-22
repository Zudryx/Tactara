-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Demon Hunter rotations.
--
-- From the Icy Veins Midnight rotation pages for Havoc, Vengeance and
-- Devourer (patch 12.1.5-12.1.7, checked December 21 2026), turned into
-- one-button sequences. Every spell name is the game's own, from /tac probe
-- spells on a level 80 Demon Hunter (tests/retail_spells).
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
# to you). Out of a fight the key repeats its first step until the fight
# starts, so it opens with Felblade (Throw Glaive if it's not ready) to
# reach your target first.
[opener]
/cast Felblade
    /cast Throw Glaive
/cast Immolation Aura
    /cast Chaos Strike
/cast The Hunt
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

ns.RegisterBuiltin([=[
name: Demon Hunter - Vengeance
class: DEMONHUNTER
game: retail
spec: 581
notes: Tank. Fracture to build Fury and Soul Fragments, Soul Cleave and Spirit Bomb to spend them, Fiery Brand, Metamorphosis, Fel Devastation and your Sigils on cooldown, Demon Spikes now and then. Use your own defensives too: the key doesn't know how much damage you're taking.

[keypress]
/startattack [harm,nodead]

# Sigils land at your feet ([@player]): you're standing in the enemies.
# Out of a fight the key repeats its first step until the fight starts, so
# it opens with Fracture (Throw Glaive from range) to reach your target.
[opener]
/cast Fracture
    /cast Demon's Bite
    /cast Throw Glaive
/cast [@player] Sigil of Flame
    /cast Fracture
/cast Immolation Aura
    /cast Fracture
/cast Fiery Brand
    /cast Fracture
/cast Fracture
    /cast Demon's Bite
/cast Fel Devastation
    /cast Soul Cleave
/cast Spirit Bomb
    /cast Soul Cleave
/cast Soul Cleave
    /cast Fracture

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Fury, cooldown, no charges), the next line is tried. Demon Spikes
# doesn't use the global cooldown, so the line under it goes out in the
# same press. Fracture replaces Demon's Bite once you take it.
[loop]
1x /cast Demon Spikes
    /cast Fracture
    /cast Demon's Bite
1x /cast Fiery Brand
    /cast Soul Cleave
    /cast Fracture
1x /cast Metamorphosis
    /cast Soul Cleave
    /cast Fracture
1x /cast [@player] Sigil of Spite
    /cast Fracture
    /cast Demon's Bite
1x /cast Soul Carver
    /cast Fracture
    /cast Demon's Bite
1x /cast Spirit Bomb
    /cast Soul Cleave
    /cast Fracture
1x /cast Immolation Aura
    /cast Fracture
    /cast Demon's Bite
1x /cast Fel Devastation
    /cast Soul Cleave
    /cast Fracture
1x /cast [@player] Sigil of Flame
    /cast Fracture
    /cast Demon's Bite
3x /cast Soul Cleave
    /cast Fracture
    /cast Demon's Bite
    /cast Felblade
4x /cast Fracture
    /cast Demon's Bite
    /cast Felblade
    /cast Soul Cleave
    /cast Throw Glaive

# AoE button: Spirit Bomb, Fel Devastation, Immolation Aura and Sigil of
# Flame come first (Icy Veins: Fiery Brand before Metamorphosis).
[aoe]
1x /cast Demon Spikes
    /cast Fracture
    /cast Demon's Bite
1x /cast Fiery Brand
    /cast Spirit Bomb
    /cast Fracture
1x /cast Metamorphosis
    /cast Spirit Bomb
    /cast Fracture
2x /cast Spirit Bomb
    /cast Soul Cleave
    /cast Fracture
1x /cast Soul Carver
    /cast Fracture
2x /cast Immolation Aura
    /cast Fracture
    /cast Demon's Bite
1x /cast Fel Devastation
    /cast Spirit Bomb
    /cast Soul Cleave
1x /cast [@player] Sigil of Flame
    /cast Fracture
1x /cast [@player] Sigil of Spite
    /cast Fracture
2x /cast Soul Cleave
    /cast Fracture
    /cast Demon's Bite
4x /cast Fracture
    /cast Demon's Bite
    /cast Felblade
    /cast Soul Cleave

[interrupt]
/cast Disrupt
/cast Chaos Nova

[defensive]
/cast Demon Spikes @health 75
/cast Fiery Brand @health 50
/cast Metamorphosis @health 35
/cast Darkness @health 30
]=])

ns.RegisterBuiltin([=[
name: Demon Hunter - Devourer
class: DEMONHUNTER
game: retail
spec: 1480
notes: Consume and Reap to gather Souls and Fury, Soul Immolation kept up, Voidblade and The Hunt before Void Metamorphosis, Void Ray at 100 Fury, Collapsing Star in Void Metamorphosis. AoE button: Eradicate. Vengeful Retreat and Shift are yours to press.

# Icy Veins' opener: Soul Immolation, Consume and Reap until Voidblade, The
# Hunt and Void Metamorphosis line up, then Void Ray and Collapsing Star.
# Out of a fight the key repeats its first step until the fight starts, so
# it opens with Consume on your target and Soul Immolation comes second.
[opener]
/cast Consume
/cast Soul Immolation
    /cast Consume
/cast Reap
    /cast Consume
/cast Consume
/cast Voidblade
    /cast Consume
/cast The Hunt
    /cast Consume
/cast Void Metamorphosis
    /cast Void Ray
    /cast Consume
/cast Void Ray
    /cast Consume
/cast Collapsing Star
    /cast Consume

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Souls or Fury, cooldown), the next line is tried. Void
# Metamorphosis only works once you've gathered enough Souls, and Void Ray
# needs 100 Fury. In Void Metamorphosis, Consume and Reap turn into Devour
# and Cull by themselves.
[loop]
1x /cast Void Metamorphosis
    /cast Void Ray
    /cast Consume
1x /cast The Hunt
    /cast Reap
    /cast Consume
1x /cast Voidblade
    /cast Consume
1x /cast Soul Immolation
    /cast Consume
2x /cast Collapsing Star
    /cast Void Ray
    /cast Reap
    /cast Consume
2x /cast Void Ray
    /cast Reap
    /cast Consume
3x /cast Reap
    /cast Consume
6x /cast Consume

# AoE button: Eradicate when it's ready (Icy Veins: with 10 Souls on the
# ground), then the same as one target.
[aoe]
1x /cast Void Metamorphosis
    /cast Eradicate
    /cast Consume
1x /cast The Hunt
    /cast Eradicate
    /cast Consume
1x /cast Voidblade
    /cast Consume
1x /cast Soul Immolation
    /cast Consume
2x /cast Collapsing Star
    /cast Eradicate
    /cast Void Ray
    /cast Consume
3x /cast Eradicate
    /cast Void Ray
    /cast Reap
    /cast Consume
2x /cast Void Ray
    /cast Reap
    /cast Consume
2x /cast Reap
    /cast Consume
5x /cast Consume

[interrupt]
/cast Disrupt

[defensive]
/cast Blur @health 50
/cast Darkness @health 35
]=])
