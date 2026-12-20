-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Death Knight rotations.
--
-- From the Icy Veins Midnight rotation pages for Blood, Frost and Unholy
-- (patch 12.1.7, updated November 30 2026; checked December 19 2026), turned
-- into one-button sequences. Every spell name is the game's own, from
-- /tac probe spells on level 80 Death Knights (tests/retail_spells).
--
-- What Tactara can see mid-fight (/tac probe combat on level 80 Death
-- Knights, test 99): whether each spell is usable (enough runes or Runic
-- Power) and whether a proc has lit it up (Killing Machine on Obliterate and
-- Frostscythe, Vampiric Strike), and your runes. Hidden: Runic Power itself,
-- charges left, cooldown times, and every buff and debuff.
-- So Frost, whose priorities run on procs, has a helper [priority] list.
-- Buffs and debuffs only show out of combat and as a fight starts
-- (/tac probe auras): Bone Shield 30 seconds, Coagulopathy 15, Blood
-- Plague 24. Blood's list times them from your casts (Marrowrend, Death
-- Strike, Blood Boil). Unholy's runs on Lesser Ghoul stacks, which the
-- game hides, so its helper shows the key's next step.
--
-- Talents and hero talents you haven't taken are skipped automatically:
-- Breath of Sindragosa, Reaper's Mark (Deathbringer), Frostscythe,
-- Consumption and Abomination Limb are only cast if you have them, and
-- Remorseless Winter drops out with Frozen Dominion (Pillar of Frost
-- casts it for you then).
-- You can edit any of these in game with /tac. Your edits are saved
-- separately, and "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Death Knight - Frost
class: DEATHKNIGHT
game: retail
spec: 251
notes: Obliterate and Frost Strike, Howling Blast for Rime and Frost Fever, Pillar of Frost with Empower Rune Weapon and Frostwyrm's Fury. AoE button: Frostscythe, Glacial Advance and Remorseless Winter for 3 or more enemies.

[keypress]
/startattack [harm,nodead]

# Icy Veins' opener: Empower Rune Weapon, Obliterate, Remorseless Winter,
# then Pillar of Frost with Breath of Sindragosa or Reaper's Mark and your
# ghoul, Frostwyrm's Fury, Obliterate.
[opener]
/cast Empower Rune Weapon
    /cast Obliterate
/cast Obliterate
/cast Remorseless Winter
/cast Pillar of Frost
    /cast Breath of Sindragosa
    /cast Reaper's Mark
/cast Reaper's Mark
/cast Raise Dead
/cast Frostwyrm's Fury
/cast Obliterate

# Indented lines are fallbacks: when the first spell can't be cast (no
# runes, not enough Runic Power, cooldown), the next line is tried.
# Pillar of Frost doesn't use the global cooldown, so the spell under it
# goes out in the same press. Breath of Sindragosa (talent) follows Pillar:
# Icy Veins pools 60 Runic Power for it.
[loop]
1x /cast Pillar of Frost
    /cast Breath of Sindragosa
    /cast Obliterate
    /cast Frost Strike
1x /cast Reaper's Mark
    /cast Obliterate
    /cast Frost Strike
1x /cast Frostwyrm's Fury
    /cast Obliterate
    /cast Frost Strike
3x /cast Obliterate
    /cast Frost Strike
    /cast Howling Blast
3x /cast Frost Strike
    /cast Obliterate
    /cast Howling Blast
1x /cast Howling Blast
    /cast Frost Strike
    /cast Obliterate
1x /cast Empower Rune Weapon
    /cast Frost Strike
    /cast Obliterate
1x /cast Raise Dead
    /cast Obliterate
    /cast Frost Strike

# AoE button (Icy Veins: Frostscythe from 3 enemies, Obliterate below).
[aoe]
1x /cast Remorseless Winter
    /cast Frostscythe
    /cast Frost Strike
1x /cast Pillar of Frost
    /cast Frostscythe
    /cast Glacial Advance
3x /cast Frostscythe
    /cast Obliterate
    /cast Glacial Advance
    /cast Frost Strike
2x /cast Glacial Advance
    /cast Frost Strike
    /cast Frostscythe
1x /cast Howling Blast
    /cast Frostscythe
    /cast Obliterate
1x /cast Empower Rune Weapon
    /cast Frostscythe
    /cast Glacial Advance
1x /cast Frostwyrm's Fury
    /cast Frostscythe
    /cast Obliterate
1x /cast Reaper's Mark
    /cast Frostscythe
    /cast Obliterate

# Rotation helper: the highest line that's ready right now glows. Icy
# Veins' single-target and multi-target priorities in one list (@enemies 3
# for the AoE lines). @lit lines show while a proc lights the spell up:
# Killing Machine (Obliterate, Frostscythe), Rime (Howling Blast). A line
# short on runes or Runic Power waits behind any line that's ready, so Frost
# Strike shows when you have the Runic Power and Obliterate when you don't.
# Empower Rune Weapon shows once both charges are back.
[priority]
/cast Pillar of Frost
/cast Raise Dead
/cast Reaper's Mark
/cast Breath of Sindragosa
/cast Frostwyrm's Fury
/cast Remorseless Winter @enemies 3
/cast Frostscythe @lit @enemies 3
/cast Obliterate @lit
/cast Howling Blast @lit
/cast Glacial Advance @enemies 3
/cast Frost Strike
/cast Empower Rune Weapon
/cast Frostscythe @enemies 3
/cast Obliterate

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Mind Freeze
/cast Asphyxiate

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Death Strike @health 50
/cast Icebound Fortitude @health 30
/cast Lichborne @health 40
/cast Death Pact @health 25
/cast Anti-Magic Shell @health 60
]=])

ns.RegisterBuiltin([=[
name: Death Knight - Unholy
class: DEATHKNIGHT
game: retail
spec: 252
notes: Festering Strike and Scourge Strike, Putrefy, Death Coil to spend Runic Power, Dark Transformation and Army of the Dead on cooldown, Soul Reaper for the execute. AoE button: Epidemic and Death and Decay.

# Every press: send your ghoul in, and raise it if it's missing.
[keypress]
/startattack [harm,nodead]
/petattack [harm,nodead]
/cast [nopet] Raise Dead

# Icy Veins' opener: Outbreak, Festering Strike twice, Army of the Dead and
# Dark Transformation together, Putrefy, Death Coil twice, Putrefy, Soul Reaper.
[opener]
/cast Outbreak
/cast Festering Strike
/cast Festering Strike
/cast Army of the Dead
/cast Dark Transformation
/cast Putrefy
/cast Death Coil
/cast Death Coil
/cast Putrefy
/cast Soul Reaper

# Festering Strike gives you 2-3 Lesser Ghouls, Scourge Strike spends one
# (Icy Veins: never Scourge Strike with none). The game hides how many you
# have, so the key keeps about 2 Scourge Strikes per Festering Strike, and
# the cooldown steps fall back to Death Coil first.
[loop]
1x /cast Dark Transformation
    /cast Putrefy
    /cast Death Coil
    /cast Scourge Strike
1x /cast Army of the Dead
    /cast Death Coil
    /cast Festering Strike
1x /cast Outbreak
    /cast Death Coil
2x /cast Putrefy
    /cast Death Coil
    /cast Scourge Strike
1x /cast Soul Reaper
    /cast Death Coil
    /cast Festering Strike
3x /cast Festering Strike
    /cast Death Coil
4x /cast Scourge Strike
    /cast Festering Strike
    /cast Death Coil
2x /cast Death Coil
    /cast Scourge Strike
    /cast Festering Strike

# AoE button: Epidemic instead of Death Coil, Death and Decay at your feet
# (Icy Veins: from 3 enemies, for Cycle of Death).
[aoe]
1x /cast Dark Transformation
    /cast Putrefy
    /cast Epidemic
1x /cast Army of the Dead
    /cast Epidemic
1x /cast Outbreak
    /cast Epidemic
1x /cast [@player] Death and Decay
    /cast Epidemic
2x /cast Putrefy
    /cast Epidemic
1x /cast Soul Reaper
    /cast Epidemic
2x /cast Festering Strike
    /cast Epidemic
2x /cast Scourge Strike
    /cast Festering Strike
    /cast Epidemic
3x /cast Epidemic
    /cast Scourge Strike
    /cast Festering Strike

[interrupt]
/cast Mind Freeze
/cast Asphyxiate

[defensive]
/cast Death Strike @health 50
/cast Icebound Fortitude @health 30
/cast Lichborne @health 40
/cast Death Pact @health 25
/cast Anti-Magic Shell @health 60
]=])

ns.RegisterBuiltin([=[
name: Death Knight - Blood
class: DEATHKNIGHT
game: retail
spec: 250
notes: Tank. Marrowrend for Bone Shield, Death Strike to heal, Heart Strike and Blood Boil to fill, Dancing Rune Weapon and Reaper's Mark on cooldown, Death and Decay at your feet. Use your own defensives too: the key doesn't know how much damage you're taking.

[keypress]
/startattack [harm,nodead]

# Icy Veins' opener: Death's Caress, Reaper's Mark and your ghoul, Dancing
# Rune Weapon, Blood Boil twice, Marrowrend, Death Strike.
[opener]
/cast Death's Caress
/cast Reaper's Mark
/cast Raise Dead
/cast Dancing Rune Weapon
/cast Blood Boil
/cast Blood Boil
/cast Marrowrend
/cast Death Strike

# Death Strike falls back to Heart Strike when you're short on Runic Power.
[loop]
1x /cast Dancing Rune Weapon
    /cast Marrowrend
    /cast Heart Strike
1x /cast Reaper's Mark
    /cast Heart Strike
2x /cast Marrowrend
    /cast Heart Strike
2x /cast Death Strike
    /cast Heart Strike
1x /cast Blood Boil
    /cast Heart Strike
1x /cast Consumption
    /cast Heart Strike
1x /cast [@player] Death and Decay
    /cast Heart Strike
3x /cast Heart Strike
    /cast Blood Boil
    /cast Death Strike
1x /cast Abomination Limb
    /cast Heart Strike

# AoE button: more Blood Boil and Death and Decay.
[aoe]
1x /cast Dancing Rune Weapon
    /cast Blood Boil
1x /cast [@player] Death and Decay
    /cast Blood Boil
2x /cast Marrowrend
    /cast Blood Boil
2x /cast Blood Boil
    /cast Heart Strike
2x /cast Death Strike
    /cast Heart Strike
1x /cast Consumption
    /cast Blood Boil
1x /cast Reaper's Mark
    /cast Blood Boil
2x /cast Heart Strike
    /cast Blood Boil
    /cast Death Strike
1x /cast Abomination Limb
    /cast Blood Boil

# Rotation helper. Icy Veins' San'layn priority as far as Tactara can see
# it: Death Strike when you're low or Coagulopathy is about to fade,
# Dancing Rune Weapon on cooldown, Marrowrend to keep Bone Shield up (Tactara times Bone Shield, Coagulopathy and Blood Plague from
# your casts: the game hides them mid-fight, and the number of Bone Shield
# charges too), Death and Decay on a Crimson Scourge proc, Vampiric Strike
# when it lights up, Blood Boil for Blood Plague and before both charges
# are back, Heart Strike to fill, and Death Strike when you're out of runes.
# Marrowrend gives 3 Bone Shield charges and each hit you take removes one,
# at most one every 2.5 seconds (Icy Veins). The game hides the count, so
# the helper asks for Marrowrend 6 seconds after your last one (Bone Shield
# under 24 of its 30 seconds), about as often as the key casts it: that
# keeps the charges near full while you're taking hits.
[priority]
/cast Death Strike @health 35
/cast Reaper's Mark
/cast Dancing Rune Weapon
/cast Death Strike @missing Coagulopathy
/cast Marrowrend @missing Bone Shield @refresh 24
/cast Death's Caress @missing Bone Shield
/cast Death and Decay @lit
/cast Heart Strike @lit Vampiric Strike
/cast Consumption
/cast Blood Boil @nodebuff Blood Plague
/cast Death and Decay @enemies 4
/cast Abomination Limb
/cast Blood Boil
/cast Heart Strike
/cast Death Strike

[interrupt]
/cast Mind Freeze
/cast Asphyxiate

[defensive]
/cast Vampiric Blood @health 50
/cast Icebound Fortitude @health 35
/cast Lichborne @health 40
/cast Death Pact @health 30
/cast Anti-Magic Shell @health 70
]=])
