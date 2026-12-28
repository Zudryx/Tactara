-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: built-in Hunter rotations for WoW Forever.
--
-- Based on the WoW Forever Hunter guides on Warcraft Tavern, wowtbc.gg and
-- Mobalytics, Blizzard's Forever class deep dive and the Forever ability list
-- on warcraft.wiki.gg (checked November 2026). Forever changes that matter:
--   * Aimed Shot is trained at level 20 by every Hunter; traps work in combat.
--   * Summon Hawk (Beast Mastery talent) shares its cooldown with Arcane Shot.
--   * Volley has a 30-second cooldown since December 4, so on groups it comes
--     right after Multi-Shot instead of last. Strider Kick shares a cooldown
--     with Aimed Shot and Multi-Shot since the same day.
--   * Sniper Shot (Marksmanship capstone) is a big 4-second shot.
--   * Survival is a melee spec: Strider Kick, Expose Prey (Mongoose Bite
--     without a dodge) and Lacerating Strikes.
--
-- Every press sends your pet and keeps Auto Shot going. Spells you haven't
-- learned are skipped.
--
-- Shots need about 8 yards; within 5 it's melee (Icy Veins' leveling guides:
-- shoot until it reaches you, then Raptor Strike). The key can't see how far
-- away your target is, and a skill that can't go off ends its press, so the
-- melee attacks have steps of their own: at range they pass, and up close the
-- shots do. The helper does see it (@melee, and ns.TargetClose in Helper.lua).

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Hunter - Beast Mastery
class: HUNTER
detect: Bestial Wrath
tree: Beast Mastery
default: yes
notes: Pet first: Hunter's Mark, send the pet, Serpent Sting, then Summon Hawk / Arcane Shot, Aimed Shot and Multi-Shot on cooldown. Bestial Wrath, Intimidation and Rapid Fire as they come up. Aspect of the Hawk from level 10.

[keypress]
/petattack [harm,nodead]
/cast [harm,nodead] !Auto Shot

[opener]
/cast Hunter's Mark
    /cast Serpent Sting
/cast Serpent Sting
    /cast Arcane Shot
    /cast Raptor Strike
/cast Summon Hawk
    /cast Arcane Shot
    /cast Aimed Shot
    /cast Raptor Strike

[loop]
1x /cast Bestial Wrath
    /cast Intimidation
    /cast Rapid Fire
    /cast Arcane Shot
    /cast Raptor Strike
2x /cast Summon Hawk
    /cast Arcane Shot
    /cast Aimed Shot
    /cast Multi-Shot
    /cast Raptor Strike
2x /cast Aimed Shot
    /cast Multi-Shot
    /cast Arcane Shot
    /cast Raptor Strike
2x /cast Multi-Shot
    /cast Arcane Shot
    /cast Aimed Shot
    /cast Raptor Strike
1x /cast Serpent Sting
    /cast Arcane Shot
    /cast Raptor Strike
1x /cast Intimidation
    /cast Rapid Fire
    /cast Arcane Shot
    /cast Multi-Shot
    /cast Raptor Strike
2x /cast Raptor Strike
1x /cast Mongoose Bite
    /cast Raptor Strike

[aoe]
3x /cast Multi-Shot
    /cast Arcane Shot
    /cast Raptor Strike
1x /cast Bestial Wrath
    /cast Rapid Fire
    /cast Multi-Shot
    /cast Raptor Strike
2x /cast Summon Hawk
    /cast Arcane Shot
    /cast Aimed Shot
    /cast Raptor Strike
1x /cast Raptor Strike

[priority]
/cast Call Pet @nopet
/cast Aspect of the Hawk @missing Aspect of the Hawk
/cast Aspect of the Monkey @missing Aspect of the Monkey @unless Aspect of the Hawk
/cast Trueshot Aura @missing Trueshot Aura
# Something reached you: too close to shoot.
/cast Mongoose Bite @melee
/cast Raptor Strike @melee
/cast Wing Clip @melee @nodebuff Wing Clip
/cast Hunter's Mark @nodebuff Hunter's Mark
/cast Bestial Wrath
/cast Rapid Fire
/cast Intimidation
/cast Serpent Sting @nodebuff Serpent Sting
/cast Multi-Shot @enemies 3
/cast Volley @enemies 4
/cast Summon Hawk
/cast Arcane Shot
/cast Aimed Shot
/cast Multi-Shot

# Hunters have no kick: Scatter Shot and Intimidation stop a cast.
[interrupt]
/cast Scatter Shot
/cast Intimidation

[defensive]
/cast Feign Death @health 20
/cast Deterrence @health 35
]=])

ns.RegisterBuiltin([=[
name: Hunter - Marksmanship
class: HUNTER
detect: Trueshot Aura
tree: Marksmanship
notes: Ranged: Aspect of the Hawk and Trueshot Aura up, Hunter's Mark and Serpent Sting, then Sniper Shot, Aimed Shot, Arcane Shot and Multi-Shot on cooldown with Rapid Fire. Works with or without a pet (Lone Wolf).

[keypress]
/petattack [harm,nodead]
/cast [harm,nodead] !Auto Shot

[opener]
/cast Hunter's Mark
    /cast Serpent Sting
/cast Aimed Shot
    /cast Serpent Sting
    /cast Arcane Shot
    /cast Raptor Strike
/cast Serpent Sting
    /cast Arcane Shot
    /cast Raptor Strike

[loop]
2x /cast Sniper Shot
    /cast Aimed Shot
    /cast Arcane Shot
    /cast Multi-Shot
    /cast Raptor Strike
3x /cast Aimed Shot
    /cast Arcane Shot
    /cast Multi-Shot
    /cast Raptor Strike
3x /cast Arcane Shot
    /cast Multi-Shot
    /cast Aimed Shot
    /cast Raptor Strike
2x /cast Multi-Shot
    /cast Arcane Shot
    /cast Aimed Shot
    /cast Raptor Strike
1x /cast Rapid Fire
    /cast Arcane Shot
    /cast Raptor Strike
1x /cast Serpent Sting
    /cast Arcane Shot
    /cast Raptor Strike
2x /cast Raptor Strike
1x /cast Mongoose Bite
    /cast Raptor Strike

[aoe]
3x /cast Multi-Shot
    /cast Arcane Shot
    /cast Raptor Strike
1x /cast Rapid Fire
    /cast Multi-Shot
    /cast Raptor Strike
2x /cast Aimed Shot
    /cast Arcane Shot
    /cast Raptor Strike
1x /cast Raptor Strike

[priority]
/cast Call Pet @nopet @unless Lone Wolf
/cast Aspect of the Hawk @missing Aspect of the Hawk
/cast Aspect of the Monkey @missing Aspect of the Monkey @unless Aspect of the Hawk
/cast Trueshot Aura @missing Trueshot Aura
# Something reached you: too close to shoot.
/cast Mongoose Bite @melee
/cast Raptor Strike @melee
/cast Wing Clip @melee @nodebuff Wing Clip
/cast Hunter's Mark @nodebuff Hunter's Mark
/cast Rapid Fire
/cast Serpent Sting @nodebuff Serpent Sting
/cast Multi-Shot @enemies 3
/cast Volley @enemies 4
/cast Sniper Shot
/cast Aimed Shot
/cast Arcane Shot
/cast Multi-Shot

[interrupt]
/cast Scatter Shot
/cast Intimidation

[defensive]
/cast Feign Death @health 20
/cast Deterrence @health 35
]=])

ns.RegisterBuiltin([=[
name: Hunter - Survival
class: HUNTER
detect: Strider Kick
tree: Survival
notes: Melee Hunter: shoot as they come in, then Mongoose Bite, Strider Kick, Raptor Strike and Immolation Trap at your feet in melee, Summon Hawk if you take it. Rapid Fire speeds up your melee swings too. Aspect of the Beast from 30 (Aspect of the Hawk before). Keeps your pet out; if you take Lone Wolf, it stops asking for one.

[keypress]
/petattack [harm,nodead]
/startattack [harm,nodead]
/cast [harm,nodead] !Auto Shot

[opener]
/cast Hunter's Mark
    /cast Serpent Sting
/cast Serpent Sting
    /cast Raptor Strike
    /cast Arcane Shot
/cast Immolation Trap
    /cast Raptor Strike
    /cast Arcane Shot

# Mostly melee, with shots of their own for the way in.
[loop]
3x /cast Mongoose Bite
    /cast Strider Kick
    /cast Raptor Strike
    /cast Arcane Shot
    /cast Aimed Shot
1x /cast Rapid Fire
    /cast Strider Kick
    /cast Raptor Strike
    /cast Arcane Shot
1x /cast Summon Hawk
    /cast Strider Kick
    /cast Raptor Strike
    /cast Arcane Shot
3x /cast Counterattack
    /cast Mongoose Bite
    /cast Raptor Strike
    /cast Strider Kick
    /cast Arcane Shot
3x /cast Raptor Strike
    /cast Mongoose Bite
    /cast Strider Kick
    /cast Arcane Shot
    /cast Multi-Shot
1x /cast Immolation Trap
    /cast Raptor Strike
    /cast Arcane Shot
1x /cast Serpent Sting
    /cast Raptor Strike
    /cast Arcane Shot
2x /cast Arcane Shot
    /cast Raptor Strike

[aoe]
2x /cast Explosive Trap
    /cast Immolation Trap
    /cast Raptor Strike
    /cast Multi-Shot
3x /cast Raptor Strike
    /cast Mongoose Bite
    /cast Strider Kick
    /cast Multi-Shot
2x /cast Multi-Shot
    /cast Raptor Strike
    /cast Arcane Shot

[priority]
/cast Call Pet @nopet @unless Lone Wolf
/cast Aspect of the Beast @missing Aspect of the Beast
/cast Aspect of the Hawk @missing Aspect of the Hawk @unless Aspect of the Beast
/cast Aspect of the Monkey @missing Aspect of the Monkey @unless Aspect of the Hawk
/cast Hunter's Mark @nodebuff Hunter's Mark
/cast Explosive Trap @enemies 3
# Icy Veins (November 30): Rapid Fire is the spec's main cooldown (faster melee
# swings too); Summon Hawk if you have it, then Mongoose Bite, Strider Kick and
# Raptor Strike as they come up.
/cast Rapid Fire
/cast Summon Hawk
/cast Counterattack
/cast Mongoose Bite
/cast Strider Kick
/cast Raptor Strike
/cast Immolation Trap
/cast Serpent Sting @nodebuff Serpent Sting
/cast Arcane Shot
/cast Aimed Shot
/cast Multi-Shot

[interrupt]
/cast Scatter Shot
/cast Intimidation

[defensive]
/cast Feign Death @health 20
/cast Deterrence @health 35
]=])
