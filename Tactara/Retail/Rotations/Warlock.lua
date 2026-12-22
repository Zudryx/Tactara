-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Warlock rotations.
--
-- From the Icy Veins Midnight rotation pages for Destruction, Affliction and
-- Demonology (patch 12.1.7, checked December 21 2026), turned into one-button
-- sequences. Every spell name is the game's own, from /tac probe spells on a
-- level 77 Warlock (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Warlock mid-fight yet (/tac probe combat), so there's
-- no helper [priority] list: the helper shows the key's next step. The game
-- hides your debuffs mid-fight, so Wither is recast on a count.
-- Chaos Bolt and Shadowburn need Soul Shards, so they fall back to
-- Conflagrate and Incinerate when you're short.
-- Spells placed on the ground can't be aimed at your target by a macro, so
-- Summon Infernal and Cataclysm land where your mouse points ([@cursor]).
-- Rain of Fire is cast plainly: take its targeted version (the talent
-- choice) and it lands on your target. Havoc goes on a second target, so
-- the key leaves it to you. Summon your demon before the pull. Talents you
-- haven't taken are skipped automatically (Malevolence, Channel Demonfire,
-- Cataclysm).
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Warlock - Destruction
class: WARLOCK
game: retail
spec: 267
notes: Wither kept up, Conflagrate and Soul Fire for Soul Shards, Chaos Bolt and Shadowburn to spend them, Incinerate to fill, Summon Infernal and Cataclysm where your mouse points. AoE button: Rain of Fire (take its targeted version), more Wither and Conflagrate. Havoc is yours to press.

[keypress]
/petattack [harm,nodead]

# Icy Veins' opener: Soul Fire, Incinerate, Wither, Cataclysm,
# Conflagrate, Summon Infernal, Malevolence, Chaos Bolt, Conflagrate.
[opener]
/cast Soul Fire
    /cast Incinerate
/cast Incinerate
/cast Wither
/cast [@cursor] Cataclysm
    /cast Conflagrate
/cast Conflagrate
    /cast Incinerate
/cast [@cursor] Summon Infernal
    /cast Malevolence
/cast Malevolence
    /cast Chaos Bolt
/cast Chaos Bolt
    /cast Incinerate
/cast Conflagrate
    /cast Incinerate

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Soul Shards, cooldown, no charges), the next line is tried.
[loop]
1x /cast [@cursor] Summon Infernal
    /cast Conflagrate
    /cast Incinerate
1x /cast Malevolence
    /cast Conflagrate
    /cast Incinerate
1x /cast [@cursor] Cataclysm
    /cast Conflagrate
    /cast Incinerate
2x /cast Wither
    /cast Conflagrate
    /cast Incinerate
2x /cast Shadowburn
    /cast Conflagrate
    /cast Incinerate
1x /cast Soul Fire
    /cast Conflagrate
    /cast Incinerate
3x /cast Chaos Bolt
    /cast Conflagrate
    /cast Incinerate
2x /cast Conflagrate
    /cast Incinerate
1x /cast Channel Demonfire
    /cast Incinerate
5x /cast Incinerate

# AoE button (Icy Veins: Rain of Fire from 3 enemies): Rain of Fire spends
# Soul Shards, Wither and Conflagrate (which spreads your fire with the
# right talents) keep everything burning.
[aoe]
1x /cast [@cursor] Summon Infernal
    /cast Rain of Fire
    /cast Incinerate
1x /cast Malevolence
    /cast Wither
    /cast Incinerate
1x /cast [@cursor] Cataclysm
    /cast Rain of Fire
    /cast Incinerate
3x /cast Rain of Fire
    /cast Conflagrate
    /cast Incinerate
2x /cast Wither
    /cast Conflagrate
    /cast Incinerate
3x /cast Conflagrate
    /cast Incinerate
2x /cast Shadowburn
    /cast Incinerate
1x /cast Chaos Bolt
    /cast Incinerate
1x /cast Soul Fire
    /cast Incinerate
1x /cast Channel Demonfire
    /cast Incinerate
4x /cast Incinerate

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Mortal Coil

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Dark Pact @health 50
/cast Mortal Coil @health 55
/cast Unending Resolve @health 35
]=])

ns.RegisterBuiltin([=[
name: Warlock - Affliction
class: WARLOCK
game: retail
spec: 265
notes: Agony and Corruption (Wither for Hellcaller) kept up, Haunt, Malevolence, Dark Harvest and Summon Darkglare on cooldown, Unstable Affliction to spend Soul Shards, Drain Soul or Shadow Bolt to fill. AoE button: Seed of Corruption. Summon your demon before the pull.

[keypress]
/petattack [harm,nodead]

# Icy Veins' opener: Haunt, Shadow Bolt, Agony, Corruption, Wither,
# Malevolence, Unstable Affliction, Dark Harvest, Summon Darkglare.
[opener]
/cast Haunt
    /cast Shadow Bolt
/cast Agony
/cast Wither
    /cast Corruption
/cast Malevolence
    /cast Unstable Affliction
    /cast Shadow Bolt
/cast Unstable Affliction
    /cast Shadow Bolt
/cast Dark Harvest
    /cast Shadow Bolt
/cast Summon Darkglare
    /cast Shadow Bolt

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Soul Shards, cooldown), the next line is tried. The game hides
# your debuffs mid-fight, so Agony and Corruption are recast on a count.
# Wither replaces Corruption for Hellcaller; Drain Soul replaces Shadow Bolt
# if you take it.
[loop]
1x /cast Summon Darkglare
    /cast Shadow Bolt
1x /cast Malevolence
    /cast Shadow Bolt
1x /cast Dark Harvest
    /cast Shadow Bolt
2x /cast Haunt
    /cast Drain Soul
    /cast Shadow Bolt
2x /cast Agony
2x /cast Wither
    /cast Corruption
3x /cast Unstable Affliction
    /cast Drain Soul
    /cast Shadow Bolt
6x /cast Drain Soul
    /cast Shadow Bolt

# AoE button (Icy Veins): Agony on many enemies, Seed of Corruption to
# spread Corruption or Wither and spend Soul Shards.
[aoe]
1x /cast Summon Darkglare
    /cast Seed of Corruption
1x /cast Malevolence
    /cast Seed of Corruption
1x /cast Dark Harvest
    /cast Seed of Corruption
1x /cast Haunt
    /cast Shadow Bolt
3x /cast Agony
4x /cast Seed of Corruption
    /cast Drain Soul
    /cast Shadow Bolt
1x /cast Unstable Affliction
    /cast Shadow Bolt
3x /cast Drain Soul
    /cast Shadow Bolt

[interrupt]
/cast Mortal Coil

[defensive]
/cast Dark Pact @health 50
/cast Mortal Coil @health 55
/cast Drain Life @health 40
/cast Unending Resolve @health 35
]=])

ns.RegisterBuiltin([=[
name: Warlock - Demonology
class: WARLOCK
game: retail
spec: 266
notes: Call Dreadstalkers and Summon Demonic Tyrant on cooldown, Hand of Gul'dan to spend Soul Shards, Demonbolt on Demonic Core, Shadow Bolt to fill, your Grimoires and Doomguard when they're ready. AoE button: Implosion. Summon your Felguard before the pull.

[keypress]
/petattack [harm,nodead]

# Icy Veins' opener: Demonbolt twice, Power Siphon, Shadow Bolt, Summon
# Doomguard, Grimoires, Shadow Bolts, Call Dreadstalkers, Summon Demonic
# Tyrant, Hand of Gul'dan.
[opener]
/cast Demonbolt
    /cast Shadow Bolt
/cast Power Siphon
    /cast Shadow Bolt
/cast Shadow Bolt
/cast Summon Doomguard
    /cast Shadow Bolt
/cast Grimoire: Imp Lord
    /cast Grimoire: Fel Ravager
    /cast Shadow Bolt
/cast Shadow Bolt
/cast Call Dreadstalkers
    /cast Shadow Bolt
/cast Summon Demonic Tyrant
    /cast Hand of Gul'dan
/cast Hand of Gul'dan
    /cast Shadow Bolt

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Soul Shards, cooldown), the next line is tried. Tactara can't tell
# yet how many Wild Imps or Demonic Cores you have, so Demonbolt comes on a
# count and Implosion is on the AoE button only.
[loop]
1x /cast Grimoire: Imp Lord
    /cast Grimoire: Fel Ravager
    /cast Shadow Bolt
1x /cast Summon Demonic Tyrant
    /cast Hand of Gul'dan
    /cast Shadow Bolt
1x /cast Summon Doomguard
    /cast Shadow Bolt
1x /cast Power Siphon
    /cast Shadow Bolt
2x /cast Call Dreadstalkers
    /cast Hand of Gul'dan
    /cast Shadow Bolt
3x /cast Hand of Gul'dan
    /cast Shadow Bolt
2x /cast Demonbolt
    /cast Shadow Bolt
6x /cast Shadow Bolt

[aoe]
1x /cast Grimoire: Imp Lord
    /cast Grimoire: Fel Ravager
    /cast Shadow Bolt
1x /cast Summon Demonic Tyrant
    /cast Hand of Gul'dan
1x /cast Summon Doomguard
    /cast Shadow Bolt
2x /cast Call Dreadstalkers
    /cast Hand of Gul'dan
    /cast Shadow Bolt
4x /cast Hand of Gul'dan
    /cast Shadow Bolt
2x /cast Implosion
    /cast Shadow Bolt
2x /cast Demonbolt
    /cast Shadow Bolt
4x /cast Shadow Bolt

[interrupt]
/cast Mortal Coil

[defensive]
/cast Dark Pact @health 50
/cast Mortal Coil @health 55
/cast Drain Life @health 40
/cast Unending Resolve @health 35
]=])
