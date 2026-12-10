-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the newest changelog sections, for the "what's new" window.
-- Made from CHANGELOG.md by tests/make_whats_new.py: edit the changelog,
-- then run that script. Don't edit this file by hand.

local ADDON, ns = ...

ns.WHATS_NEW = {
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
  { version = "0.19.6", lines = {
    "- **Druid talents after the November 25 hotfix.** The talent planner knows the new Balance tree: Improved Wrath is now **Starlight Wrath**, Improved Moonfire is **Moon and Stars**, Improved Starfire stops at 2 points, and Moonfury is gone (**Dreamstate** takes its place).",
    "- **Balance Druid builds updated.** If you follow one, Tactara asks before switching you to the new version:",
    "  - **Leveling:** the 5 Moonfury points go into Vengeance (from 48), so Moonkin Form still comes at 53. With only 2 points in Improved Starfire, the last points go into Improved Entangling Roots and Overgrowth.",
    "  - **Level 60:** Dreamstate 5 where Moonfury was, Improved Starfire 2, and the 3 spare points in Reflection for mana.",
    "  - Icy Veins hasn't updated its Balance builds for these changes yet. Tactara keeps the rest of their builds as they were and will follow them again once they do.",
    "- **Restoration Druid builds:** same talents, now under the new name Starlight Wrath. If you follow one, you're asked once, but nothing changes in game.",
  } },
}
