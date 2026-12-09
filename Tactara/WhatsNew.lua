-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the newest changelog sections, for the "what's new" window.
-- Made from CHANGELOG.md by tests/make_whats_new.py: edit the changelog,
-- then run that script. Don't edit this file by hand.

local ADDON, ns = ...

ns.WHATS_NEW = {
  { version = "0.19.7", lines = {
    "- **Enhancement Shaman now pulls with Lightning Bolt**, Icy Veins' first step at every level, and then starts auto-attack. Before Earth Shock at level 4, Lightning Bolt was your only damage spell and the rotation didn't use it, so the key and the helper showed nothing. Now the helper shows Lightning Bolt out of combat, and the key pulls with it and starts auto-attack. Every other rotation was checked at every level from 1 to 60 and none had the same gap; Tactara's tests now check this on every build.",
    "- New: `/tac probe taint`. If you see an error saying something was \"tainted by 'Tactara'\" (one player saw it on nameplates after changing \"Stack Nameplates\" in the options), run it before you /reload. It looks through the game's own tables for anything an addon has tainted and lists each one with the addon the game blames, in a window you can copy. It also saves the report, so it survives a /reload. Read only: it changes nothing.",
    "- Tactara's tests now check on every build that it never sets a global variable by mistake, a common way for addons to taint Blizzard code.",
  } },
  { version = "0.19.6", lines = {
    "- **Druid talents after the November 25 hotfix.** The talent planner knows the new Balance tree: Improved Wrath is now **Starlight Wrath**, Improved Moonfire is **Moon and Stars**, Improved Starfire stops at 2 points, and Moonfury is gone (**Dreamstate** takes its place).",
    "- **Balance Druid builds updated.** If you follow one, Tactara asks before switching you to the new version:",
    "  - **Leveling:** the 5 Moonfury points go into Vengeance (from 48), so Moonkin Form still comes at 53. With only 2 points in Improved Starfire, the last points go into Improved Entangling Roots and Overgrowth.",
    "  - **Level 60:** Dreamstate 5 where Moonfury was, Improved Starfire 2, and the 3 spare points in Reflection for mana.",
    "  - Icy Veins hasn't updated its Balance builds for these changes yet. Tactara keeps the rest of their builds as they were and will follow them again once they do.",
    "- **Restoration Druid builds:** same talents, now under the new name Starlight Wrath. If you follow one, you're asked once, but nothing changes in game.",
  } },
  { version = "0.19.5", lines = {
    "- **Talent builds updated to the latest Icy Veins guides** (changed November 16–22). If you follow one of these, Tactara asks before switching you to the new version:",
    "  - **Fury Warrior** (leveling): Blood Craze, Gore Drinker and Deflection in place of Improved Rend, Improved Overpower and Deep Wounds.",
    "  - **Shadow Priest** (leveling): Shadow Focus and Twin Disciplines in place of Shadow Reach and Mental Strength. This is Icy Veins' no-respec path; they also suggest a Meditation build to 40 and a respec into Shadow there.",
    "  - **Subtlety Rogue** (leveling): Dirty Deeds, Master of Deception, Improved Slice and Dice and Precision in place of Improved Ambush, Remorseless Attacks and Lethality.",
    "  - **Survival Hunter** (leveling): no more Lone Wolf, so you keep your pet. Deadly Aspects, Focused Fire and Resourcefulness come in; Improved Stings, Efficiency and Mortal Shots go.",
    "  - **Affliction Warlock** (level 60): Demonology for Demonic Sacrifice in place of Destruction's Bane and Ruin.",
    "  - **Holy Paladin** (level 60): Divine Precision in place of Holy Conduit.",
    "- **Fury Warrior rotation** follows Icy Veins' rewritten guide: Rend, Overpower and Thunder Clap stop once you learn Whirlwind (36), Victory Rush comes first when it's up, and Death Wish and Berserker Rage join the helper's suggestions.",
    "- **Priests: no more Shadow Word: Death.** It hits you for 30% of your health when it doesn't kill the target, and the game hides your target's health, so neither the key nor the helper can tell when it's safe. Remove the # in front of it in your rotation if you want the helper to show it anyway.",
    "- **Shadow Priest** pulls with Mind Blast, as Icy Veins suggests.",
    "- **Subtlety Rogue** opens from Stealth with Garrote (from 14) instead of Cheap Shot.",
    "- **Affliction and Destruction Warlocks:** once you know Demonic Sacrifice, Tactara stops suggesting a demon, because summoning one removes the sacrifice buff. Affliction's key uses Wrack as its filler once you have it.",
    "- `/tac test` rounds buff timers to whole seconds.",
  } },
}
