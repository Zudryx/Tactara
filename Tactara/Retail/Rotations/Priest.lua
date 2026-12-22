-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Priest rotations.
--
-- From the Icy Veins Midnight Shadow rotation page (patch 12.1.7, checked
-- December 21 2026), turned into a one-button sequence. Every spell name is
-- the game's own, from /tac probe spells on a level 61 Shadow Priest
-- (tests/retail_spells).
--
-- First version: the key, the AoE button, interrupts and defensives. Tactara
-- hasn't looked at a Priest mid-fight yet (/tac probe combat), so there's no
-- helper [priority] list: the helper shows the key's next step. The game
-- hides your debuffs mid-fight, so Vampiric Touch and Shadow Word: Pain are
-- recast on a count, about every 15 presses.
-- Shadow Word: Madness needs Insanity, so it falls back to Mind Blast and
-- Mind Flay when you're short. Shadow Word: Death is for low-health targets
-- and on the move, so the key leaves it to you. Halo and Void Torrent are
-- hero talents (from level 71); they're skipped until you have them.
-- You can edit this in game with /tac. Your edits are saved separately, and
-- "Revert" brings back the version in this file.

local ADDON, ns = ...

ns.RegisterBuiltin([=[
name: Priest - Shadow
class: PRIEST
game: retail
spec: 258
notes: Vampiric Touch and Shadow Word: Pain kept up, Shadow Word: Madness to spend Insanity, Mind Blast and Tentacle Slam on cooldown, Voidform with Power Infusion, Mind Flay to fill. Shadowform on before the pull; Shadow Word: Death is yours to press.

# Icy Veins' opener: Mind Blast, Vampiric Touch, Tentacle Slam, Shadow Word:
# Pain, Halo, Voidform and Power Infusion, Shadow Word: Madness, Void Torrent.
[opener]
/cast Mind Blast
/cast Vampiric Touch
/cast Tentacle Slam
    /cast Mind Blast
/cast Shadow Word: Pain
/cast Halo
    /cast Mind Blast
    /cast Mind Flay
/cast Voidform
    /cast Shadow Word: Madness
/cast [@player] Power Infusion
    /cast Shadow Word: Madness
/cast Shadow Word: Madness
    /cast Mind Blast
/cast Void Torrent
    /cast Mind Flay

# Indented lines are fallbacks: when the first spell can't be cast (not
# enough Insanity, cooldown, no charges), the next line is tried. Power
# Infusion goes on you.
[loop]
1x /cast Voidform
    /cast Mind Blast
    /cast Mind Flay
1x /cast [@player] Power Infusion
    /cast Mind Blast
    /cast Mind Flay
1x /cast Vampiric Touch
1x /cast Shadow Word: Pain
1x /cast Halo
    /cast Mind Blast
    /cast Mind Flay
1x /cast Void Torrent
    /cast Mind Flay
3x /cast Shadow Word: Madness
    /cast Mind Blast
    /cast Mind Flay
2x /cast Tentacle Slam
    /cast Mind Blast
    /cast Mind Flay
3x /cast Mind Blast
    /cast Shadow Word: Madness
    /cast Mind Flay
3x /cast Mind Flay

# AoE button: Tentacle Slam puts Vampiric Touch on several enemies, Halo
# hits everything around you. Tab between targets to spread Shadow Word:
# Pain yourself.
[aoe]
1x /cast Voidform
    /cast Tentacle Slam
    /cast Mind Blast
1x /cast [@player] Power Infusion
    /cast Mind Blast
    /cast Mind Flay
3x /cast Tentacle Slam
    /cast Vampiric Touch
1x /cast Halo
    /cast Mind Blast
    /cast Mind Flay
1x /cast Shadow Word: Pain
1x /cast Vampiric Touch
2x /cast Shadow Word: Madness
    /cast Mind Blast
    /cast Mind Flay
1x /cast Void Torrent
    /cast Mind Flay
2x /cast Mind Blast
    /cast Shadow Word: Madness
    /cast Mind Flay
2x /cast Mind Flay

# Interrupts (red): suggested when your target casts something you can
# interrupt. The Tactara Interrupt key (/tac bind interrupt) tries these in order.
[interrupt]
/cast Silence
/cast Psychic Scream

# Defensives (orange): suggested in combat when the checks pass.
[defensive]
/cast Power Word: Shield @health 60
/cast Vampiric Embrace @health 50
/cast Desperate Prayer @health 40
/cast Dispersion @health 25
]=])
