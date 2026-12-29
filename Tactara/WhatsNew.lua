-- Copyright (C) 2026 Zudryx. Part of Tactara, licensed under the GNU GPL v3 only.
-- SPDX-License-Identifier: GPL-3.0-only

-- Tactara: the newest changelog sections, for the "what's new" window.
-- Made from CHANGELOG.md by tests/make_whats_new.py: edit the changelog,
-- then run that script. Don't edit this file by hand.

local ADDON, ns = ...

ns.WHATS_NEW = {
  { version = "0.21.4", lines = {
    "- **The one-button key doesn't recast what's still up.** Some skills have no cooldown, so with everything else on cooldown they went off every time the loop came around: a Paladin's 30-second Seal every 4 or 5 seconds. Now the key casts them once and leaves them alone until they're about to run out. This goes for Paladin Seals, an Enhancement Shaman's Searing Totem, Serpent Sting, Rend and Demoralizing Roar or Shout. On a new target, Serpent Sting and Rend go up again right away.",
    "- **Paladins: one Seal before the fight, not three.** While you ran up to an enemy, the key kept casting your Seal again. Tactara only counted a buff as up with 30 seconds or more left, and that's all a Seal lasts. The Seal you pull with now counts for the fight too, so it isn't cast again a few seconds in.",
    "- While the Seal is up, its press goes to Holy Strike or Judgement instead.",
    "- The key learns how fast you press from your fights to know when that is. It takes one fight to get used to you.",
    "- **Slow openers aren't cast twice.** Once Pyroblast, Immolate or another opener is on its way, the key moves on to the next step.",
    "- The key bar doesn't show a skill the key is going to skip.",
    "- **Rogues: the helper knows how long your Slice and Dice and Rupture last.** It looks at how many combo points you spent, 9 to 21 seconds for Slice and Dice and 8 to 16 for Rupture, plus Improved Slice and Dice and Blood Splatter, and suggests them again when they're about to run out. It used to guess 15 and 12 seconds every time.",
    "- **Feral Druids:** once you have Bear Form, the key and the helper don't fall back on Wrath or Moonfire anymore. Those were for levels 1 to 9, and casting them can take you out of your form.",
    "- `/tac probe key`: a skill the key had queued two presses earlier isn't called \"sent by something else\" anymore.",
  } },
  { version = "0.21.3", lines = {
    "- **Talent planner: a landscape for your faction.** The **Background** button now switches between your class's painting and an Alliance or Horde landscape, whichever side your character is on.",
    "- **Hunters: the helper switches to melee when something reaches you.** Shots need about 8 yards, so up close it shows Mongoose Bite when it lights up, Raptor Strike and Wing Clip, and no shots you're too close for. Survival shoots on the way in and goes to melee once it's there. The one-button key can't see the distance, so Raptor Strike has steps of its own in it now (and Arcane Shot in Survival's).",
    "- **Hunters: the one-button key casts Hunter's Mark once.** It used to cast it on every press until the first arrow landed. Now it marks, then goes on to the shot that starts the fight, and it skips the Mark on an enemy that has it already.",
    "- **Fixed: the helper got stuck on a buff you already had.** A level 4 or 5 Hunter was told to cast Aspect of the Monkey until Arcane Shot at level 6, and a level 1 to 3 Paladin Seal of Righteousness, because there was nothing else to suggest. Now the next attack is shown dimmed, with what it's waiting for, and nothing glows on your bars.",
    "- **Fixed:** buffs you had before you logged in could count as missing during a fight, when WoW Forever hides them. Tactara remembers the ones it saw on you before the fight now.",
    "- New for your own Hunter rotations: `@melee`, only when your target is close enough to hit.",
    "- **Fixed:** the handle of the talent planner's level slider sat past the end of its track until you moved it.",
    "- The landscape has no lighter strips between the trees anymore, and the download is about half the size.",
  } },
  { version = "0.21.2", lines = {
    "- **The `/tac` window is an open book.** It uses the pages and icon frames of the game's own spellbook. The **Builder** tab has your steps on the left page and your spells, with their names, on the right. The **Rotations** tab has your rotations and keys on the left and the rotation's text on the right, **Talents** opens the talent planner, and **Settings** the settings page.",
    "- **The talent planner looks like the game's talent window.** Your class's painting is behind the three trees, with the game's own frames and arrows: yellow is every point, green is some, a green check mark means learned, and the next point glows. Your builds are on the left and the build level by level on the right. **Background** switches to a landscape instead of the painting. The builds list scrolls now, so it can hold as many of your own as you like.",
    "- **Prefer the old windows?** The **Plain look** button at the top switches on the spot, and **Book look** switches back. Unsaved changes stay. It's also in Settings (Rotation window) and as `/tac window`.",
    "- **A rotation builder.** Your spells are icons next to the rotation's steps: click a spell to add it, drag to put things in order, right-click to take one out, and Undo when it wasn't what you wanted. Shift-click (or a drop on a step) adds a fallback for when you don't have that step's spell, `3x` says how often a step comes up, and there's a list each for the opener, the loop, the AoE key, interrupts and defensives. You can also drag spells in from the game's own spellbook.",
    "- **The text editor is still there**, for the same rotation: the Rotations tab in the book, **Text view** in the plain window. Switch any time; the builder only touches the lines you change.",
    "- **New** starts from the rotation you're using, with its attack line, interrupts and defensives already filled in.",
    "- The editor's help and the guide now say what a fallback really does: it's used while you don't have the spell above it, or when that spell's [condition] isn't met. A spell on cooldown ends the press.",
  } },
}
