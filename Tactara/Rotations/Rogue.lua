-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: built-in Rogue rotations for WoW Forever.
--
-- Based on the WoW Forever Rogue guides on Warcraft Tavern, wowtbc.gg and
-- Mobalytics, Blizzard's Forever class deep dive and the Forever ability
-- list on warcraft.wiki.gg (checked November 2026). Forever changes that
-- matter here:
--   * Shank (level 24): a cheap off-hand strike that gives back Energy.
--   * Assassination: Venom (30) is passive since the November 2 changes:
--     Shank sets it off (stronger poisons for a few seconds), so Shank goes
--     on cooldown. Mutilate (40) is the dagger builder. Slice and Dice comes
--     before Eviscerate.
--   * Combat: Blade Flurry and Adrenaline Rush; Riposte after a parry.
--   * Subtlety: Hemorrhage builds, Rupture and Ghostly Strike, Premeditation
--     and Garrote from Stealth (Icy Veins: always open with Garrote once
--     learned; Dirty Deeds makes it cheaper).
--
-- The game shows addons your combo points but not your Energy. The key
-- can't change its macros during a fight, so it plays a fixed mix: about
-- four builders for each finisher. A finisher with no combo points can't be
-- used, and the game ends that press there; the next one goes on. The helper's [priority]
-- list reads your combo points (it counts your builders if the game ever
-- hides them) and picks the finisher. Finisher rules from Icy Veins'
-- Forever guides (Combat and Assassination level 60, December 8-9 2026;
-- leveling guides for all three):
--   * Combat: Slice and Dice up at all times; Eviscerate at 5 once Slice and
--     Dice is up and Shank is on cooldown; Cold Blood on a 5-point Eviscerate.
--   * Assassination: Slice and Dice whenever it drops, at any combo points;
--     Eviscerate at 5 while leveling, at 3 or more at level 60.
--   * Subtlety: Slice and Dice until Hemorrhage (30), then Rupture at 5;
--     from Death Mark (40, 10 s cooldown) Death Mark at 5, Eviscerate between.
--     On a target below 25%, Eviscerate at any combo points instead of Slice
--     and Dice or Rupture (threshold chosen by the author; the guide says
--     "almost dead").
-- Out of combat with an enemy targeted, the key puts you in Stealth and
-- opens with Cheap Shot (from 26). Poisons are up to you.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Rogue - Combat
class: ROGUE
detect: Blade Flurry
tree: Combat
weapon: dual
default: yes
notes: Sinister Strike to build, Slice and Dice up, Eviscerate at 5 combo points (Cold Blood with it if you take it), Shank (24) on cooldown, Riposte after a parry, Blade Flurry and Adrenaline Rush as they come up.

[keypress]
/cast [nocombat,harm,nodead,stealth] Cheap Shot
/cast [nocombat,harm,nodead,nostealth] Stealth
/startattack [harm,nodead,nostealth]

[opener]
/cast Sinister Strike
/cast Sinister Strike
    /cast Shank
/cast Slice and Dice
    /cast Sinister Strike

[loop]
4x /cast Sinister Strike
    /cast Shank
1x /cast Riposte
    /cast Sinister Strike
1x /cast Slice and Dice
    /cast Sinister Strike
2x /cast Eviscerate
    /cast Sinister Strike
1x /cast Shank
    /cast Sinister Strike
1x /cast Adrenaline Rush
    /cast Blade Flurry
    /cast Sinister Strike

[aoe]
1x /cast Blade Flurry
    /cast Adrenaline Rush
    /cast Sinister Strike
4x /cast Sinister Strike
    /cast Shank
1x /cast Slice and Dice
    /cast Sinister Strike
1x /cast Eviscerate
    /cast Sinister Strike

# Hold until cast (off by default; see Hold.lua): builders and finishers, each one
# until it's cast, and Shank and Riposte on presses in between. A
# finisher with no combo points (a missed builder) can't be cast; Sinister
# Strike gets it going again. It has to cost more Energy than the finishers,
# or it would take the Energy one is waiting for. Big cooldowns are up to you.
# It starts with the finisher: the opener (or the Sinister Strike that starts
# the fight) has already given combo points. With none, the @last line gets
# it going. Short on purpose: an enemy you level on is dead in about 20 seconds, and the
# sequence starts over each fight (compared in tests/hold_sim.lua).
[hold]
/startattack [nostealth]
/cast Riposte @first
/cast Shank @first
/cast Slice and Dice
3x /cast Sinister Strike
/cast Sinister Strike @level 60
/cast Eviscerate
/cast Sinister Strike
/cast Sinister Strike @level 60
/cast Sinister Strike @last

[priority]
/cast Riposte
/cast Blade Flurry @enemies 2
/cast Adrenaline Rush
/cast Slice and Dice @missing Slice and Dice @combo 1
/cast Shank
/cast Cold Blood @combo 5
/cast Eviscerate @combo 5
/cast Sinister Strike

[interrupt]
/cast Kick
/cast Gouge
/cast Kidney Shot

[defensive]
/cast Vanish @health 15
/cast Evasion @health 45
# Crowd control is off by default. Remove the # to turn it on:
# /cast Blind @health 25
]=])

ns.RegisterBuiltin([=[
name: Rogue - Assassination
class: ROGUE
detect: Mutilate
tree: Assassination
weapon: dual
notes: Poisons. Builds with Mutilate (daggers, 40) or Sinister Strike, keeps Slice and Dice up, Eviscerate at 5 combo points while leveling and at 3 or more at 60. Shank on cooldown (from 30 it also sets off Venom for stronger poisons), Cold Blood with a 5-point Eviscerate.

[keypress]
/cast [nocombat,harm,nodead,stealth] Cheap Shot
/cast [nocombat,harm,nodead,nostealth] Stealth
/startattack [harm,nodead,nostealth]

[opener]
/cast Mutilate
    /cast Sinister Strike
/cast Mutilate
    /cast Sinister Strike
/cast Slice and Dice
    /cast Mutilate
    /cast Sinister Strike

[loop]
4x /cast Mutilate
    /cast Sinister Strike
1x /cast Slice and Dice
    /cast Mutilate
    /cast Sinister Strike
1x /cast Cold Blood
    /cast Mutilate
    /cast Sinister Strike
1x /cast Eviscerate
    /cast Mutilate
    /cast Sinister Strike
1x /cast Shank
    /cast Mutilate
    /cast Sinister Strike

# Hold until cast (off by default; see Hold.lua). Mutilate gives 2 combo
# points and needs daggers. Once you have it, it's the @last line too:
# Sinister Strike is cheaper and would take the Energy Mutilate is waiting for.
[hold]
/startattack [nostealth]
/cast Shank @first
/cast Slice and Dice
2x /cast Mutilate
3x /cast Sinister Strike @unless Mutilate
/cast Eviscerate
/cast Mutilate
    /cast Sinister Strike
/cast Mutilate @last
    /cast Sinister Strike @last

[priority]
/cast Slice and Dice @missing Slice and Dice @combo 1
/cast Shank
/cast Cold Blood @combo 5
/cast Eviscerate @combo 3 @level 60
/cast Eviscerate @combo 5 @level below 60
/cast Mutilate
/cast Sinister Strike

[interrupt]
/cast Kick
/cast Gouge
/cast Kidney Shot

[defensive]
/cast Vanish @health 15
/cast Evasion @health 45
# Crowd control is off by default. Remove the # to turn it on:
# /cast Blind @health 25
]=])

ns.RegisterBuiltin([=[
name: Rogue - Subtlety
class: ROGUE
detect: Hemorrhage
tree: Subtlety
weapon: dual
notes: Opens from Stealth with Premeditation and Garrote (14), builds with Hemorrhage (Sinister Strike before 30), Ghostly Strike and Shank on cooldown. Spends on Slice and Dice until Hemorrhage, then Rupture at 5 combo points, but Eviscerate instead on a target below 25%; from 40 Death Mark at 5, Eviscerate while it's on cooldown.

[keypress]
/cast [harm,nodead,stealth] Premeditation
/cast [nocombat,harm,nodead,stealth] Garrote
/cast [nocombat,harm,nodead,nostealth] Stealth
/startattack [harm,nodead,nostealth]

[opener]
/cast Hemorrhage
    /cast Sinister Strike
/cast Slice and Dice
    /cast Hemorrhage
    /cast Sinister Strike
/cast Ghostly Strike
    /cast Hemorrhage
    /cast Sinister Strike

[loop]
4x /cast Hemorrhage
    /cast Sinister Strike
1x /cast Ghostly Strike
    /cast Hemorrhage
    /cast Sinister Strike
1x /cast Rupture
    /cast Hemorrhage
    /cast Sinister Strike
1x /cast Slice and Dice
    /cast Hemorrhage
    /cast Sinister Strike
1x /cast Eviscerate
    /cast Hemorrhage
    /cast Sinister Strike
1x /cast Death Mark
    /cast Shank
    /cast Hemorrhage
    /cast Sinister Strike

# Hold until cast (off by default; see Hold.lua). The last line is Sinister
# Strike even with Hemorrhage: Hemorrhage costs less than Eviscerate, so it
# would take the Energy Eviscerate is waiting for.
[hold]
/startattack [nostealth]
/cast Ghostly Strike @first
/cast Shank @first
/cast Death Mark
    /cast Rupture @if Hemorrhage
    /cast Slice and Dice
3x /cast Hemorrhage
    /cast Sinister Strike
/cast Eviscerate
/cast Hemorrhage
    /cast Sinister Strike
2x /cast Hemorrhage
/cast Sinister Strike @last

[priority]
# A target below 25% (Icy Veins: "unless the target is almost dead"):
# Eviscerate with whatever you have instead of Slice and Dice or Rupture.
# The game hides target health; it shows this over the icon by it.
/cast Eviscerate @missing Slice and Dice @combo 1 @targethealth 25 @unless Hemorrhage
/cast Slice and Dice @missing Slice and Dice @combo 1 @unless Hemorrhage
/cast Death Mark @combo 5
/cast Eviscerate @nodebuff Rupture @combo 1 @targethealth 25 @if Rupture @unless Death Mark
/cast Rupture @nodebuff Rupture @combo 5 @unless Death Mark
/cast Ghostly Strike
/cast Shank
/cast Eviscerate @combo 5
/cast Hemorrhage
/cast Sinister Strike

[interrupt]
/cast Kick
/cast Gouge
/cast Kidney Shot

[defensive]
/cast Vanish @health 15
/cast Preparation @health 15
/cast Evasion @health 45
# Crowd control is off by default. Remove the # to turn it on:
# /cast Blind @health 25
]=])
