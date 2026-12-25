# Changelog

Each `## x.y.z` section becomes the release notes for that version.

## 0.22.0
- **Tactara for World of Warcraft (retail), as its own download.** Releases now carry two: **Tactara Forever** for WoW Forever (the same download as always, and the one CurseForge and the updater install) and **Tactara** for the main game (Midnight, 12.1.7). They share their code, but each has only its own game's rotations and talent builds, so the two can't get mixed up. Every class and specialization has a first retail rotation, from Icy Veins' retail guides. A specialization without one says so (it doesn't borrow another specialization's rotation), and `/tac probe spells` helps write it.
- **Retail: Death Knight rotations**, the first class: Blood, Frost and Unholy, from Icy Veins' Midnight guides (patch 12.1.7). Frost also has its own rotation helper list: the game shows Tactara when Killing Machine or Rime lights up a spell, so the helper puts Obliterate, Frostscythe and Howling Blast first then, Frost Strike when you have the Runic Power, and Pillar of Frost, Frostwyrm's Fury and Empower Rune Weapon when they're ready. Blood has one too: the game hides your buffs and debuffs during a fight, so Tactara times Bone Shield, Coagulopathy and Blood Plague from your own Marrowrend, Death Strike and Blood Boil, and the helper shows Marrowrend six seconds after your last one (about as often as the key does, so your Bone Shield charges stay near full while you take hits), Death Strike when you're low or Coagulopathy is fading, Death and Decay on a Crimson Scourge proc, Vampiric Strike when it lights up, Heart Strike to fill and Death Strike when you're out of runes. It can't see how many Bone Shield charges you have left, so it keeps them topped up on time instead. Unholy runs on Lesser Ghoul stacks, which the game hides, so its helper shows the key's next step. Talents and hero talents you haven't taken are skipped. Every spell name comes from the game's own lists.
- **Retail: a first rotation for every specialization of every other class**: all 37, tanks included, from Icy Veins' Midnight guides. Each has the one-button key, the AoE button, interrupts and defensives; the rotation helper shows the key's next step until Tactara has seen that class mid-fight. Healers (Holy and Discipline Priest, Holy Paladin, Restoration Druid and Shaman, Mistweaver, Preservation) get the solo damage rotation, as on WoW Forever: healing needs you to pick who to heal, so that stays with you, and their Holy Shock and Penance only go on an enemy. Spells placed on the ground can't be aimed at your target by a macro, so the key drops them where your mouse points (Summon Infernal, Cataclysm, Volley, Meteor, Flamestrike, Blizzard, Healing Rain, Force of Nature, Deep Breath, Breath of Eons); tanks and melee drop theirs at their feet (Sigils, Ravager, Exploding Keg, Surging Totem). Earthquake and Rain of Fire are cast at your target: take their targeted versions. Moves like Fel Rush, Vengeful Retreat, Hover and Harpoon, and Havoc, Vanish and Shadow Word: Death, are left for you to press. Talents you haven't taken are skipped, and every spell name comes from the game's own lists.
- **Retail: the `/tac` window is an open book.** It uses the pages, ribbon and icon frames of the game's own spellbook. The **Builder** tab has your steps on the left page and your spells, with their names, on the right. The **Rotations** tab has your rotations and keys on the left and the rotation's text on the right. Prefer the simple dark window? The **Plain look** button at the top switches on the spot, and **Book look** switches back; unsaved changes stay. It's also in Settings (Rotation window) and as `/tac window`.
- **Retail: spells a talent turned into a passive are skipped.** With Radiant Glory, Wake of Ashes brings Avenging Wrath and there's no Avenging Wrath left to press, but the key and the helper still used it. Now they go straight to the next spell. The same goes for the first talent of a hero tree you didn't choose, which the game lists as taken.
- **Retail: Havoc's key and helper, from a recorded fight.** The recording showed that a skill on cooldown ends the press, so a fallback behind it never went off, and skills written only as fallbacks (Throw Glaive, and Felblade on the AoE key) were never pressed. Every skill has its own steps now, Felblade and Eye Beam come up more often, and Metamorphosis follows Eye Beam and Blade Dance in the opener because it makes both ready again. The helper no longer copies the key: it suggests the best skill that's ready and that you have the Fury for.
- The builder, the editor's help and the guide now say what a fallback really does.
- **Retail: a rotation builder.** `/tac` now opens a view with your spells as icons next to the rotation's steps: click a spell to add it, drag to put things in order, right-click to take one out, and Undo when it wasn't what you wanted. Shift-click (or a drop on a step) adds a fallback for when you don't have that step's spell, `3x` says how often a step comes up, and there's a list each for the opener, the loop, the AoE key, interrupts and defensives. You can also drag spells in from the game's own spellbook. **Text view** is the detailed editor you know, for the same rotation: switch any time, and the builder only touches the lines you change. The status line says so when a first step can't start a fight. New starts from your specialization, with interrupts and defensives already filled in.
- Retail: a rotation you made for one specialization waits while you play another, and is your choice again when you're back.
- **Retail: the key starts on its own.** Out of a fight the key repeats its first step until the fight begins, and Elemental's started with Stormkeeper, a buff on you that never starts one: the key did nothing until you cast something yourself. Elemental now opens with Flame Shock, and Devourer, Havoc, Vengeance and Protection Paladin open with a spell that reaches your target (Consume, Felblade, Fracture, Avenger's Shield) instead of one at your feet.
- **Fixed: the helper's icons lost their key when a spell on your bar turned into another for a while.** In Metamorphosis, a Havoc Demon Hunter's Eye Beam button becomes Abyssal Gaze, and the helper, still suggesting Eye Beam, found no button with that name. Buttons are now found by the spell they started as and by what they turn into too.
- The Windows updater does both games: **Update Tactara Retail.bat** and **Update Tactara Retail (testing).bat** in `TactaraUpdater.zip` find `World of Warcraft\_retail_` and install the main game's download, the same way the other two do for WoW Forever. Each checks the download is for its game before installing it.
- WoW Forever is unchanged, except that the AddOns list now calls it **Tactara Forever**. The folder is still called Tactara, so your settings and rotation edits stay where they are.
- On retail, the talent planner is off for now: retail's talent trees work differently from WoW Forever's, and support for them is coming.
- `/tac probe spells` says which version you took when both choices of a talent share a name ("took Earthquake (462620)").
- New: `/tac probe spells` lists every spell in your spellbook with its exact name and ID (passives, other specializations and spells not learned yet are marked), in a window you can copy. On retail it also lists every talent in your specialization's trees (class, specialization and hero), taken or not. It's saved per character and specialization too.
- `/tac probe` now shows which game Tactara thinks it's in, and your specialization on retail.
- Rotations can check whether a spell is lit up by a proc (`@lit`), for the rotation helper.
- Rotations can top a buff or debuff up early: `@missing Bone Shield @refresh 24` counts it as running out once less than 24 seconds are left.
- New: `/tac probe hotkeys` shows why a helper icon shows its key or not: the action buttons Tactara matched to each spell, what each holds, its key text and the key bound to it. Run it while an icon is missing its key. `/tac probe hotkeys watch` does it for you: for 2 minutes it writes down each time an icon's key goes missing (and once when it's there), with the action bar events of the seconds before, so you don't have to type it at the right moment mid-fight. It runs the full 2 minutes, however many icons are up.
- New: `/tac probe auras` watches your buffs and debuffs for 90 seconds and notes every one Tactara manages to read, with how long it lasts. The game hides them during a fight, so this catches the moments it doesn't, like when combat starts and ends.
- New: `/tac probe combat 10` shows what Tactara can see during a fight: ten seconds after you type it (start attacking a training dummy), it lists your power and runes, and for each of your spells whether it's on cooldown, usable or lit up by a proc, then your buffs and your debuffs on the target. Saved per character and specialization, like `/tac probe spells`.

## 0.21.0
- **The key bar shows what your first press really does.** Out of Stealth, a Rogue's key goes into Stealth first, but the bar jumped straight to Garrote or Cheap Shot. Now it shows Stealth, then the opener, and once you're in Stealth, the opener first. The helper does the same.
- **The first step after the pull isn't skipped anymore.** When the key opened with Garrote, Cheap Shot, Faerie Fire or Lightning Bolt, the fight went on with the second step. Now it starts with the first. Charge is unchanged.
- New: `/tac probe key` records what your rotation key does in the next fight (every press, what was ready, what was cast, what the game said) in a window you can copy from. Handy for reporting a problem.

## 0.20.0
- **The helper says why.** The line under the helper popup now gives a reason for every suggestion, not just Rogue and Cat finishers: "Rend: missing or running out on the target", "Mortal Strike: off cooldown", "Overpower: lit up by a dodge or a proc", "Thunder Clap: 3 or more enemies". When the game hides what Tactara would need to know, it says "nothing better is ready" instead of guessing. Turn it off on the settings page (Suggestions, **Show the reason under the helper**) or with `/tac reasons`.
- **Fixed: the one-button key didn't start over after a fight.** It did reset when combat ended, but every extra press after the kill, or while running to the next enemy, moved it on again, so the next fight began in the middle. Now it stays at the start while no enemy is targeted, and plays its first step until the fight begins. The key bar shows the same.
- **Talent planner: see what an update changes.** When Tactara has updated the build you follow, the trees mark the differences: a green **+2** where the new version takes more points, a red **-3** where it takes fewer. Point at a talent for both numbers. Then choose **Switch to update** or **Keep mine** as before.
- **Talent planner: a level slider.** On leveling builds, drag it to any level from 10 to 60 to see the talents you'd have then. The talent you take at that level is highlighted, and the ones still to come stay grey with the level you take them at. The mouse wheel moves one level at a time.

## 0.19.9
Rotation review for mid-December: the WoW Forever class changes of December 4, 7 and 15, and the Icy Veins rotation updates since November 24.
- **Arms Warrior: Spearing Strike on every target.** Since December 15 it gives you 15 Rage instead of costing 15, and comes back every 15 seconds instead of 20. The helper now shows it whenever it's ready, right after Overpower (before, only against Giants and Dragonkin), and the key casts it once per loop. It's a talent you can take from 25, and it needs Battle Stance, which the key keeps you in.
- **Elemental Shaman: Lightning Mastery is in the rotation** (the talent at the bottom of the Elemental tree, 40). It's 15 seconds of faster Lightning Bolts and Chain Lightning without a cooldown, and since December 7 it's ready every 2 minutes instead of 3. The key and the helper now use it as soon as it's ready. On a single target, the helper sticks to Lightning Bolt while it's up; on groups, Chain Lightning. Lava Burst is gone from the rotation: it isn't in WoW Forever.
- **Fire Mage, Frostfire build:** with the level 60 Frostfire build (the one with Ice Lance), the key and the helper now fill with Frostfire Bolt instead of Fireball. Every other Fire build still fills with Fireball.
- **Beast Mastery and Marksmanship Hunters:** Volley has a 30-second cooldown since December 4, so with 4 or more enemies the helper shows it right after Multi-Shot instead of last.
- **Survival Hunter** follows Icy Veins' updated rotation: Rapid Fire is in the key and the helper (it speeds up your melee swings too), so is Summon Hawk if you take it, and Mongoose Bite comes before Strider Kick.
- **Enhancement Shaman:** at 60, the helper puts Flame Shock up before Stormstrike, as Icy Veins and Wowhead do. While leveling it still comes after, to save Mana.
- **Protection Paladin:** on a single target, the helper shows Consecration when nothing else is ready. Skip it when you're low on Mana.
- **Talent builds updated to the latest Icy Veins guides** (changed November 26 to December 13). If you follow one of these, Tactara asks before switching you to the new version:
  - **Balance Druid:** both builds are now Icy Veins' own, in place of our stopgap after the November 25 talent changes. Leveling: Insect Swarm at 25 and Moonkin Form at 48 (they were 33 and 53). Level 60: Heart of the Wild 2 instead of Improved Starfire 2.
  - **Feral Bear** (level 60): all in on tanking, with Natural Reaction, Shredding Attacks and Shifting Power in place of the points in Balance.
  - **Assassination Rogue** (level 60): Aggression 3 and Efficient Strikes 2 come in; Weapon Expertise, Lightning Reflexes and Improved Expose Armor go.
  - **Enhancement Shaman:** leveling takes Anticipation, Convection and Improved Reincarnation instead of Elemental Weapons, Concussion and Totemic Focus. Level 60 moves 2 points from Elemental Weapons to Ancestral Knowledge.
  - **Holy Paladin** (level 60): Sanctified Judgement 3 instead of Improved Judgement 2 and Guardian's Favor.
- **Talent planner:** a new **Rotations** button opens the rotation window, the way that window's **Talents** button opens the planner.
- **Talent planner:** the text about a build is now below the trees, so a long one no longer runs over the tree names and talent icons. On level 60 builds, the numbers on the icons now match the list on the right. When Tactara has an update for your build, the **Keep mine** button no longer covers your talent points.
- The December 15 changes also made Warrior's Iron Will a 3-point talent. None of Tactara's builds use it.

## 0.19.8
- **Rogues: the helper now shows your combo points and when to spend them.** Your combo points are on the helper's icon (4/5, gold when full), and when it suggests a finisher, a line underneath says why, like "Slice and Dice: it's down, 2 combo points" or "Eviscerate: 5 combo points". Cat Druids get it too.
- **Rogue finishers follow the current Icy Veins guides** (Combat and Assassination updated December 8-9):
  - Combat: Eviscerate at 5 combo points (was 4), with Cold Blood first if you have it.
  - Assassination: Eviscerate at 5 while leveling and at 3 or more at level 60; Cold Blood with a 5-point Eviscerate.
  - Subtlety: Slice and Dice until you learn Hemorrhage, then Rupture at 5 (was 4); from Death Mark (40), Death Mark at 5 and Eviscerate while it's on cooldown.
  - Subtlety, on a target below 25% health: Eviscerate with whatever combo points you have instead of Slice and Dice or Rupture ("unless the target is almost dead", as the guide puts it). WoW Forever hides your target's health from addons, so the game itself shows Eviscerate over the helper's icon once the target drops below 25%, and the line under the icon says so.
- New: `/tac probe target` tests that the game still shows icons by your target's health.
- `/tac probe`: the game's hidden-value checks that need more than a unit now say "needs more than a unit" instead of a red error.
- Rotations: new checks `@level 60` / `@level below 60` (use a line only from a level, or before it) and `@targethealth 25` (only when your target is below 25%).

## 0.19.7
- **Enhancement Shaman now pulls with Lightning Bolt**, Icy Veins' first step at every level, and then starts auto-attack. Before Earth Shock at level 4, Lightning Bolt was your only damage spell and the rotation didn't use it, so the key and the helper showed nothing. Now the helper shows Lightning Bolt out of combat, and the key pulls with it and starts auto-attack. Every other rotation was checked at every level from 1 to 60 and none had the same gap; Tactara's tests now check this on every build.
- New: `/tac probe taint`. If you see an error saying something was "tainted by 'Tactara'" (one player saw it on nameplates after changing "Stack Nameplates" in the options), run it before you /reload. It looks through the game's own tables for anything an addon has tainted and lists each one with the addon the game blames, in a window you can copy. It also saves the report, so it survives a /reload. Read only: it changes nothing.
- Tactara's tests now check on every build that it never sets a global variable by mistake, a common way for addons to taint Blizzard code.

## 0.19.6
- **Druid talents after the November 25 hotfix.** The talent planner knows the new Balance tree: Improved Wrath is now **Starlight Wrath**, Improved Moonfire is **Moon and Stars**, Improved Starfire stops at 2 points, and Moonfury is gone (**Dreamstate** takes its place).
- **Balance Druid builds updated.** If you follow one, Tactara asks before switching you to the new version:
  - **Leveling:** the 5 Moonfury points go into Vengeance (from 48), so Moonkin Form still comes at 53. With only 2 points in Improved Starfire, the last points go into Improved Entangling Roots and Overgrowth.
  - **Level 60:** Dreamstate 5 where Moonfury was, Improved Starfire 2, and the 3 spare points in Reflection for mana.
  - Icy Veins hasn't updated its Balance builds for these changes yet. Tactara keeps the rest of their builds as they were and will follow them again once they do.
- **Restoration Druid builds:** same talents, now under the new name Starlight Wrath. If you follow one, you're asked once, but nothing changes in game.

## 0.19.5
- **Talent builds updated to the latest Icy Veins guides** (changed November 16–22). If you follow one of these, Tactara asks before switching you to the new version:
  - **Fury Warrior** (leveling): Blood Craze, Gore Drinker and Deflection in place of Improved Rend, Improved Overpower and Deep Wounds.
  - **Shadow Priest** (leveling): Shadow Focus and Twin Disciplines in place of Shadow Reach and Mental Strength. This is Icy Veins' no-respec path; they also suggest a Meditation build to 40 and a respec into Shadow there.
  - **Subtlety Rogue** (leveling): Dirty Deeds, Master of Deception, Improved Slice and Dice and Precision in place of Improved Ambush, Remorseless Attacks and Lethality.
  - **Survival Hunter** (leveling): no more Lone Wolf, so you keep your pet. Deadly Aspects, Focused Fire and Resourcefulness come in; Improved Stings, Efficiency and Mortal Shots go.
  - **Affliction Warlock** (level 60): Demonology for Demonic Sacrifice in place of Destruction's Bane and Ruin.
  - **Holy Paladin** (level 60): Divine Precision in place of Holy Conduit.
- **Fury Warrior rotation** follows Icy Veins' rewritten guide: Rend, Overpower and Thunder Clap stop once you learn Whirlwind (36), Victory Rush comes first when it's up, and Death Wish and Berserker Rage join the helper's suggestions.
- **Priests: no more Shadow Word: Death.** It hits you for 30% of your health when it doesn't kill the target, and the game hides your target's health, so neither the key nor the helper can tell when it's safe. Remove the # in front of it in your rotation if you want the helper to show it anyway.
- **Shadow Priest** pulls with Mind Blast, as Icy Veins suggests.
- **Subtlety Rogue** opens from Stealth with Garrote (from 14) instead of Cheap Shot.
- **Affliction and Destruction Warlocks:** once you know Demonic Sacrifice, Tactara stops suggesting a demon, because summoning one removes the sacrifice buff. Affliction's key uses Wrack as its filler once you have it.
- `/tac test` rounds buff timers to whole seconds.

## 0.19.4
- **Defensive suggestions work again on WoW Forever.** The game hides your current health from addons, even out of combat, so Shield Wall, Ice Block, Feign Death, self-heals and every other health-based defensive stayed quiet. Tactara now hands each ready defensive to the game with its health line ("show below 20%"), and the game shows or hides its icon in the orange slot by your health. Tactara never reads it. When several are ready, the first in the list sits on top, so you see the one that applies.
- **Reckless Swings (Warrior)** works the same way: when it's ready and ranks above the helper's suggestion, the game shows it over the big icon while you're above 60% health.
- Because Tactara can't tell when these icons show, they get no glow on your action bars and no defensive sound.
- New: `/tac probe health` checks that the game still allows this. It reports what the game offers and shows two red test squares for 30 seconds; the 0-1 one should show below 90% health and vanish above it.

## 0.19.3
- **Fixed:** a Lua error when you cast a debuff Tactara keeps a timer for (Serpent Sting, Hunter's Mark, Rend and others) while the game hides your target's ID from addons, which it does in some fights. The helper also missed its next step on that cast. Timers now fall back to "your current target", and a cast always moves the helper on. Thanks to the player who tracked down the cause.
- The same kind of hidden value is now handled everywhere Tactara reads one: your target's creature type, combo points, buff names, cooldowns and range. When the game hides one, Tactara treats it as "can't tell" instead of guessing or erroring.
- **Fixed:** the game sometimes gives an empty realm name, and Tactara then saved your settings under your name alone. In "Copy settings from", that made your own character show up as if it were another one. Tactara now remembers each character's full name and realm and keeps using it, and it removes the entry saved without the realm. `/tac probe` also shows your name, the realm the game reports, and the name your settings are saved under.
- `/tac probe` now lists every way the game offers to read your health, and what each one gives. WoW Forever hides your current health from addons even out of combat, so for now Tactara skips suggestions that depend on it (Reckless Swings, defensives at low health) rather than guess. This report shows whether another way works.

## 0.19.2
- **Fixed:** if the key bar or the helper popup was set to a size other than 100%, it crept a little across the screen on every login or `/reload`. It now stays where you put it. Thanks to the player who found the cause and sent the fix.
- **Fixed:** `/tac probe` caused a Lua error in dungeon fights, where the game hides your target's name from addons. It now shows the name as HIDDEN, says which dungeon you're in, and finishes the report. Anything Tactara prints to chat shows hidden values as "(hidden)" instead of erroring.

## 0.19.1
Rotation review for mid-November: the WoW Forever hotfixes up to November 13 and the class guides.
- **Assassination Rogue:** Venom is a passive now: Shank sets it off and your poisons hit harder for a few seconds. The rotation stops trying to cast Venom as a finisher, and the helper shows Shank whenever it's ready.
- **Subtlety Rogue:** the helper waits for 5 combo points before showing Death Mark (it's a finisher, and it stores more damage with more points).
- **Survival Hunter:** once you take Lone Wolf, the helper stops asking you to call your pet.
- **Feral Druid (Cat and Bear):** Berserk isn't in WoW Forever, so it's gone from the rotations. Lacerate is a talent you can take at 25 (not a level 42 spell); the notes say so.
- **Fire Mage:** the helper no longer shows Pyroblast all the time. Pyroblast pays off with Heating Up, which the helper can't count, so it now shows Combustion, Fire Blast and Fireball, and the key still mixes in Scorch and Pyroblast.
- **Affliction Warlock:** after the November 10 hotfix, Wrack makes Corruption, Siphon Life and Bane of Agony tick twice as fast while you channel it. From 40 the opener ends with Wrack, right after your DoTs are up.
- **Holy Priest:** in WoW Forever it's Holy Binding, a passive (your Flash Heal on someone else heals you too), not a Binding Heal spell. The self-heal line that tried to cast it is gone.
- **Arms Warrior:** the helper shows Spearing Strike (talent) ahead of Mortal Strike against Giants and Dragonkin, where it does double damage, as Icy Veins recommends. It needs Battle Stance.
- **All Warriors:** the helper shows Reckless Swings (talent) when you have 60% health or more. It costs a quarter of your base health for extra Rage on your next 4 swings, and it comes after your big hitters, so it shows when they're waiting on Rage or on cooldown. The key doesn't cast it, because the key can't check your health.
- **Fury Warrior:** checked against Icy Veins: Whirlwind before Bloodthirst and Execute is still right. No change.
- **Enhancement Shaman talent build:** Icy Veins changed its leveling build on November 13 to save Mana: one point in Maelstrom Weapon at 43, Water Shield at 46 and Elemental Focus at 57 instead of five Maelstrom Weapon points and Rage of the Farseer. Tactara's build follows it. If you follow the old version, Tactara asks before switching. The rotation now keeps Water Shield up once you have it, in place of Lightning Shield. The level 60 build hasn't changed.
- The other talent builds still match Icy Veins.
- **Your own rotations:** `@health above 60` shows a line only when your health is 60% or more (`@health 35` still means below 35%).

## 0.19.0
- **A cleaner look for the helper popup and the key bar.** Every icon has a thin frame. The best spell now, and your key's next press, are framed in Tactara's cyan (the color of its logo and the glow). The interrupt and defensive slots are framed in red and orange, with an outlined caption in the same color under them. PULL is in cyan too.
- **Display look:** Standard (all of the above) or **Minimal**: just the icons, with a thin red or orange edge left on the interrupt and defensive slots so you can tell them apart. Settings page (Displays) or `/tac look minimal`.
- Tactara's windows (rotation editor, talent planner, what's new, key setup) show the logo and the name in cyan in their title. Menus, buttons and the settings page stay the game's own, so they look like the rest of your UI.
- No gameplay changes.

## 0.18.0
- **Your own limits:** on the settings page (Reminders), or with commands:
  - **Buffs running low:** Early (twice as long left), Normal, Late (half) or Only when missing. `/tac buffs low early`
  - **Low on ammo under** this many shots (200 by default). `/tac supplies ammo 300`
  - **Low on Soul Shards under** this many (2 by default). `/tac supplies shards 3`
  - At 0, ammo and shards only count when you're out.
- **Hide while mounted:** the helper popup and the key bar step aside while you're on a mount or a flight path, and come back when you get off or a fight starts. Off until you turn it on: settings page (Displays) or `/tac mounted on`. While the displays are unlocked they stay, so you can still move them.
- **Feral Druid (Cat and Bear):** the rotations used Faerie Fire (Feral), which WoW Forever removed, so the pull and the armor debuff were skipped. In Forever plain Faerie Fire works in Bear and Cat Form (free, 6-second cooldown), and the rotations use that now: to pull, in the opener and to keep the debuff up.
- **Games in other languages:** Feral Charge now finds the right spell (in Forever the talent is the charge itself, in Cat and Bear Form), and a few spell IDs with old names were dropped. On English games nothing changes.

## 0.17.0
- **After the fight:** a couple of seconds after combat ends, Tactara checks the buffs your rotation keeps up, for every class: Blessings, Righteous Fury and your aura, Fortitude and Inner Fire, Mark of the Wild and Thorns, Arcane Intellect and your armor, Demon Armor, aspects, Lightning or Water Shield, Battle Shout (when you have the rage left over), your pet, and a Rogue's poisons or a Shaman's weapon imbue. Anything missing or running low shows under the helper for 30 seconds and in chat (the same line at most every 2 minutes). Seals are left out: they'd run out before the next pull anyway. No target needed.
- **Running low counts too,** before the pull and after the fight: an hour-long Blessing under 5 minutes, a 30-minute buff under 2, a 5 to 10 minute one under 1, Battle Shout under 30 seconds. The line says how long is left, like *Blessing of Might (4 min left)*. Seals still only show when they're missing or about to drop. Auras, aspects and forms never run low.
- **A sound for buff reminders,** off until you pick one: settings page (Reminders) or `/tac sound buffs ready`.
- The setting is now **Buffs before and after a fight** (settings page, Reminders); `/tac buffs on` / `helper` / `off` works like `/tac prepull`.
- **A buff you click off (or that's dispelled, or lost when you die) is noticed now.** In a fight the game hides your buffs, so Tactara times them from your casts, and a timer can't see a buff come off. Once the fight is over, when the game is showing your buffs again, its "not there" wins over the timer: the after-the-fight check and the before-the-pull line list it, and the opener puts it back up.
- When the game hides your buffs, Tactara times them from your casts. Now a buff that replaces another (one Seal for another, one Blessing, aura, aspect, armor or shield for another) ends the old one's timer too, so Tactara doesn't think your old aspect is still up.
- `/tac probe reminders` shows each buff's time left and what the after-the-fight check sees.
- Tactara still only tells you; you cast the buff.

## 0.16.1
- **Paladin auras:** the helper and the before-the-pull line now see the aura you have on, even after a reload or when you turned it on before logging in. Tactara reads it from your aura bar (the stance bar), which the game always shows to addons. The same goes for Warrior stances, Druid forms and Shadowform. `/tac probe reminders` lists what's on your stance bar.
- No gameplay changes.

## 0.16.0
- **What's new:** after Tactara updates, a window shows what changed (including any versions you skipped), once for all your characters. `/tac new` shows it any time. Turn it off on the settings page (Reminders).
- **Set up your keys:** a character with no Tactara key gets a small window, before the talent planner question, with the same key buttons as the settings page: **One-button key**, **AoE key**, **Interrupt key**, and **Remove** to give them all back. Click a button and press any key; right-click one to clear it. **Done** closes it (with no key set, it asks again next time); **No thanks** doesn't ask again. `/tac reset keybinds` (or `/tac keys`) opens it any time and keeps the keys you have. The glow and the helper popup work without a key.
- First-time questions (your key and the talent planner) can be turned off for all your characters on the settings page (Reminders).
- **Share your settings:** `/tac export` (or **Export** on the settings page, Your characters) gives this character's settings as text, to back them up or give them to a friend on any account or computer. `/tac import` takes it back: you're asked first, and keys only come along if you choose **With keys**.
- **Games in other languages:** rotations and talent builds now work on German, French, Spanish and other game clients. Tactara finds each spell's name in your language by its spell ID; its own windows stay in English. `/tac probe locale` checks the IDs against your game. On English games nothing changes.
- **Sound alerts:** pick a sound to play when the red interrupt slot lights up, and one for the orange defensive slot (raid warning, ready check, alarm clock, map ping or whisper). Both are off until you pick one on the settings page (Suggestions) or with `/tac sound interrupt raid`. `/tac sound test` plays them. Like the glow, a sound only tells you; you still press the key.
- **Supplies:** a Hunter's arrows or bullets (under 200), a Warlock's Soul Shards (under 2), and the reagents and totems your spells need: Flash Powder when your rotation uses Vanish, an Ankh for Reincarnation, a Fire Totem for your fire totems, and so on. You see them under the helper popup when you target an enemy, in chat when one runs low or runs out, and at a vendor that sells one. `/tac supplies` shows the list any time; settings page (Reminders) or `/tac supplies on` / `helper` / `off`. Tactara never buys anything.
- No gameplay changes.

## 0.15.0
- **Level 60 talent builds:** every spec now has a level 60 build as well, the main raid and dungeon build from each Icy Veins spec page (Druid has one for Cat and one for Bear), checked against the game's trees. They're under **Level 60** in the planner, below the leveling builds.
- **Switching at 60:** unlearn your talents at your class trainer (it costs gold), then **Use this build** and **Learn all**. The planner says so when your talents don't fit a level 60 build.
- **When you reach 60,** Tactara asks once whether to look at the level 60 build for your spec. Nothing changes unless you pick it.
- The planner's build list is grouped (**Leveling**, **Level 60**, **Yours**) and leaves out your class name. Level 60 builds are listed point by point instead of level by level.
- No gameplay changes.

## 0.14.0
- **Talent builds for every class:** leveling builds for every spec of Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock and Druid (one Feral build for Cat and Bear), level 10 to 60, from the Icy Veins leveling guides. Each is checked point by point against the game's talent trees.
- **Warrior builds updated:** Arms, Fury and Protection now follow the Icy Veins leveling guides too. If you follow one, Tactara asks before anything changes: **Switch**, **Later** or **Keep mine**.
- **Talent planner, Hunter:** the trees draw and check correctly. The Hunter data has a second Lightning Reflexes far off to the side, an Improved Serpent Sting far below the tree, and an arrow from Bestial Wrath back up to Intimidation (which would make each need the other). Those are left out.
- **Before the pull:** when you target an enemy and you're not fighting yet, a line under the helper popup lists what your rotation wants up and isn't: a buff it keeps up, your pet, or a poison or weapon imbue (Rogue, Shaman). A chat line says the same at most once a minute. Tactara only tells you; you cast it. Settings page (Reminders) or `/tac prepull on` / `helper` / `off`.
- **Trainer reminder:** when you level up, a chat line lists the spells now waiting at your class trainer, the ones your rotation uses first. `/tac trainer` shows the list any time. New spells only, not new ranks.
- **Dual spec:** each spec keeps its own talent build and rotation choice. Switch specs and Tactara switches with you, and says which build it's following. The talent glow only shows on your active spec's tab.
- **The same settings on all your characters:** copy keys, display positions and sizes, the glow, suggestions, minimap button and talent options from another character (settings page > Your characters, or `/tac copy`). Or make them the default every new character starts with (`/tac defaults`). Rotation and talent builds always stay each character's own. Characters show up in the list after you've played them once with this version.
- **A one-time question on each character:** the first time you play a character with Tactara (a new character, a fresh install, or one that hasn't picked a talent build), Tactara asks once whether to open the talent planner. Below level 10 you can choose **At level 10** instead, and you're asked again when you get your first talent point. Never in combat. Characters already following a build aren't asked. Turn it off for all your characters on the settings page (Talents).
- **Build updates are your choice:** when Tactara updates one of its talent builds that you're following, you keep following the version you picked. Tactara asks once: **Switch**, **Later** or **Keep mine**. It tells you where the build changed and whether the new version fits your talents or would need a respec. **Keep mine** saves your version as your own build, which never changes. The planner shows the same choice.
- **Talent planner, Warlock and Priest:** the trees now draw and check correctly. The game puts a few talents slightly off the grid (Warlock's Improved Life Tap and Amplify Curse), which made Suppression look like it needed 5 points first. A stray second Holy Specialization in the Priest data is now ignored.
- No gameplay changes.

## 0.13.0
- **Talent planner (`/tac talents`):** your three talent trees, read from the game, with a build point by point from level 10 to 60.
- **Tactara's builds:** Arms, Fury and Protection leveling builds for Warrior, from current Forever guides and checked against the game's trees. More classes are coming.
- **Your own builds:** start new, copy one of Tactara's, or **start from your talents** (keep the points you have, no respec needed), then click talents in the order you want them. The planner only lets you add points the game would take. Share builds as text and import other people's.
- **Learn next / Learn all:** learn the next points of the build you're using with one click. **Learn automatically when I level up** is there too, off by default. Never in combat.
- The next talent glows in your talent window, and a chat line reminds you when you have points to spend. Both can be turned off on the settings page (Talents).
- Open the planner with the new **Tactara planner** button at the bottom of the game's talent window, the **Talents** button in `/tac`, or shift-click the minimap button.

## 0.12.1
- **`/tac probe talents`:** a read-only report on how your talents and the talent window look to Tactara, shown in a window you can copy from. It's groundwork for a talent planner and changes nothing.
- No gameplay changes.

## 0.12.0
- **Minimap button:** left-click opens the rotation editor, right-click the settings page. Drag it to move it around the minimap. Works with round and square minimaps.
- Show or hide it on the settings page (Displays) or with `/tac minimap`; `/tac minimap reset` puts it back where it started.
- The minimap's addon menu still has Tactara too, with the same clicks.
- No gameplay changes.

## 0.11.1
- **Tactara is now licensed under the GNU GPL v3** (it was MIT). You can still fork it and share changes, as long as your version stays open source under the same license.
- **The name and logo stay with Tactara:** a changed version you share needs its own name and logo. See NOTICE.md.
- The license and notice now come with every download.
- No gameplay changes.

## 0.11.0
- **See further ahead, or just one icon:** the key bar and the helper popup can each show 1 to 10 icons instead of always 3.
- **Key bar: whole rotation** shows every step your key will cast until the rotation repeats.
- **Helper popup: everything usable now** shows every spell in your rotation you can use right now, best first.
- Extra icons are added on the right, so the first icon stays where you put it.
- On the settings page (Displays), or `/tac icons helper|key 1-10|all` and `/tac icons 3` for both.
- No gameplay changes.

## 0.10.0
- **Between fights, your choice:** the helper popup and the key bar can each show normally, go see-through or hide when you're out of combat with no enemy targeted. They come back the moment you target an enemy or combat starts.
- A slider sets how visible see-through is (10% to 90%).
- Defaults match before: the helper popup goes see-through, the key bar stays as it is.
- On the settings page (Displays), or `/tac fade helper|key show|fade|hide` and `/tac fade 40`.
- While the displays are unlocked, "hide" shows them see-through instead so you can still move them.
- No gameplay changes.

## 0.9.0
- **Helper icons tell you more**, like your action bars do: a clock sweep while a spell is on cooldown, red when your target is out of range, blue when you're short on mana, rage or energy, and grey when it can't be used right now. In boss fights and arenas, where WoW hides this, the icons stay plain.
- Both can be turned off on the settings page (Displays).
- No gameplay changes.

## 0.8.0
- **Tactara has an icon.** It shows next to Tactara in WoW's addon list.
- Tactara is also in the minimap's addon menu: left-click opens the rotation editor, right-click the settings page.
- No gameplay changes.

## 0.7.1
- The key buttons on the settings page now show the key each one is set to (or "Not set"), and update as soon as you set or remove a key, or change it in WoW's Keybindings menu.

## 0.7.0
- **Settings page:** Esc > Options > AddOns > Tactara (or `/tac options`, or the new **Settings** button in the `/tac` window). Rotation choice, keys, both displays, the bar glow and suggestions are all on one page now; the `/tac` commands still work.
- **Display size:** make the helper popup and the key bar anywhere from 50% to 200%. They stay where you put them when you resize.
- **Reset positions** puts both displays back in the middle of the screen if you lose one.
- No gameplay changes.

## 0.6.0
- **Every class is here.** New rotations for Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock and Druid, one per spec (Druid gets both Cat and Bear), built from the WoW Forever guides and Forever's new spells: Holy Strike and Seal of Fury, Summon Hawk and Strider Kick, Shank, Mutilate and Venom, Shadow Word: Death and Penance, Lava Burst and Stormstrike, Arcane Blast, Ice Lance and Frostfire Bolt, Bane of Agony and Wrack, Lacerate and Primal Bite.
- Auto-pick works for every class: it reads your talent trees, then your weapon, then picks a default. Druids with Feral points get Cat or Bear from the talents they took.
- Healing specs get the solo damage rotation you level with. Healing your group stays in your hands.
- The helper knows more: Exorcism and Holy Wrath only on Undead and Demons, a reminder when your pet is missing, and finishers when you likely have the combo points.
- Pet abilities like Spell Lock are recognized, and the rotation updates when your pet changes.
- Warrior: a few steps that only had situational spells (Victory Rush, Overpower, Execute) now fall back to Heroic Strike, Slam or Cleave instead of doing nothing.
- `/tac probe` now checks things for your own class.

## 0.5.1
- Added a fair-play note to the guide, the GitHub page and `/tac help`: Tactara is an assistant, and every cast comes from your own key press. The addon list now says "You press every key."
- Removed the old "not tested in game yet" warning from the guide.
- No gameplay changes.

## 0.5.0
- New name: Cadence is now **Tactara**, because another addon already uses the old name. The slash command is now `/tac` (or `/tactara`).
- Your settings come with you. The updater copies your rotation edits, keys and options over to Tactara and moves the old folder out of AddOns. Keys you set in WoW's Keybindings menu move over the first time you log in.
- If you used the old updater: download `TactaraUpdater.zip` from this release once and run it with WoW closed. The old updater can't find the renamed download.
- No gameplay changes.

## 0.4.3
- Tactara now describes itself in its own words: removed references to other addons from the addon, its notes and its guide. No gameplay changes.

## 0.4.2
- Battle Shout, Rend, Thunder Clap, Demoralizing Shout and Sunder Armor now drop off the helper after you cast them. WoW Forever doesn't report these buffs and debuffs to addons, so Tactara times them from your own casts. If the game does report one, Tactara uses that instead.
- The opener skips Battle Shout while it's still up.
- First release on GitHub, with the Windows updater (`TactaraUpdater.zip`).

## 0.4.1
- Much stronger bar glow by default (thicker border, halo, tinted icon). `/tac glow strong / normal / subtle`, plus `/tac glow test` for a 3-second preview.

## 0.4.0
- Helper popup showing the best skill to use right now, separate from the key bar.
- Interrupts (red) and defensives (orange), shown only when needed. `/tac bind interrupt` for an interrupt key.
- Stuns and crowd control in each rotation, off by default.

## 0.3.0
- Reads your talents and weapons to pick the rotation (`/tac build`).
- Priority lists for the helper, with live checks: `@missing`, `@nodebuff`, `@enemies`.

## 0.2.0
- Bar highlight: glow on the next spell on your action bars.

## 0.1.x
- One-button rotations for Warrior (Arms, Fury, Protection), level-aware.
- In-game editor, `/tac bind` key picker, pull (Charge) display, diagnostics.
