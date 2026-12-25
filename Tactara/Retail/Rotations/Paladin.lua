-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Paladin rotations.
--
-- From the Icy Veins Midnight Retribution and Protection rotation pages and
-- the Holy Paladin leveling guide's damage rotation (patch 12.1.5-12.1.7,
-- checked December 21 2026), turned into one-button sequences. Every spell
-- name is the game's own, from /tac probe spells on a level 80 Paladin
-- (tests/retail_spells). Holy gets the solo damage you level with; healing
-- needs you to pick who to heal, so that stays with you.
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Paladin mid-fight yet (/tac probe combat), so there's
-- no helper [priority] list: the helper shows the key's next step.
-- Final Verdict and Divine Storm need 3 Holy Power, so they fall back to
-- your generators when you're short. Wake of Ashes turns into Hammer of
-- Light for Templar, and Judgment into Hammer of Wrath when the talent
-- allows: the key presses the same button, the game picks the spell.
-- Crusading Strikes builds Holy Power from your auto attacks.
-- Talents you haven't taken are skipped automatically (Execution Sentence),
-- and so is Avenging Wrath with the Radiant Glory talent: Wake of Ashes
-- brings it then, and there's no spell left to press.
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Paladin - Retribution
class: PALADIN
game: retail
spec: 70
notes: Wake of Ashes and Hammer of Light, Divine Toll, Blade of Justice and Judgment for Holy Power, Final Verdict to spend it, Avenging Wrath and Execution Sentence on cooldown. AoE button: Divine Storm instead of Final Verdict.

[keypress]
/startattack [harm,nodead]

# Icy Veins' opener: Blade of Justice, Avenging Wrath, Execution Sentence,
# Wake of Ashes, Hammer of Light, Final Verdict twice, Divine Toll.
[opener]
/cast Blade of Justice
/cast Avenging Wrath
    /cast Execution Sentence
    /cast Judgment
/cast Execution Sentence
    /cast Judgment
/cast Wake of Ashes
/cast Wake of Ashes
    /cast Final Verdict
/cast Final Verdict
    /cast Blade of Justice
/cast Final Verdict
    /cast Judgment
/cast Divine Toll

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Holy Power, cooldown), the next line is tried. Avenging Wrath
# doesn't use the global cooldown, so the line under it goes out in the
# same press. Wake of Ashes is in twice so Hammer of Light follows it soon.
[loop]
1x /cast Avenging Wrath
    /cast Wake of Ashes
    /cast Blade of Justice
1x /cast Execution Sentence
    /cast Final Verdict
    /cast Blade of Justice
2x /cast Wake of Ashes
    /cast Final Verdict
    /cast Blade of Justice
1x /cast Divine Toll
    /cast Final Verdict
    /cast Judgment
3x /cast Final Verdict
    /cast Blade of Justice
    /cast Judgment
3x /cast Blade of Justice
    /cast Judgment
    /cast Final Verdict
3x /cast Judgment
    /cast Blade of Justice
    /cast Final Verdict

# AoE button (Icy Veins: from 2 enemies): Divine Storm spends Holy Power.
[aoe]
1x /cast Avenging Wrath
    /cast Wake of Ashes
    /cast Divine Storm
1x /cast Execution Sentence
    /cast Divine Storm
    /cast Blade of Justice
2x /cast Wake of Ashes
    /cast Divine Storm
    /cast Blade of Justice
1x /cast Divine Toll
    /cast Divine Storm
    /cast Judgment
3x /cast Divine Storm
    /cast Blade of Justice
    /cast Judgment
3x /cast Blade of Justice
    /cast Judgment
    /cast Divine Storm
2x /cast Judgment
    /cast Blade of Justice
    /cast Divine Storm

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Rebuke
/cast Hammer of Justice
/cast Blinding Light

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Word of Glory @health 50
/cast Divine Protection @health 45
/cast Divine Shield @health 20
/cast Lay on Hands @health 15
]=])

ns.RegisterBuiltin([=[
name: Paladin - Protection
class: PALADIN
game: retail
spec: 66
notes: Tank. Shield of the Righteous whenever you have 3 Holy Power, Judgment, Avenger's Shield and Blessed Hammer to build it, Consecration under you, Avenging Wrath and Divine Toll on cooldown. Use your own defensives too: the key doesn't know how much damage you're taking.

[keypress]
/startattack [harm,nodead]

# Icy Veins' opener: Consecration, Avenging Wrath, Divine Toll and Hammer of
# Light, Shield of the Righteous twice, Hammer of Wrath, Avenger's Shield.
# Out of a fight the key repeats its first step until the fight starts, so
# it pulls with Avenger's Shield first and puts Consecration down after.
[opener]
/cast Avenger's Shield
    /cast Judgment
/cast Consecration
    /cast Judgment
/cast Avenging Wrath
    /cast Avenger's Shield
/cast Divine Toll
    /cast Judgment
/cast Divine Toll
    /cast Shield of the Righteous
    /cast Blessed Hammer
/cast Shield of the Righteous
    /cast Judgment
/cast Avenger's Shield
    /cast Blessed Hammer

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Holy Power, cooldown), the next line is tried. Shield of the
# Righteous and Avenging Wrath don't use the global cooldown, so the line
# under them goes out in the same press. Divine Toll is in twice so Hammer
# of Light (Templar) follows it; Judgment turns into Hammer of Wrath by
# itself when it can.
[loop]
1x /cast Avenging Wrath
    /cast Sentinel
    /cast Judgment
1x /cast Divine Toll
    /cast Avenger's Shield
    /cast Judgment
1x /cast Divine Toll
    /cast Shield of the Righteous
    /cast Judgment
2x /cast Consecration
    /cast Judgment
    /cast Blessed Hammer
3x /cast Shield of the Righteous
    /cast Judgment
    /cast Blessed Hammer
    /cast Hammer of the Righteous
3x /cast Judgment
    /cast Avenger's Shield
    /cast Blessed Hammer
    /cast Hammer of the Righteous
3x /cast Avenger's Shield
    /cast Judgment
    /cast Blessed Hammer
    /cast Hammer of the Righteous
3x /cast Blessed Hammer
    /cast Hammer of the Righteous
    /cast Judgment
    /cast Consecration

# AoE button: Avenger's Shield on cooldown, more Consecration.
[aoe]
1x /cast Avenging Wrath
    /cast Sentinel
    /cast Avenger's Shield
1x /cast Divine Toll
    /cast Avenger's Shield
1x /cast Divine Toll
    /cast Shield of the Righteous
    /cast Avenger's Shield
2x /cast Consecration
    /cast Avenger's Shield
    /cast Blessed Hammer
3x /cast Shield of the Righteous
    /cast Avenger's Shield
    /cast Blessed Hammer
    /cast Hammer of the Righteous
4x /cast Avenger's Shield
    /cast Judgment
    /cast Blessed Hammer
    /cast Hammer of the Righteous
2x /cast Judgment
    /cast Blessed Hammer
    /cast Hammer of the Righteous
3x /cast Blessed Hammer
    /cast Hammer of the Righteous
    /cast Consecration

[interrupt]
/cast Rebuke
/cast Avenger's Shield
/cast Hammer of Justice
/cast Blinding Light

[defensive]
/cast [@player] Word of Glory @health 50
/cast Ardent Defender @health 40
/cast Guardian of Ancient Kings @health 30
/cast Divine Shield @health 15
/cast Lay on Hands @health 15
]=])

ns.RegisterBuiltin([=[
name: Paladin - Holy
class: PALADIN
game: retail
spec: 65
notes: Solo damage for a Holy Paladin: Holy Shock and Judgment on cooldown, Shield of the Righteous to spend Holy Power, Consecration on groups. Healing your group is up to you: Holy Shock only goes on an enemy here.

[keypress]
/startattack [harm,nodead]

[opener]
/cast [harm,nodead] Holy Shock
    /cast Judgment
/cast Judgment
    /cast Consecration
/cast Avenging Wrath
    /cast [harm,nodead] Holy Shock
/cast Shield of the Righteous
    /cast Consecration

# Icy Veins' damage rotation: Holy Shock and Judgment on cooldown,
# Consecration against several enemies, Shield of the Righteous with your
# Holy Power when no healing is needed. Holy Shock only goes on an enemy
# ([harm]), so it never heals a friend you have targeted by mistake.
[loop]
1x /cast Avenging Wrath
    /cast [harm,nodead] Holy Shock
    /cast Judgment
1x /cast Divine Toll
    /cast [harm,nodead] Holy Shock
    /cast Judgment
1x /cast Holy Prism
    /cast Judgment
3x /cast [harm,nodead] Holy Shock
    /cast Judgment
    /cast Shield of the Righteous
3x /cast Judgment
    /cast [harm,nodead] Holy Shock
    /cast Shield of the Righteous
2x /cast Shield of the Righteous
    /cast [harm,nodead] Holy Shock
    /cast Judgment
1x /cast Consecration
    /cast Judgment

# AoE button: Consecration under the enemies comes first.
[aoe]
1x /cast Avenging Wrath
    /cast Consecration
1x /cast Divine Toll
    /cast Consecration
3x /cast Consecration
    /cast [harm,nodead] Holy Shock
    /cast Judgment
2x /cast [harm,nodead] Holy Shock
    /cast Judgment
2x /cast Judgment
    /cast Shield of the Righteous
2x /cast Shield of the Righteous
    /cast Judgment

[interrupt]
/cast Hammer of Justice
/cast Blinding Light

[defensive]
/cast [@player] Eternal Flame @health 50
/cast [@player] Word of Glory @health 50
/cast Divine Protection @health 45
/cast Divine Shield @health 20
/cast Lay on Hands @health 15
]=])
