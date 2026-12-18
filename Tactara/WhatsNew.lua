-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the newest changelog sections, for the "what's new" window.
-- Made from CHANGELOG.md by tests/make_whats_new.py: edit the changelog,
-- then run that script. Don't edit this file by hand.

local ADDON, ns = ...

ns.WHATS_NEW = {
  { version = "0.21.0", lines = {
    "- **Rogues: Hold until cast (new, off by default).** Normally the one-button key moves one step per press, so pressing without enough Energy skips ahead and finishers can come with only a point or two. With this on, the key waits on each builder and finisher until it's really cast: Slice and Dice with the combo points from your opener, three Sinister Strikes, Eviscerate, another Sinister Strike, and around again, with your spec's own skills (Hemorrhage, Rupture, Death Mark, Mutilate) once you have them.",
    "  - Shank, Ghostly Strike and Riposte get the presses in between, so a skill on cooldown never holds up the rest. Adrenaline Rush, Blade Flurry and Cold Blood are up to you while it's on.",
    "  - Before the fight nothing changes: Stealth and your opener work as always.",
    "  - Turn it on at Esc > Options > AddOns > Tactara, under Keys, or with `/tac hold`. The key bar shows what it's waiting on.",
    "  - It uses the game's own cast sequence, and one press is still one press. The AoE key doesn't change.",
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
  { version = "0.19.9", lines = {
    "Rotation review for mid-December: the WoW Forever class changes of December 4, 7 and 15, and the Icy Veins rotation updates since November 24.",
    "- **Arms Warrior: Spearing Strike on every target.** Since December 15 it gives you 15 Rage instead of costing 15, and comes back every 15 seconds instead of 20. The helper now shows it whenever it's ready, right after Overpower (before, only against Giants and Dragonkin), and the key casts it once per loop. It's a talent you can take from 25, and it needs Battle Stance, which the key keeps you in.",
    "- **Elemental Shaman: Lightning Mastery is in the rotation** (the talent at the bottom of the Elemental tree, 40). It's 15 seconds of faster Lightning Bolts and Chain Lightning without a cooldown, and since December 7 it's ready every 2 minutes instead of 3. The key and the helper now use it as soon as it's ready. On a single target, the helper sticks to Lightning Bolt while it's up; on groups, Chain Lightning. Lava Burst is gone from the rotation: it isn't in WoW Forever.",
    "- **Fire Mage, Frostfire build:** with the level 60 Frostfire build (the one with Ice Lance), the key and the helper now fill with Frostfire Bolt instead of Fireball. Every other Fire build still fills with Fireball.",
    "- **Beast Mastery and Marksmanship Hunters:** Volley has a 30-second cooldown since December 4, so with 4 or more enemies the helper shows it right after Multi-Shot instead of last.",
    "- **Survival Hunter** follows Icy Veins' updated rotation: Rapid Fire is in the key and the helper (it speeds up your melee swings too), so is Summon Hawk if you take it, and Mongoose Bite comes before Strider Kick.",
    "- **Enhancement Shaman:** at 60, the helper puts Flame Shock up before Stormstrike, as Icy Veins and Wowhead do. While leveling it still comes after, to save Mana.",
    "- **Protection Paladin:** on a single target, the helper shows Consecration when nothing else is ready. Skip it when you're low on Mana.",
    "- **Talent builds updated to the latest Icy Veins guides** (changed November 26 to December 13). If you follow one of these, Tactara asks before switching you to the new version:",
    "  - **Balance Druid:** both builds are now Icy Veins' own, in place of our stopgap after the November 25 talent changes. Leveling: Insect Swarm at 25 and Moonkin Form at 48 (they were 33 and 53). Level 60: Heart of the Wild 2 instead of Improved Starfire 2.",
    "  - **Feral Bear** (level 60): all in on tanking, with Natural Reaction, Shredding Attacks and Shifting Power in place of the points in Balance.",
    "  - **Assassination Rogue** (level 60): Aggression 3 and Efficient Strikes 2 come in; Weapon Expertise, Lightning Reflexes and Improved Expose Armor go.",
    "  - **Enhancement Shaman:** leveling takes Anticipation, Convection and Improved Reincarnation instead of Elemental Weapons, Concussion and Totemic Focus. Level 60 moves 2 points from Elemental Weapons to Ancestral Knowledge.",
    "  - **Holy Paladin** (level 60): Sanctified Judgement 3 instead of Improved Judgement 2 and Guardian's Favor.",
    "- **Talent planner:** a new **Rotations** button opens the rotation window, the way that window's **Talents** button opens the planner.",
    "- **Talent planner:** the text about a build is now below the trees, so a long one no longer runs over the tree names and talent icons. On level 60 builds, the numbers on the icons now match the list on the right. When Tactara has an update for your build, the **Keep mine** button no longer covers your talent points.",
    "- The December 15 changes also made Warrior's Iron Will a 3-point talent. None of Tactara's builds use it.",
  } },
}
