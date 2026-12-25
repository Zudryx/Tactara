-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the newest changelog sections, for the "what's new" window.
-- Made from CHANGELOG.md by tests/make_whats_new.py: edit the changelog,
-- then run that script. Don't edit this file by hand.

local ADDON, ns = ...

ns.WHATS_NEW = {
  { version = "0.21.1", lines = {
    "Rotation update for the Icy Veins WoW Forever guides of December 16 to 20.",
    "- **Arms Warrior:** the helper keeps Rend up first, then Spearing Strike, Overpower, Mortal Strike, Execute and Slam. Reckless Swings comes after Slam, when you're short on Rage.",
    "- **Protection Warrior:** the helper shows Shield Block whenever it's ready (before, only below 70% health), and Revenge before Shield Slam when both are ready.",
    "- **Destruction Warlock:** Bane of Agony, Immolate and Corruption go up before Conflagrate. Shadowburn joins the key and the helper once you have the Shadow and Flame talent, which gives its Soul Shard back. Before that it's still up to you. With the Amplify Curse talent, the helper shows it right before Bane of Agony.",
    "- **Feral Druid (Cat):** the helper suggests finishers at 4 combo points instead of 5, after Rake. With the Predatory Discipline talent it's Ferocious Bite, without it Rip, and Ferocious Bite only on a full bar while Rip is up.",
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
