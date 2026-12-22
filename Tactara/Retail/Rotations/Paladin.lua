-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Paladin rotations.
--
-- From the Icy Veins Midnight Retribution rotation page (patch 12.1.5,
-- checked December 21 2026), turned into a one-button sequence. Every spell
-- name is the game's own, from /tac probe spells on a level 80 Retribution
-- Paladin (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Paladin mid-fight yet (/tac probe combat), so there's
-- no helper [priority] list: the helper shows the key's next step.
-- Final Verdict and Divine Storm need 3 Holy Power, so they fall back to
-- your generators when you're short. Wake of Ashes turns into Hammer of
-- Light for Templar, and Judgment into Hammer of Wrath when the talent
-- allows: the key presses the same button, the game picks the spell.
-- Crusading Strikes builds Holy Power from your auto attacks.
-- Talents you haven't taken are skipped automatically (Execution Sentence).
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
