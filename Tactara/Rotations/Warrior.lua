-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: built-in Warrior rotations for WoW Forever.
--
-- Priorities are based on the WoW Forever Warrior guides on Icy Veins,
-- Warcraft Tavern and Mobalytics (checked November 2026; Arms after Icy
-- Veins' December 17 update, Protection after its December 20 update),
-- turned into one-button sequences.
--
-- Each rotation covers level 1-60: spells you haven't learned yet are
-- skipped automatically, so the same rotation grows as you level.
--
-- Auto-pick: "tree:" matches the talent tree you've spent the most points
-- in, "weapon:" (two-hand / dual / shield) is used before you have talents.
-- [priority] drives the rotation helper (bar highlight and popup): the
-- highest line that's ready right now is shown.
-- You can edit any of these in game with /tac. Your edits are saved
-- separately, and "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Warrior - Arms
class: WARRIOR
detect: Mortal Strike
tree: Arms
weapon: two-hand
default: yes
notes: Two-hander in Battle Stance. Rend up, then Spearing Strike (talent, 25), Overpower and Mortal Strike, Slam to fill, Heroic Strike with spare Rage. Spearing Strike gives you 15 Rage, so use it whenever it's ready.

# Every press: charge when out of combat, start auto-attack, stay in Battle Stance.
[keypress]
/cast [nocombat,harm,nodead] Charge
/startattack [harm,nodead]
/cast [nostance:1] Battle Stance

# Start of each fight: Bloodrage + Battle Shout (only if it's missing), then Rend.
[opener]
/cast Bloodrage
    /cast Battle Shout @ifmissing Battle Shout
/cast Rend
    /cast Overpower

# Indented lines are fallbacks: if the first spell can't be cast
# (cooldown, no proc, target above 20%), the next line is tried.
[loop]
# Spearing Strike gives 15 Rage since December 15 (15-second cooldown): once
# per loop is about as often as it comes back.
1x /cast Spearing Strike
    /cast Mortal Strike
    /cast Overpower
    /cast Execute
    /cast Slam
    /cast Heroic Strike @unless Slam
3x /cast Mortal Strike
    /cast Overpower
    /cast Execute
    /cast Slam
    /cast Heroic Strike @unless Slam
2x /cast Overpower
    /cast Execute
    /cast Mortal Strike
    /cast Slam
    /cast Heroic Strike @unless Slam
1x /cast Victory Rush
    /cast Overpower
    /cast Execute
    /cast Slam
    /cast Heroic Strike @unless Slam
1x /cast Rend
    /cast Overpower
1x /cast Sunder Armor
    /cast Overpower
2x /cast Heroic Strike

# AoE button: Sweeping Strikes + Thunder Clap, Cleave instead of Heroic Strike.
[aoe]
2x /cast Sweeping Strikes
    /cast Thunder Clap
    /cast Mortal Strike
    /cast Overpower
2x /cast Thunder Clap
    /cast Mortal Strike
    /cast Overpower
1x /cast Mortal Strike
    /cast Overpower
    /cast Execute
    /cast Cleave
    /cast Heroic Strike @unless Cleave
2x /cast Cleave
1x /cast Heroic Strike @unless Cleave

# Rotation helper: the highest line that's ready right now glows.
# Order from Icy Veins' December 17 rotation: Rend kept up, then Spearing
# Strike, Overpower, Mortal Strike, Execute, Slam, Reckless Swings.
[priority]
/cast Battle Shout @missing Battle Shout
/cast Bloodrage
/cast Rend @nodebuff Rend
# Spearing Strike (talent, Battle Stance): since December 15 it gives 15 Rage
# instead of costing 15, every 15 seconds, so it's worth it on any target. It
# still hits Giants and Dragonkin hardest. (The guide says at 80 Rage or
# less; the game hides your Rage from addons.)
/cast Spearing Strike
/cast Sweeping Strikes @enemies 2
/cast Thunder Clap @enemies 3
/cast Overpower
/cast Mortal Strike
/cast Execute
/cast Victory Rush
/cast Slam
# Reckless Swings (talent) costs 25% of your base health for extra Rage on
# your next 4 swings. Icy Veins: when you're short on Rage and have health
# to spare, best right after a Slam. Helper only: the key can't check your
# health.
/cast Reckless Swings @health above 60
/cast Cleave @enemies 2
/cast Heroic Strike

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in
# order, so it uses whichever works in your stance and gear.
[interrupt]
/cast Pummel
/cast Shield Bash
/cast Concussion Blow

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Shield Wall @health 20
/cast Last Stand @health 25
/cast Retaliation @health 50 @enemies 3
# Stuns / crowd control are off by default. Remove the # to turn one on:
# /cast Intimidating Shout @health 25 @enemies 2
# /cast Piercing Howl @enemies 3
]=])

ns.RegisterBuiltin([=[
name: Warrior - Fury
class: WARRIOR
detect: Bloodthirst
tree: Fury
weapon: dual
notes: Dual wield. Battle Stance while leveling; once you learn Whirlwind (36) it fights in Berserker Stance and goes back to Battle out of combat so Charge works. Whirlwind and Bloodthirst first; Rend, Overpower and Thunder Clap stop at 36. Death Wish, Reckless Swings and Berserker Rage between your attacks keep Gore Drinker healing you.

# Stance numbers assume the usual order: 1 Battle, 2 Defensive, 3 Berserker.
[keypress]
/cast [nocombat,nostance:1] Battle Stance
/cast [nocombat,harm,nodead,stance:1] Charge
/startattack [harm,nodead]
/cast [combat,nostance:3] Berserker Stance @if Whirlwind
/cast [combat,nostance:1] Battle Stance @unless Whirlwind

[opener]
/cast Bloodrage
    /cast Battle Shout @ifmissing Battle Shout
/cast Bloodthirst
    /cast Rend @unless Whirlwind
    /cast Whirlwind

[loop]
3x /cast Whirlwind
    /cast Bloodthirst
    /cast Execute
    /cast Overpower @unless Whirlwind
    /cast Heroic Strike @unless Whirlwind
3x /cast Bloodthirst
    /cast Whirlwind
    /cast Execute
    /cast Overpower @unless Whirlwind
    /cast Heroic Strike @unless Whirlwind
1x /cast Victory Rush
    /cast Execute
    /cast Bloodthirst
    /cast Heroic Strike
1x /cast Rend @unless Whirlwind
    /cast Overpower @unless Whirlwind
2x /cast Heroic Strike

[aoe]
3x /cast Whirlwind
    /cast Bloodthirst
    /cast Thunder Clap @unless Whirlwind
    /cast Overpower @unless Whirlwind
2x /cast Bloodthirst
    /cast Whirlwind
    /cast Thunder Clap @unless Whirlwind
2x /cast Cleave
1x /cast Heroic Strike @unless Cleave

[priority]
# Icy Veins' Fury leveling guide (rewritten November 2026): Victory Rush is
# free damage, Death Wish when you can keep attacking, Whirlwind ahead of
# Bloodthirst; Rend, Overpower and Thunder Clap only until Whirlwind (36).
# Bloodrage, Death Wish, Reckless Swings and Berserker Rage also start Gore
# Drinker's healing; the game hides your buffs in combat, so Tactara can't
# count its stacks for you.
/cast Battle Shout @missing Battle Shout
/cast Bloodrage
/cast Victory Rush
/cast Death Wish
/cast Whirlwind
/cast Bloodthirst
/cast Execute
/cast Thunder Clap @enemies 3 @unless Whirlwind
/cast Overpower @unless Whirlwind
# Reckless Swings (talent): extra Rage for 25% of your base health, when you
# have health to spare (Icy Veins). Helper only: the key can't check health.
/cast Reckless Swings @health above 60
/cast Berserker Rage
/cast Rend @nodebuff Rend @unless Whirlwind
/cast Cleave @enemies 2
/cast Heroic Strike

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in
# order, so it uses whichever works in your stance and gear.
[interrupt]
/cast Pummel
/cast Shield Bash
/cast Concussion Blow

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Shield Wall @health 20
/cast Last Stand @health 25
/cast Retaliation @health 50 @enemies 3
# Stuns / crowd control are off by default. Remove the # to turn one on:
# /cast Intimidating Shout @health 25 @enemies 2
# /cast Piercing Howl @enemies 3
]=])

ns.RegisterBuiltin([=[
name: Warrior - Protection
class: WARRIOR
detect: Shield Slam
tree: Protection
weapon: shield
notes: One-hander + shield in Defensive Stance (from level 10). Shield Block on cooldown, Revenge before Shield Slam, Sunder Armor to fill. Also the strongest leveling spec in Forever.

[keypress]
/cast [nocombat,harm,nodead] Charge
/startattack [harm,nodead]
/cast [nostance:2] Defensive Stance

[opener]
/cast Bloodrage
    /cast Battle Shout @ifmissing Battle Shout
    /cast Sunder Armor
/cast Rend
    /cast Sunder Armor

[loop]
3x /cast Shield Slam
    /cast Revenge
    /cast Sunder Armor
3x /cast Revenge
    /cast Shield Slam
    /cast Sunder Armor
1x /cast Victory Rush
    /cast Revenge
    /cast Sunder Armor
1x /cast Rend
    /cast Revenge
1x /cast Thunder Clap
    /cast Revenge
2x /cast Heroic Strike

[aoe]
3x /cast Thunder Clap
    /cast Revenge
    /cast Shield Slam
2x /cast Revenge
    /cast Shield Slam
    /cast Sunder Armor
1x /cast Demoralizing Shout
    /cast Revenge
2x /cast Cleave
1x /cast Heroic Strike @unless Cleave

[priority]
/cast Battle Shout @missing Battle Shout
/cast Bloodrage
# Shield Block on cooldown while you're being hit, and Revenge before Shield
# Slam when both are ready (Icy Veins, December 20).
/cast Shield Block
/cast Thunder Clap @enemies 2
/cast Demoralizing Shout @enemies 3
/cast Revenge
/cast Shield Slam
/cast Victory Rush
# Reckless Swings (talent): extra Rage for 25% of your base health, when you
# have health to spare (Icy Veins). Helper only: the key can't check health.
/cast Reckless Swings @health above 60
/cast Thunder Clap @nodebuff Thunder Clap
/cast Rend @nodebuff Rend
/cast Sunder Armor
/cast Cleave @enemies 2
/cast Heroic Strike

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in
# order, so it uses whichever works in your stance and gear.
[interrupt]
/cast Shield Bash
/cast Pummel
/cast Concussion Blow

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Shield Wall @health 20
/cast Last Stand @health 30
/cast Retaliation @health 50 @enemies 3
# Stuns / crowd control are off by default. Remove the # to turn one on:
# /cast Intimidating Shout @health 25 @enemies 2
# /cast Disarm @health 40
]=])
