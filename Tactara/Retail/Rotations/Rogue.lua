-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Rogue rotations.
--
-- From the Icy Veins Midnight rotation pages for Assassination (Fatebound),
-- Outlaw and Subtlety (Trickster) (patch 12.1.7, checked December 21 2026),
-- turned into one-button sequences. Every spell name is the game's own,
-- from /tac probe spells on a level 80 Rogue (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Rogue mid-fight yet (/tac probe combat), so there's no
-- helper [priority] list: the helper shows the key's next step. It doesn't
-- know yet whether the game shows your combo points mid-fight, so the key
-- spends them on a count: about two Mutilates (4 or more combo points) per
-- Envenom or Rupture.
-- Icy Veins Vanishes for a stronger Garrote before Deathmark; Vanish drops
-- you out of the fight, so the key leaves it to you. Apply Deadly and
-- Amplifying Poison yourself. Talents you haven't taken are skipped
-- automatically (Crimson Tempest, Thistle Tea).
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Rogue - Assassination
class: ROGUE
game: retail
spec: 259
notes: Garrote and Rupture kept up, Mutilate to build combo points, Envenom to spend them, Deathmark and Kingsbane together with Shiv. AoE button: Fan of Knives (Crimson Tempest first if you took it). Poisons and Vanish are yours.

[keypress]
/startattack [harm,nodead]

# Opener from stealth: Garrote, Mutilate, Rupture, Deathmark with Kingsbane
# and Shiv, then Mutilate into Envenom.
[opener]
/cast Garrote
/cast Mutilate
/cast Rupture
/cast Deathmark
    /cast Kingsbane
/cast Kingsbane
    /cast Mutilate
/cast Shiv
    /cast Mutilate
/cast Mutilate
/cast Envenom

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Energy, cooldown), the next line is tried.
[loop]
1x /cast Deathmark
    /cast Mutilate
1x /cast Kingsbane
    /cast Mutilate
1x /cast Shiv
    /cast Mutilate
1x /cast Garrote
    /cast Mutilate
1x /cast Rupture
    /cast Envenom
3x /cast Envenom
    /cast Mutilate
6x /cast Mutilate
1x /cast Thistle Tea
    /cast Mutilate

# AoE button: Crimson Tempest spreads your bleeds if you took it, Fan of
# Knives builds combo points.
[aoe]
1x /cast Crimson Tempest
    /cast Fan of Knives
1x /cast Deathmark
    /cast Fan of Knives
1x /cast Kingsbane
    /cast Fan of Knives
1x /cast Garrote
    /cast Fan of Knives
1x /cast Rupture
    /cast Envenom
2x /cast Envenom
    /cast Fan of Knives
1x /cast Shiv
    /cast Fan of Knives
6x /cast Fan of Knives

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Kick
/cast Kidney Shot

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Crimson Vial @health 50
/cast Feint @health 45
/cast Evasion @health 35
/cast Cloak of Shadows @health 30
]=])

ns.RegisterBuiltin([=[
name: Rogue - Outlaw
class: ROGUE
game: retail
spec: 260
notes: Roll the Bones and Adrenaline Rush on cooldown, Sinister Strike to build combo points, Between the Eyes and Dispatch to spend them, Pistol Shot on Opportunity. AoE button: Blade Flurry first. Poisons are yours.

[keypress]
/startattack [harm,nodead]

[opener]
/cast Ambush
    /cast Sinister Strike
/cast Roll the Bones
    /cast Sinister Strike
/cast Adrenaline Rush
    /cast Sinister Strike
/cast Sinister Strike
/cast Sinister Strike
/cast Between the Eyes
    /cast Dispatch

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Energy, cooldown), the next line is tried. Adrenaline Rush doesn't
# use the global cooldown, so the line under it goes out in the same press.
# Tactara doesn't know yet whether the game shows your combo points
# mid-fight, so the key spends them on a count: about four builders per
# finisher (Icy Veins: Dispatch and Between the Eyes at 6).
[loop]
1x /cast Roll the Bones
    /cast Sinister Strike
1x /cast Adrenaline Rush
    /cast Sinister Strike
1x /cast Blade Rush
    /cast Sinister Strike
1x /cast Keep It Rolling
    /cast Sinister Strike
1x /cast Preparation
    /cast Sinister Strike
1x /cast Killing Spree
    /cast Dispatch
1x /cast Between the Eyes
    /cast Dispatch
2x /cast Dispatch
    /cast Sinister Strike
1x /cast Pistol Shot
    /cast Sinister Strike
7x /cast Sinister Strike

# AoE button (Icy Veins: Blade Flurry whenever a second enemy is in reach).
[aoe]
2x /cast Blade Flurry
    /cast Sinister Strike
1x /cast Roll the Bones
    /cast Sinister Strike
1x /cast Adrenaline Rush
    /cast Sinister Strike
1x /cast Blade Rush
    /cast Sinister Strike
1x /cast Killing Spree
    /cast Dispatch
1x /cast Between the Eyes
    /cast Dispatch
2x /cast Dispatch
    /cast Sinister Strike
1x /cast Pistol Shot
    /cast Sinister Strike
6x /cast Sinister Strike

[interrupt]
/cast Kick
/cast Kidney Shot

[defensive]
/cast Crimson Vial @health 50
/cast Feint @health 45
/cast Evasion @health 35
/cast Cloak of Shadows @health 30
]=])

ns.RegisterBuiltin([=[
name: Rogue - Subtlety
class: ROGUE
game: retail
spec: 261
notes: Shadow Blades and Shadow Dance with Secret Technique, Shadowstrike in Stealth and Shadow Dance, Backstab otherwise, Eviscerate to spend combo points, Goremaw's Bite on cooldown. AoE button: Shuriken Storm and Black Powder. Poisons are yours.

[keypress]
/startattack [harm,nodead]

# Icy Veins' opener (from Stealth): Shadowstrike, Eviscerate, Goremaw's
# Bite, Shadow Blades, Shadow Dance and Secret Technique.
[opener]
/cast Shadowstrike
    /cast Backstab
/cast Eviscerate
/cast Goremaw's Bite
    /cast Backstab
/cast Shadow Blades
    /cast Shadow Dance
    /cast Backstab
/cast Shadow Dance
    /cast Shadowstrike
    /cast Backstab
/cast Secret Technique
    /cast Eviscerate

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Energy, cooldown, not in Stealth), the next line is tried. Shadow
# Blades and Shadow Dance don't use the global cooldown, so the line under
# them goes out in the same press. Shadowstrike only works in Stealth or
# Shadow Dance, so it falls back to Backstab. Tactara doesn't know yet
# whether the game shows your combo points mid-fight, so the key spends them
# on a count (Icy Veins: finishers at 6). Eviscerate turns into Coup de
# Grace by itself for Trickster.
[loop]
1x /cast Goremaw's Bite
    /cast Shadowstrike
    /cast Backstab
1x /cast Shadow Blades
    /cast Shadowstrike
    /cast Backstab
1x /cast Shadow Dance
    /cast Shadowstrike
    /cast Backstab
1x /cast Secret Technique
    /cast Eviscerate
3x /cast Eviscerate
    /cast Shadowstrike
    /cast Backstab
12x /cast Shadowstrike
    /cast Backstab

# AoE button (Icy Veins): Shuriken Storm builds, Black Powder spends.
[aoe]
1x /cast Goremaw's Bite
    /cast Shuriken Storm
1x /cast Shadow Blades
    /cast Shuriken Storm
1x /cast Shadow Dance
    /cast Shuriken Storm
1x /cast Secret Technique
    /cast Black Powder
3x /cast Black Powder
    /cast Shuriken Storm
10x /cast Shuriken Storm

[interrupt]
/cast Kick
/cast Kidney Shot

[defensive]
/cast Crimson Vial @health 50
/cast Feint @health 45
/cast Evasion @health 35
/cast Cloak of Shadows @health 30
]=])
