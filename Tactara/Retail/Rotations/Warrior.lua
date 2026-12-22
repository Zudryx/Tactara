-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Warrior rotations.
--
-- From the Icy Veins Midnight rotation pages for Fury, Arms and Protection
-- (patch 12.1.5-12.1.7, checked December 21 2026), turned into one-button
-- sequences. Every spell name is the game's own, from /tac probe spells on a
-- level 80 Warrior (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Warrior mid-fight yet (/tac probe combat), so there's
-- no helper [priority] list: the helper shows the key's next step.
-- Rampage needs 80 Rage, so it falls back to Bloodthirst or Raging Blow when
-- you're short. Execute only goes off below 20% or on a Sudden Death proc.
-- Talents you haven't taken are skipped automatically (Avatar, Bladestorm,
-- Thunder Clap, Revenge, Ignore Pain...). Bloodbath and Crushing Blow
-- replace Bloodthirst and Raging Blow by themselves during Recklessness, if
-- you have the talent.
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Warrior - Fury
class: WARRIOR
game: retail
spec: 72
notes: Rampage when you have the Rage, Bloodthirst and Raging Blow to build it, Execute below 20% or on Sudden Death, Recklessness and Odyn's Fury on cooldown. AoE button: Whirlwind first so Bloodthirst and Raging Blow hit everything. Keep Battle Shout up yourself.

[keypress]
/startattack [harm,nodead]

# Icy Veins' opener: Charge, Recklessness, Avatar, Rampage, Bladestorm,
# then Rampage and Execute. Charge falls back to Bloodthirst when you're
# already in melee range.
[opener]
/cast Charge
    /cast Bloodthirst
/cast Recklessness
    /cast Bloodthirst
/cast Avatar
    /cast Rampage
    /cast Raging Blow
/cast Rampage
    /cast Raging Blow
/cast Bladestorm
    /cast Odyn's Fury
    /cast Bloodthirst
/cast Rampage
    /cast Execute
    /cast Raging Blow
/cast Execute
    /cast Bloodthirst

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Rage, cooldown, wrong target health), the next line is tried.
# Recklessness and Avatar don't use the global cooldown, so the line under
# them goes out in the same press.
[loop]
1x /cast Recklessness
    /cast Rampage
    /cast Bloodthirst
1x /cast Avatar
    /cast Rampage
    /cast Bloodthirst
1x /cast Odyn's Fury
    /cast Rampage
    /cast Raging Blow
1x /cast Bladestorm
    /cast Rampage
    /cast Raging Blow
3x /cast Rampage
    /cast Execute
    /cast Bloodthirst
    /cast Raging Blow
2x /cast Execute
    /cast Raging Blow
    /cast Bloodthirst
3x /cast Bloodthirst
    /cast Raging Blow
    /cast Rampage
3x /cast Raging Blow
    /cast Bloodthirst
    /cast Rampage
    /cast Whirlwind

# AoE button: Whirlwind makes your next Bloodthirsts and Raging Blows hit
# nearby enemies too (Improved Whirlwind), Thunder Clap if you took it.
[aoe]
1x /cast Recklessness
    /cast Whirlwind
2x /cast Whirlwind
    /cast Rampage
1x /cast Odyn's Fury
    /cast Rampage
    /cast Whirlwind
1x /cast Bladestorm
    /cast Rampage
    /cast Whirlwind
1x /cast Thunder Clap
    /cast Whirlwind
2x /cast Rampage
    /cast Bloodthirst
    /cast Raging Blow
2x /cast Bloodthirst
    /cast Raging Blow
    /cast Whirlwind
2x /cast Raging Blow
    /cast Bloodthirst
    /cast Whirlwind
1x /cast Execute
    /cast Bloodthirst
    /cast Whirlwind

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Pummel
/cast Storm Bolt
/cast Shockwave

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Enraged Regeneration @health 40
/cast Impending Victory @health 60
/cast Rallying Cry @health 30
]=])

ns.RegisterBuiltin([=[
name: Warrior - Arms
class: WARRIOR
game: retail
spec: 71
notes: Colossus Smash and Bladestorm on cooldown, Mortal Strike and Overpower, Rend kept up, Execute when it's ready, Slam to fill. AoE button: Sweeping Strikes and Cleave first. Keep Battle Shout up yourself.

[keypress]
/startattack [harm,nodead]

[opener]
/cast Charge
    /cast Mortal Strike
/cast Rend
    /cast Mortal Strike
/cast Avatar
    /cast Colossus Smash
/cast Colossus Smash
    /cast Mortal Strike
/cast Bladestorm
    /cast Mortal Strike
/cast Mortal Strike
    /cast Overpower
/cast Overpower
    /cast Slam

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Rage, cooldown, wrong target health), the next line is tried.
# Execute only goes off below 20% or on a Sudden Death proc.
[loop]
1x /cast Avatar
    /cast Colossus Smash
    /cast Mortal Strike
1x /cast Colossus Smash
    /cast Mortal Strike
    /cast Overpower
1x /cast Bladestorm
    /cast Mortal Strike
    /cast Overpower
1x /cast Demolish
    /cast Mortal Strike
    /cast Overpower
2x /cast Rend
    /cast Mortal Strike
    /cast Overpower
2x /cast Execute
    /cast Mortal Strike
    /cast Overpower
    /cast Slam
3x /cast Mortal Strike
    /cast Overpower
    /cast Execute
    /cast Slam
3x /cast Overpower
    /cast Mortal Strike
    /cast Execute
    /cast Slam
2x /cast Slam
    /cast Overpower

# AoE button (Icy Veins: Sweeping Strikes from 2 enemies, Cleave on
# cooldown, Bladestorm in Colossus Smash).
[aoe]
1x /cast Sweeping Strikes
    /cast Cleave
    /cast Mortal Strike
1x /cast Avatar
    /cast Colossus Smash
    /cast Cleave
1x /cast Colossus Smash
    /cast Cleave
    /cast Mortal Strike
1x /cast Bladestorm
    /cast Cleave
    /cast Overpower
1x /cast Thunder Clap
    /cast Rend
    /cast Cleave
1x /cast Rend
    /cast Cleave
    /cast Overpower
3x /cast Cleave
    /cast Overpower
    /cast Mortal Strike
2x /cast Mortal Strike
    /cast Overpower
    /cast Execute
2x /cast Overpower
    /cast Execute
    /cast Slam
1x /cast Execute
    /cast Slam

[interrupt]
/cast Pummel
/cast Storm Bolt
/cast Shockwave

[defensive]
/cast Die by the Sword @health 40
/cast Impending Victory @health 60
/cast Rallying Cry @health 30
]=])

ns.RegisterBuiltin([=[
name: Warrior - Protection
class: WARRIOR
game: retail
spec: 73
notes: Tank. Shield Slam and Thunder Clap on cooldown, Revenge and Execute with spare Rage, Avatar, Demoralizing Shout and Ravager on cooldown, Shield Block and Ignore Pain now and then. Use your own defensives too: the key doesn't know how much damage you're taking.

[keypress]
/startattack [harm,nodead]

[opener]
/cast Charge
    /cast Shield Slam
/cast Avatar
    /cast Shield Slam
/cast Demoralizing Shout
    /cast Thunder Clap
/cast Shield Slam
    /cast Thunder Clap
/cast Thunder Clap
    /cast Revenge
    /cast Devastate
/cast Shield Slam
    /cast Revenge
    /cast Devastate

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Rage, cooldown), the next line is tried. Shield Block and Ignore
# Pain don't use the global cooldown, so the line under them goes out in
# the same press. Ravager and Champion's Spear land at your feet.
# Thunder Clap turns into Thunder Blast by itself for Mountain Thane.
[loop]
1x /cast Avatar
    /cast Shield Slam
    /cast Devastate
1x /cast Demoralizing Shout
    /cast Shield Slam
    /cast Devastate
1x /cast [@player] Ravager
    /cast Shield Slam
    /cast Devastate
1x /cast [@player] Champion's Spear
    /cast Shield Slam
    /cast Devastate
1x /cast Demolish
    /cast Shield Slam
    /cast Devastate
1x /cast Shield Charge
    /cast Shield Slam
    /cast Devastate
1x /cast Shield Block
    /cast Shield Slam
    /cast Thunder Clap
    /cast Devastate
1x /cast Ignore Pain
    /cast Revenge
    /cast Devastate
4x /cast Shield Slam
    /cast Thunder Clap
    /cast Revenge
    /cast Devastate
3x /cast Thunder Clap
    /cast Shield Slam
    /cast Revenge
    /cast Devastate
2x /cast Revenge
    /cast Execute
    /cast Devastate
1x /cast Execute
    /cast Revenge
    /cast Devastate

# AoE button: more Thunder Clap and Revenge.
[aoe]
1x /cast Avatar
    /cast Thunder Clap
1x /cast Demoralizing Shout
    /cast Thunder Clap
1x /cast [@player] Ravager
    /cast Thunder Clap
1x /cast [@player] Champion's Spear
    /cast Thunder Clap
1x /cast Shield Charge
    /cast Thunder Clap
1x /cast Shield Block
    /cast Shield Slam
    /cast Thunder Clap
1x /cast Ignore Pain
    /cast Revenge
    /cast Thunder Clap
4x /cast Thunder Clap
    /cast Shield Slam
    /cast Revenge
    /cast Devastate
3x /cast Shield Slam
    /cast Thunder Clap
    /cast Revenge
    /cast Devastate
1x /cast Demolish
    /cast Shield Slam
3x /cast Revenge
    /cast Thunder Clap
    /cast Devastate

[interrupt]
/cast Pummel
/cast Storm Bolt
/cast Shockwave

[defensive]
/cast Shield Block @health 85
/cast Ignore Pain @health 75
/cast Impending Victory @health 60
/cast Victory Rush @health 70
/cast Shield Wall @health 35
/cast Last Stand @health 30
/cast Rallying Cry @health 25
]=])
