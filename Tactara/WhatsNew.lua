-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the newest changelog sections, for the "what's new" window.
-- Made from CHANGELOG.md by tests/make_whats_new.py: edit the changelog,
-- then run that script. Don't edit this file by hand.

local ADDON, ns = ...

ns.WHATS_NEW = {
  { version = "0.22.0", lines = {
    "- **Tactara for World of Warcraft (retail), as its own download.** Releases now carry two: **Tactara Forever** for WoW Forever (the same download as always, and the one CurseForge and the updater install) and **Tactara** for the main game (Midnight, 12.1.7). They share their code, but each has only its own game's rotations and talent builds, so the two can't get mixed up. This is the first step: retail rotations aren't written yet. They're coming for every class and specialization, from Icy Veins' retail guides. Until then Tactara says so on retail, and `/tac probe spells` helps write them.",
    "- **Retail: Death Knight rotations**, the first class: Blood, Frost and Unholy, from Icy Veins' Midnight guides (patch 12.1.7). Frost also has its own rotation helper list: the game shows Tactara when Killing Machine or Rime lights up a spell, so the helper puts Obliterate, Frostscythe and Howling Blast first then, Frost Strike when you have the Runic Power, and Pillar of Frost, Frostwyrm's Fury and Empower Rune Weapon when they're ready. Blood has one too: the game hides your buffs and debuffs during a fight, so Tactara times Bone Shield, Coagulopathy and Blood Plague from your own Marrowrend, Death Strike and Blood Boil, and the helper shows Marrowrend six seconds after your last one (about as often as the key does, so your Bone Shield charges stay near full while you take hits), Death Strike when you're low or Coagulopathy is fading, Death and Decay on a Crimson Scourge proc, Vampiric Strike when it lights up, Heart Strike to fill and Death Strike when you're out of runes. It can't see how many Bone Shield charges you have left, so it keeps them topped up on time instead. Unholy runs on Lesser Ghoul stacks, which the game hides, so its helper shows the key's next step. Talents and hero talents you haven't taken are skipped. Every spell name comes from the game's own lists.",
    "- The Windows updater does both games: **Update Tactara Retail.bat** and **Update Tactara Retail (testing).bat** in `TactaraUpdater.zip` find `World of Warcraft\\_retail_` and install the main game's download, the same way the other two do for WoW Forever. Each checks the download is for its game before installing it.",
    "- WoW Forever is unchanged, except that the AddOns list now calls it **Tactara Forever**. The folder is still called Tactara, so your settings and rotation edits stay where they are.",
    "- On retail, the talent planner is off for now: retail's talent trees work differently from WoW Forever's, and support for them is coming.",
    "- New: `/tac probe spells` lists every spell in your spellbook with its exact name and ID (passives, other specializations and spells not learned yet are marked), in a window you can copy. On retail it also lists every talent in your specialization's trees (class, specialization and hero), taken or not. It's saved per character and specialization too.",
    "- `/tac probe` now shows which game Tactara thinks it's in, and your specialization on retail.",
    "- Rotations can check whether a spell is lit up by a proc (`@lit`), for the rotation helper.",
    "- Rotations can top a buff or debuff up early: `@missing Bone Shield @refresh 24` counts it as running out once less than 24 seconds are left.",
    "- New: `/tac probe hotkeys` shows why a helper icon shows its key or not: the action buttons Tactara matched to each spell, what each holds, its key text and the key bound to it. Run it while an icon is missing its key.",
    "- New: `/tac probe auras` watches your buffs and debuffs for 90 seconds and notes every one Tactara manages to read, with how long it lasts. The game hides them during a fight, so this catches the moments it doesn't, like when combat starts and ends.",
    "- New: `/tac probe combat 10` shows what Tactara can see during a fight: ten seconds after you type it (start attacking a training dummy), it lists your power and runes, and for each of your spells whether it's on cooldown, usable or lit up by a proc, then your buffs and your debuffs on the target. Saved per character and specialization, like `/tac probe spells`.",
  } },
  { version = "0.21.0", lines = {
    "- **The key bar shows what your first press really does.** Out of Stealth, a Rogue's key goes into Stealth first, but the bar jumped straight to Garrote or Cheap Shot. Now it shows Stealth, then the opener, and once you're in Stealth, the opener first. The helper does the same.",
    "- **The first step after the pull isn't skipped anymore.** When the key opened with Garrote, Cheap Shot, Faerie Fire or Lightning Bolt, the fight went on with the second step. Now it starts with the first. Charge is unchanged.",
    "- New: `/tac probe key` records what your rotation key does in the next fight (every press, what was ready, what was cast, what the game said) in a window you can copy from. Handy for reporting a problem.",
  } },
  { version = "0.20.0", lines = {
    "- **The helper says why.** The line under the helper popup now gives a reason for every suggestion, not just Rogue and Cat finishers: \"Rend: missing or running out on the target\", \"Mortal Strike: off cooldown\", \"Overpower: lit up by a dodge or a proc\", \"Thunder Clap: 3 or more enemies\". When the game hides what Tactara would need to know, it says \"nothing better is ready\" instead of guessing. Turn it off on the settings page (Suggestions, **Show the reason under the helper**) or with `/tac reasons`.",
    "- **Fixed: the one-button key didn't start over after a fight.** It did reset when combat ended, but every extra press after the kill, or while running to the next enemy, moved it on again, so the next fight began in the middle. Now it stays at the start while no enemy is targeted, and plays its first step until the fight begins. The key bar shows the same.",
    "- **Talent planner: see what an update changes.** When Tactara has updated the build you follow, the trees mark the differences: a green **+2** where the new version takes more points, a red **-3** where it takes fewer. Point at a talent for both numbers. Then choose **Switch to update** or **Keep mine** as before.",
    "- **Talent planner: a level slider.** On leveling builds, drag it to any level from 10 to 60 to see the talents you'd have then. The talent you take at that level is highlighted, and the ones still to come stay grey with the level you take them at. The mouse wheel moves one level at a time.",
  } },
}
