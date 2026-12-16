-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the newest changelog sections, for the "what's new" window.
-- Made from CHANGELOG.md by tests/make_whats_new.py: edit the changelog,
-- then run that script. Don't edit this file by hand.

local ADDON, ns = ...

ns.WHATS_NEW = {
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
  { version = "0.19.8", lines = {
    "- **Rogues: the helper now shows your combo points and when to spend them.** Your combo points are on the helper's icon (4/5, gold when full), and when it suggests a finisher, a line underneath says why, like \"Slice and Dice: it's down, 2 combo points\" or \"Eviscerate: 5 combo points\". Cat Druids get it too.",
    "- **Rogue finishers follow the current Icy Veins guides** (Combat and Assassination updated December 8-9):",
    "  - Combat: Eviscerate at 5 combo points (was 4), with Cold Blood first if you have it.",
    "  - Assassination: Eviscerate at 5 while leveling and at 3 or more at level 60; Cold Blood with a 5-point Eviscerate.",
    "  - Subtlety: Slice and Dice until you learn Hemorrhage, then Rupture at 5 (was 4); from Death Mark (40), Death Mark at 5 and Eviscerate while it's on cooldown.",
    "  - Subtlety, on a target below 25% health: Eviscerate with whatever combo points you have instead of Slice and Dice or Rupture (\"unless the target is almost dead\", as the guide puts it). WoW Forever hides your target's health from addons, so the game itself shows Eviscerate over the helper's icon once the target drops below 25%, and the line under the icon says so.",
    "- New: `/tac probe target` tests that the game still shows icons by your target's health.",
    "- `/tac probe`: the game's hidden-value checks that need more than a unit now say \"needs more than a unit\" instead of a red error.",
    "- Rotations: new checks `@level 60` / `@level below 60` (use a line only from a level, or before it) and `@targethealth 25` (only when your target is below 25%).",
  } },
  { version = "0.19.7", lines = {
    "- **Enhancement Shaman now pulls with Lightning Bolt**, Icy Veins' first step at every level, and then starts auto-attack. Before Earth Shock at level 4, Lightning Bolt was your only damage spell and the rotation didn't use it, so the key and the helper showed nothing. Now the helper shows Lightning Bolt out of combat, and the key pulls with it and starts auto-attack. Every other rotation was checked at every level from 1 to 60 and none had the same gap; Tactara's tests now check this on every build.",
    "- New: `/tac probe taint`. If you see an error saying something was \"tainted by 'Tactara'\" (one player saw it on nameplates after changing \"Stack Nameplates\" in the options), run it before you /reload. It looks through the game's own tables for anything an addon has tainted and lists each one with the addon the game blames, in a window you can copy. It also saves the report, so it survives a /reload. Read only: it changes nothing.",
    "- Tactara's tests now check on every build that it never sets a global variable by mistake, a common way for addons to taint Blizzard code.",
  } },
}
