Tactara is a rotation and talent addon for **WoW Forever**. It can put your rotation on one key, or show you the next spell so you press it yourself. It also has a **rotation builder** and a **talent planner**, so you can shape both without leaving the game. Every class and spec is covered, from level 1 to 60.

## What you get

- **One-button key:** each press casts the next step of your rotation.
- **Rotation helper:** a glow on your action bars and a small popup show the best spell to use right now.
- **Rotation builder:** click or drag your spells into a rotation of your own, or change one of Tactara's.
- **Talent planner:** a leveling build and a level 60 build for every spec, or plan your own point by point.

Use one of them or all four. You press every key yourself.

## Play your rotation

- **The key:** bind it with `/tac bind` to any key, even one your action bar already uses. Your saved keybinds aren't changed, and `/tac unbind` gives the key back. There's an AoE key and an interrupt key too, if you want them.
- **The helper:** press your own spells, and the glow and popup move on as you cast. Interrupts light up red and defensives orange, but only when you need them. A short line gives the reason for the first icon, like "Mortal Strike: off cooldown".
- **It grows with your level.** Spells you haven't learned are skipped, so the same rotation works at level 5 and at 60. When you train a new spell, it joins your rotation automatically.
- **It knows your spec.** Tactara reads your talents and weapons and picks the right rotation. You can also pick one yourself.

## Build your rotation

Type `/tac` to open it. The window looks like the game's own spellbook, with your rotation's steps on the left page and your spells on the right.

- **Click or drag** a spell to add it, even straight from the game's spellbook. Drag the steps into order and right-click to take one out. **Undo** takes back a change.
- **Say how often a step comes up,** and add a fallback for when you don't have its spell yet.
- **Separate lists** for the opener, the main loop, the AoE key, interrupts and defensives.
- **Change one of Tactara's rotations or start a new one.** A new one comes with your attack line, interrupts and defensives already filled in, so you only add the opener and the loop.
- **Prefer text?** The same rotation is there as plain text. Write your own, share it, and import other people's.

## Plan your talents

Type `/tac talents`, or use the **Tactara planner** button at the bottom of your talent window. It looks like the game's own talent window, with all three trees side by side.

- **Ready-made builds:** every spec has a leveling build and a level 60 build from the Icy Veins guides, checked point by point against the game's trees.
- **Make your own:** start from scratch, copy one of Tactara's, or start from the talents you already have, so there's no need to respec. The planner only lets you add points the game would take. Keep as many builds as you like.
- **Level by level:** a list shows which talent to take at each level, and a slider shows your trees at any level from 10 to 60. What you've already learned is marked with a check, and the next point glows.
- **Learn with one click:** **Learn next** and **Learn all** spend your points on the build you picked. Tactara can also learn them when you level up (off by default, never in combat). Otherwise you get a reminder, and the next talent glows in your talent window.
- **Your build never changes under you.** When Tactara updates a build you follow, the trees show what's different, and you choose whether to switch or keep yours.
- **Dual spec:** each spec keeps its own build and rotation, and Tactara switches with you.
- **Share** builds as text and import other people's.

## Every class and spec

| Class | Rotations |
|---|---|
| Warrior | Arms, Fury, Protection |
| Paladin | Retribution, Protection, Holy |
| Hunter | Beast Mastery, Marksmanship, Survival |
| Rogue | Combat, Assassination, Subtlety |
| Priest | Shadow, Discipline, Holy |
| Shaman | Enhancement, Elemental, Restoration |
| Mage | Frost, Fire, Arcane |
| Warlock | Affliction, Demonology, Destruction |
| Druid | Feral (Cat), Feral (Bear), Balance, Restoration |

Rotations follow the WoW Forever class guides and include Forever's new spells. Healing specs get the solo damage rotation you level with. Healing your group stays in your hands, and self-heals still show up as suggestions when you're hurt.

## Reminders

Tactara only tells you. It never casts or buys anything for you.

- **Buffs:** before and after a fight, it says when a buff your rotation keeps up, your pet, or a poison or weapon imbue is missing or running low.
- **New spells:** after you level up, it lists what's waiting at your class trainer, with the spells your rotation uses first.
- **Supplies:** arrows and bullets, Soul Shards, and the reagents and totems your spells need, when they run low.

## Make it yours

- **Two looks:** windows in the style of the game's spellbook and talent window, or simple dark ones. A button at the top switches between them.
- **Displays:** size, how many icons (1 to 10, or the whole rotation), framed or minimal, and whether they show, fade or hide between fights and while you're mounted.
- **Glow and sounds:** how strong the glow is, and an optional sound for interrupts, defensives and buff reminders.
- **Helper icons work like action buttons.** Each shows its keybind and a cooldown sweep. It turns red when your target is out of range, blue when you're short on mana, rage or energy, and grey when it can't be used.
- **Your characters:** copy settings from one to another, make them the default for new ones, or export them as text.
- **Minimap button:** left-click for your rotations, right-click for settings, shift-click for talents. You can move or hide it.
- **Everything is on one page:** Esc > Options > AddOns > Tactara, or `/tac options`.

The glow works on Blizzard's action bars and the popular action bar addons, and with spells inside your own macros. It only draws on top of your buttons and never changes them.

## Getting started

1. Install Tactara and log in.
2. Type `/tac bind` and press the key you want to use. Tactara also offers this the first time you play a character.
3. Press that key in combat, or follow the glow on your bars.
4. From level 10, type `/tac talents` and pick a build.

`/tac help` lists every command.

## Fair play

Tactara is an assistant, not a bot.

- **You press every key.** Each press of the Tactara key does what one press of a normal macro does. WoW only lets addons cast when you press a key or click, so Tactara can't cast by itself or repeat presses.
- **The rotation is set before the fight.** WoW locks addon buttons in combat, so the key steps through a list you can read with `/tac steps`. It can't react to the fight on its own.
- **The helper only points.** It shows you a spell. Using it is up to you.
- **Nothing outside the game controls it.** Tactara runs only inside WoW's addon system. It doesn't move, target or click for you.

Use one key press per cast. Turbo keys, key repeaters and programs that press keys for you break Blizzard's rules whatever addon you use.

## Good to know

- WoW Forever hides some things from addons, like your health, your rage, your target's health and some buffs. Tactara works around this with its own timers and by checking whether each spell can be cast right now. For defensives, it hands the icon to the game, which shows it when you're low.
- In boss fights and arenas, where the game hides even more, the helper follows the rotation order.
- AoE suggestions need **enemy nameplates** turned on.
- Ground-targeted spells, such as Blizzard or Rain of Fire, need you to aim, so only the helper suggests them.
- Rotations and talent builds work on German, French, Spanish and other game clients. Tactara's own windows are in English.

## Feedback and source

Tactara is free and open source under the GNU GPL v3. Report bugs, suggest rotation changes or read the code on GitHub: https://github.com/Zudryx/Tactara

The license covers the code, not the name or logo: a changed version you share needs its own name and logo.

Tactara is a fan-made project. It isn't made, endorsed or supported by Blizzard Entertainment. World of Warcraft is a trademark of Blizzard Entertainment, Inc.
