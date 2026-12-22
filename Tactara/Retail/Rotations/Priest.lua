-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara (retail): built-in Priest rotations.
--
-- From the Icy Veins Midnight Shadow rotation page and the Discipline and
-- Holy damage rotations (patch 12.1.7, checked December 21 2026), turned
-- into one-button sequences. Every spell name is the game's own, from /tac
-- probe spells on a level 61 Priest (tests/retail_spells). Discipline and
-- Holy get the solo damage you level with; healing needs you to pick who to
-- heal, so that stays with you.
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

ns.RegisterBuiltin([=[
name: Priest - Discipline
class: PRIEST
game: retail
spec: 256
notes: Solo damage for a Discipline Priest: Penance and Mind Blast on cooldown, Shadow Word: Pain kept up, Smite to fill. Penance only goes on an enemy here; Shadow Word: Death is yours to press. Healing your group (Power Word: Shield, Radiance, Flash Heal) is up to you.

# Icy Veins (Discipline leveling guide): Penance on cooldown, Mind Blast on
# cooldown, Smite to fill. Penance only goes on an enemy ([harm]), so it
# never heals a friend you have targeted by mistake. Shadow Word: Pain is
# recast on a count because the game hides your debuffs mid-fight.
[opener]
/cast Shadow Word: Pain
/cast [harm,nodead] Penance
    /cast Mind Blast
/cast Mind Blast
    /cast Smite
/cast Smite

[loop]
2x /cast Shadow Word: Pain
3x /cast [harm,nodead] Penance
    /cast Mind Blast
    /cast Smite
3x /cast Mind Blast
    /cast Smite
6x /cast Smite

# AoE button: Holy Nova hits everything around you.
[aoe]
2x /cast Shadow Word: Pain
2x /cast [harm,nodead] Penance
    /cast Holy Nova
2x /cast Mind Blast
    /cast Holy Nova
5x /cast Holy Nova
    /cast Smite

[interrupt]
/cast Psychic Scream

[defensive]
/cast [@player] Power Word: Shield @health 70
/cast [@player] Flash Heal @health 45
/cast Desperate Prayer @health 40
/cast [@player] Pain Suppression @health 30
]=])

ns.RegisterBuiltin([=[
name: Priest - Holy
class: PRIEST
game: retail
spec: 257
notes: Solo damage for a Holy Priest: Holy Word: Chastise on cooldown, Holy Fire often, Shadow Word: Pain kept up, Smite to fill. AoE button: Holy Nova. Healing your group is up to you.

# Icy Veins' damage rotation: Holy Word: Chastise on cooldown, Holy Fire
# regularly, Smite to fill; Holy Nova against many enemies.
[opener]
/cast Holy Fire
    /cast Smite
/cast Holy Word: Chastise
    /cast Smite
/cast Shadow Word: Pain
/cast Smite

[loop]
1x /cast Holy Word: Chastise
    /cast Smite
2x /cast Holy Fire
    /cast Smite
2x /cast Shadow Word: Pain
7x /cast Smite

# AoE button (Icy Veins, 4 or more enemies): Chastise, Holy Fire, then
# Holy Nova.
[aoe]
1x /cast Holy Word: Chastise
    /cast Holy Nova
2x /cast Holy Fire
    /cast Holy Nova
1x /cast Shadow Word: Pain
6x /cast Holy Nova
    /cast Smite

[interrupt]
/cast Psychic Scream

[defensive]
/cast [@player] Holy Word: Serenity @health 40
/cast [@player] Flash Heal @health 50
/cast Desperate Prayer @health 40
/cast [@player] Guardian Spirit @health 20
]=])
