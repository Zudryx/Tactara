-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Druid rotations.
--
-- From the Icy Veins Midnight rotation pages for Feral (Wildstalker),
-- Guardian, Balance and Restoration (patch 12.1.5-12.1.7, checked December
-- 21 2026), turned into one-button sequences. Every spell name is the
-- game's own, from /tac probe spells on a level 80 Druid
-- (tests/retail_spells). Restoration gets the solo damage you level with;
-- healing needs you to pick who to heal, so that stays with you.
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

ns.RegisterBuiltin([=[
name: Druid - Guardian
class: DRUID
game: retail
spec: 104
notes: Tank. Thrash and Mangle on cooldown, Ironfur and Maul (Raze if you took it) to spend Rage, Berserk, Lunar Beam and Red Moon on cooldown, Swipe to fill. Bear Form when you're in no form. Use your own defensives too: the key doesn't know how much damage you're taking.

[keypress]
/cast [noform] Bear Form
/startattack [harm,nodead]

[opener]
/cast Moonfire
    /cast Thrash
/cast Thrash
    /cast Mangle
/cast Mangle
    /cast Thrash
/cast Berserk
    /cast Incarnation: Guardian of Ursoc
    /cast Thrash
/cast Lunar Beam
    /cast Mangle
/cast Ironfur
    /cast Thrash
    /cast Swipe

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Rage, cooldown), the next line is tried. Ironfur doesn't use the
# global cooldown, so the line under it goes out in the same press.
# Incarnation replaces Berserk if you take it.
[loop]
1x /cast Berserk
    /cast Incarnation: Guardian of Ursoc
    /cast Thrash
    /cast Mangle
1x /cast Lunar Beam
    /cast Thrash
    /cast Mangle
1x /cast Red Moon
    /cast Thrash
    /cast Mangle
2x /cast Ironfur
    /cast Thrash
    /cast Mangle
    /cast Swipe
3x /cast Thrash
    /cast Mangle
    /cast Swipe
3x /cast Mangle
    /cast Thrash
    /cast Swipe
2x /cast Raze
    /cast Maul
    /cast Swipe
2x /cast Swipe
    /cast Thrash
    /cast Mangle
1x /cast Moonfire
    /cast Swipe

# AoE button: Thrash first, Raze and Swipe on everything around you.
[aoe]
1x /cast Berserk
    /cast Incarnation: Guardian of Ursoc
    /cast Thrash
1x /cast Lunar Beam
    /cast Thrash
2x /cast Ironfur
    /cast Thrash
    /cast Swipe
4x /cast Thrash
    /cast Mangle
    /cast Swipe
2x /cast Mangle
    /cast Thrash
    /cast Swipe
2x /cast Raze
    /cast Maul
    /cast Swipe
3x /cast Swipe
    /cast Thrash
1x /cast Moonfire
    /cast Swipe

[interrupt]
/cast Skull Bash
/cast Incapacitating Roar
/cast Mighty Bash

[defensive]
/cast Ironfur @health 85
/cast Frenzied Regeneration @health 60
/cast Barkskin @health 55
/cast Survival Instincts @health 35
]=])

ns.RegisterBuiltin([=[
name: Druid - Balance
class: DRUID
game: retail
spec: 102
notes: Moonfire and Sunfire kept up, Starsurge to spend Astral Power, Starfire to build it, Celestial Alignment and Eclipse on cooldown. AoE button: Starfall. Moonkin Form when you're in no form. Force of Nature lands where your mouse points.

[keypress]
/cast [noform] Moonkin Form

# Icy Veins' opener: Wrath, Moonfire and Sunfire, Fury of Elune, Starfire,
# Force of Nature, then your cooldowns.
[opener]
/cast Wrath
/cast Moonfire
/cast Sunfire
/cast Fury of Elune
    /cast New Moon
    /cast Starfire
/cast Starfire
/cast [@cursor] Force of Nature
    /cast Starfire
/cast Celestial Alignment
    /cast Incarnation: Chosen of Elune
    /cast Starsurge
/cast Solar Eclipse
    /cast Starsurge
    /cast Starfire

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Astral Power, cooldown), the next line is tried. The game hides
# your debuffs mid-fight, so Moonfire and Sunfire are recast on a count.
# Force of Nature is placed on the ground, so it goes where your mouse
# points ([@cursor]).
[loop]
1x /cast Celestial Alignment
    /cast Incarnation: Chosen of Elune
    /cast Starsurge
    /cast Starfire
1x /cast Solar Eclipse
    /cast Starfire
1x /cast Fury of Elune
    /cast New Moon
    /cast Starfire
1x /cast [@cursor] Force of Nature
    /cast Starfire
1x /cast Convoke the Spirits
    /cast Starfire
2x /cast Moonfire
2x /cast Sunfire
4x /cast Starsurge
    /cast Starfire
7x /cast Starfire
    /cast Wrath

# AoE button: Starfall spends Astral Power, Moonfire and Sunfire spread.
[aoe]
1x /cast Celestial Alignment
    /cast Incarnation: Chosen of Elune
    /cast Starfall
    /cast Starfire
1x /cast Solar Eclipse
    /cast Starfire
1x /cast Fury of Elune
    /cast New Moon
    /cast Starfire
1x /cast [@cursor] Force of Nature
    /cast Starfire
1x /cast Convoke the Spirits
    /cast Starfire
2x /cast Sunfire
2x /cast Moonfire
4x /cast Starfall
    /cast Starsurge
    /cast Starfire
6x /cast Starfire
    /cast Wrath

[interrupt]
/cast Solar Beam

[defensive]
/cast Barkskin @health 50
/cast [@player] Regrowth @health 45
]=])

ns.RegisterBuiltin([=[
name: Druid - Restoration
class: DRUID
game: retail
spec: 105
notes: Solo damage for a Restoration Druid, in caster form: Moonfire kept up, Starsurge on cooldown, Wrath to fill. Healing your group (Rejuvenation, Lifebloom, Swiftmend, Wild Growth) is up to you.

# Icy Veins (Restoration rotation page, damage in caster form): Starsurge on
# cooldown, then Wrath; Moonfire while you move. Moonfire is recast on a
# count because the game hides your debuffs mid-fight.
[opener]
/cast Moonfire
    /cast Wrath
/cast Starsurge
    /cast Wrath
/cast Wrath

[loop]
2x /cast Starsurge
    /cast Wrath
2x /cast Moonfire
    /cast Wrath
1x /cast Sunfire
    /cast Wrath
7x /cast Wrath

# AoE button: Moonfire and Sunfire on more enemies.
[aoe]
3x /cast Moonfire
    /cast Wrath
2x /cast Sunfire
    /cast Moonfire
1x /cast Starsurge
    /cast Wrath
5x /cast Wrath

[interrupt]
/cast Mighty Bash

[defensive]
/cast Barkskin @health 45
/cast [@player] Swiftmend @health 50
/cast [@player] Regrowth @health 45
/cast [@player] Rejuvenation @health 70
]=])
