# Maintaining Tactara rotations

These are the steps the scheduled rotation review follows. A person can follow them too.

## Ground rules

- **Tactara stays an assistant.** Never add anything that casts without the player's own key press, repeats presses, changes what the key casts mid-fight on its own, or controls the game from outside (the updater only downloads files). If a guide's advice could only be followed by automating play, leave it out and say so in the pull request.
- **Don't name other rotation or one-button addons** in the addon, its guide, the changelog or pull requests, and never suggest Tactara is one of them or works with them. (Listing the action-bar addons the glow works with is fine.)
- **License headers.** Tactara is GPL-3.0 only. New Lua files start with the same two license lines as the others (`-- Copyright (C) 2026 Zudryx. ...` and `-- SPDX-License-Identifier: GPL-3.0-only`). Don't change `LICENSE`, which must stay the unmodified GPL text; the name and logo terms live in `NOTICE.md`.
- **The owner tests before anything reaches players.** WoW Forever work goes on the `testing-forever` branch, made from `main`. (The `testing` branch is retail, the main game: another code line with its own test builds, `retail-vX.Y.Z-test.N`. Never put a WoW Forever change there, and never merge it into `main` or `testing-forever` unless the owner says so. After a WoW Forever release, `main` is merged into `testing`, so retail gets the fixes.) WoW Forever versions stay 0.21.x until the owner brings the two lines together: 0.22.0 is taken by retail. Each push to `testing-forever` publishes a GitHub **pre-release** test build (`vX.Y.Z-test.N`): not on CurseForge, and the normal updater skips it ("Update Tactara (testing).bat" installs it). Merge `testing-forever` into `main` only after the owner approves; that publishes the normal GitHub release and uploads to CurseForge. A test build needs a version that isn't released yet: bump the version first (pushes for an already-released version, like docs-only changes, make no test build).
- **Talents are learned only by the player's choice:** a Learn click, or level-up learning the player turned on. Never in combat, only the build the player picked.
- **Keep the CurseForge page in step.** `docs/curseforge-description.md` is the text on the CurseForge project page. When a release changes what Tactara does (a new class feature, setting or limit), update it too, with the same rules as the README.

## 1. Check the guides

For every class in `Tactara/Rotations/` (all nine classes), check the current **WoW Forever** guides for each spec:

- Icy Veins (`icy-veins.com/wow-forever/...`). Start with its changelog (`icy-veins.com/wow-forever/changelog`): it dates every guide page change and links the current page. Open only the rotation, talent and leveling pages that changed since the last review, with the normal web page reader. A date at the top of a page can be older than its newest changelog entry, so go by the changelog. If a page refuses to load, look for its current link once in the changelog or a search, then skip it and say so; don't work around a block.
- Warcraft Tavern (`warcrafttavern.com/forever/...`)
- Wowhead (WoW Forever guides)
- Mobalytics and Method (WoW Forever), when they have a guide for that spec

What to look for: priority order changes, new or renamed abilities, the level spells are learned at, talent-tree changes (a spec's signature talents), opener changes, and patch notes that change how a spell works (cooldown, stance, rage cost, proc).

Write rotations in our own format and our own words. Never copy guide text into the repo or the pull request; link the sources instead.

## 2. Update the rotation files

- `Tactara/Rotations/<Class>.lua`, one `ns.RegisterBuiltin([=[ ... ]=])` block per spec.
- Sections: `[keypress]`, `[opener]`, `[loop]`, `[aoe]`, `[priority]`, `[interrupt]`, `[defensive]`. The format is in `Tactara/README.md` and at the top of `Tactara/Parser.lua`.
- `tree:` = the talent tree's name. `weapon:` = two-hand / dual / shield. New talent trees need their signature talents added to `TREE_SIGNATURES` in `Tactara/Build.lua`.
- Buffs and debuffs used with `@missing` / `@nodebuff` need a duration in `DEFAULT_DURATIONS` in `Tactara/Tracker.lua`.
- Hunters: melee is 0-5 yards, shots 8-35, and the helper works out which from what the game says about range (`ns.TargetClose`, `Reach` in `Helper.lua`). Auto Shot decides (Blizzard's gamepad bar asks for it too): when it reaches, you aren't in melee. A melee spell only counts once it has said "out of range" while Auto Shot reached, because test build 131 suggested Raptor Strike at range. A shot you're too close for isn't suggested, one that's too far away comes last. The key can't see distance (no macro condition or secure function gives it), so melee attacks and Survival's shots have their own steps. Not recorded yet: what the game says about Raptor Strike's range, and whether `!Auto Shot` in `[keypress]` ends the press while an enemy is too close. `/tac probe key` on a Hunter writes both down (its RANGE lines).
- Outside a fight the key waits on the first step that starts one (`holdStep`, `ns.StepThatPulls` in `Parser.lua`), so extra presses don't use up the opener. Hunter's Mark doesn't start a fight, so it's cast once before that. A spell like it at the start of another rotation belongs in `NO_FIGHT`, or the key repeats it until something else starts the fight.
- The key keeps some skills up (`UPKEEP` in `Parser.lua`): their loop step is `/castsequence reset=... Spell, null`, WoW's own command, which goes on only when the cast worked and then does nothing. Two versions of the line take turns, a number of presses each (`ns.PhasePresses` in `Engine.lua`), from the skill's length and the player's press speed (`TactaraCharDB.pressEvery`, measured in fights). `tests/key_fight.lua` plays whole fights through the real key and compares both ways, `v` prints the numbers. A Seal that's up when the fight starts sits out the first presses (`ns.FightStarts`, set in `PLAYER_REGEN_DISABLED`, before the game locks the buttons), and the main and AoE keys share the count. Recorded on a level 17 Paladin (December 2026): once the cast worked, the sequence line casts nothing more. Not recorded in the game yet: whether a fallback line behind the finished sequence goes off in the same press.
- Slice and Dice isn't one of them, on purpose. The secure snippet can't see combo points (nothing in `RestrictedEnvironment.lua`, build 71619), so the key could only wait a fixed time. Simulated with energy and combo points (December 2026, 2 minutes, a press every 0.31 sec): level 60 Combat waiting 12 seconds spends 6.2 points on other finishers instead of 4.5, but Slice and Dice is up 81% instead of 88%; more steps for it in the loop turn that around. A trade, not a gain. The helper does see combo points, so its timer uses them (`ns.FinisherDuration`, `ns.PointsSpent` in `Tracker.lua`).
- Not solved: casters' DoT steps get few chances between long casts (Corruption at 60 Affliction hardly ever), with or without this.
- When nothing on the `[priority]` list applies, the helper shows the next attack dimmed (`idle` in `ns.HelperQueue`), without a glow, never a buff line.
- In a fight the game hides your buffs, so the answer comes from `Tactara/Tracker.lua`: a countdown from your cast, or from what the game showed before the fight (`ns.ScanBuffs`, `ns.NoteAuraUp`). "Not there" only counts out of a fight (`ns.AuraGone`, `ns.InFight`), and an aspect or aura Tactara knows nothing about is "can't tell", never "missing": a suggestion like that would never go away. `/tac probe reminders` shows what each check answers and why.
- Keep stuns and crowd control commented out (`# /cast ...`) unless the guide treats them as part of the normal rotation.

## 3. Test

```
python3 tests/runlua.py tests/syntax.lua Tactara
python3 tests/taint_scan.py Tactara --check
python3 tests/runlua.py tests/compile_test.lua Tactara
python3 tests/runlua.py tests/smoke_test.lua Tactara
python3 tests/runlua.py tests/helper_test.lua Tactara
python3 tests/runlua.py tests/level_coverage.lua Tactara   # every rotation, levels 1-60: key, AoE key and helper never empty
python3 tests/runlua.py tests/builder_doc_test.lua Tactara
python3 tests/runlua.py tests/builder_test.lua Tactara forever plain
python3 tests/runlua.py tests/builder_test.lua Tactara forever book
python3 tests/qa_sweep.py
```

(or `lua5.4 tests/<file>.lua Tactara`). All must pass.

`tests/qa_sweep.py` is the QA sweep: for each class it loads Tactara in a fresh stand-in game that follows WoW Forever's rules (your health, power and the target's health always hidden; the target's name, ID, creature type, auras, cooldowns, range and casts hidden at random), then runs every built-in rotation at every 5 levels through random fights: in and out of combat, health from full to near death, 0 to 8 enemies, casts that can and can't be interrupted, cooldowns and Rage/Mana short, mounted, every helper mode. It presses the key, casts what's suggested, and checks that nothing raises a Lua error and that the helper never shows a spell you don't have, a defensive out of combat or at full health, an interrupt on a cast that can't be interrupted, or a health icon Tactara read itself. The fights are random but repeatable: `python3 tests/qa_sweep.py <seed> <fights per level>` (default seed 1, 40 fights). One class: `python3 tests/runlua.py tests/qa_sweep.lua Tactara HUNTER 1 40`. When the game turns out to hide something new, add it to the stand-in at the top of `tests/qa_sweep.lua`. If a test fails because it hard-codes the old rotation, update the test, and say so in the pull request.

## 4. Version, changelog, pull request

- Bump the patch version in **both** `Tactara/Tactara.toc` (`## Version:`) and `Tactara/Core.lua` (`ns.VERSION`). The syntax test checks they match.
- Add a `## x.y.z` section at the top of `CHANGELOG.md`, written for players: what changed in plain words. Then run `python3 tests/make_whats_new.py`: it copies the newest sections into `Tactara/WhatsNew.lua` for the in-game "what's new" window, and the tests fail until you do.
- Open a pull request titled `Rotation update YYYY-MM-DD` on a new branch. In the body, for each change: what changed, why, and the source link.
- If nothing needs changing, don't open a pull request. Just report that the rotations are current.

Merging the pull request publishes the release automatically (see `.github/workflows/release.yml`).

## The rotation window

The `/tac` window has two views of one rotation: the text (`Editor.lua`) and the builder (`Builder.lua`). The text is the only thing stored. `RotationDoc.lua` edits it line by line with the parser's own rules, so comments, checks and sections the builder doesn't show stay as written; `tests/builder_doc_test.lua` runs thousands of random edits against a plain list and the parser.

It has two looks: the plain one, and an open book (`Book.lua`) made of the game's own spellbook art, named by atlas and never copied into the addon. `Editor.lua` and `Builder.lua` make the same widgets for both; `Book.lua` places and inks them. The talent planner (`TalentPlanner.lua`) has two looks too: the plain one, and the game's talent window (`TalentPanel.lua`, from Blizzard_ClassTalentsFrame's Camelot files). Its background is the class's painting from the game or a landscape for the player's faction, `Media/TalentAlliance.blp` or `Media/TalentHorde.blp`: generated images the project owner supplied, cropped to 1024 by 512 (BLP2, DXT1, no mipmaps) and darkened in the game. The crests drawn in them were taken out; the addon shows the game's own there, by atlas (`LANDS` in `TalentPanel.lua` says where). `ns.Book.SetLook` switches both on the spot (the button in the windows, Settings, `/tac window`): each look has its own frames under its own names, made once and kept in `kits`, and what's being edited is shared. The rotation window and the planner are two frames that take each other's place on the screen (`Book.TakePlace`), so the tabs feel like one window. Measurements come from Blizzard_PlayerSpells in the UI source and a screenshot of the game's spellbook.

`tests/builder_test.lua Tactara forever plain|book` plays the window as every class (clicks, drags, both looks, overlaps); a fourth argument writes the layout to a file. `tests/builder_forever.lua` also opens the planner on every class's real trees (`tests/talent_fixtures`, through `tests/talent_api.lua`). The window's files are shared with the retail line, so change them in both.

## When WoW Forever patches

If the game's interface version changes, update `## Interface:` in `Tactara/Tactara.toc`. The number comes from `/dump select(4, GetBuildInfo())` in game, or from patch notes and other Forever addons. Then bump the version, as in step 4.

## Values the game hides

In some fights (dungeons especially) WoW Forever hides values from addons: your target's name and ID, auras, cooldowns, range and more. A hidden value doesn't always cause an error when used: joining it into text just gives more hidden text. Using it as a table key, comparing it, or putting it into `table.concat` is a Lua error. So check with `ns.IsSecret(v)` (Core.lua) before using a game value as a key, in a comparison or in chat text, and treat a hidden value as "can't tell". Don't rely on an error to tell you it's hidden. `ns.Print` already shows hidden values as "(hidden)". Tests copy the game's rule with an `issecretvalue` stub and a timer table that refuses hidden keys (see `tests/helper_test.lua`).

Your own current health is always hidden on Forever (0.19.3 probe: `UnitHealth`, `UnitHealthMissing`, `UnitHealthPercent` and the player frame's bar all hidden, only the max readable). The game can still show an icon by it: `ns.LiveGate` turns a hidden `@health` check into a gate, `ns.ApplyHealthGate` builds a step curve (`C_CurveUtil.CreateCurve`, health given as 0-1) and sets the icon's alpha to `UnitHealthPercent("player", true, curve)`, and the display stacks one icon per gated line (first on top). Tactara never reads the result, so gated icons get no bar glow and no sound. If a WoW Forever patch makes health readable again, `@health` works directly and the gates step aside. `/tac probe health` re-checks all of this in game (two test squares; the 0-1 one should vanish above 90%). Run it after each WoW Forever update.

## Taint

Blizzard's own code fails with "attempted to index a table that cannot be accessed while tainted (execution tainted by 'Tactara')" when it reads a value Tactara's code wrote, then reaches a table the game locks against addons (enemy aura lists on nameplates, for example). Every value Tactara writes into a global or a Blizzard table is tainted, and so is anything Blizzard code stores while Tactara's code is running it.

- `python3 tests/taint_scan.py Tactara` lists every global Tactara writes, every write into a Blizzard table, and every Blizzard function it calls. With `--check` (run by CI) it fails on any leaked global: always declare names `local`.
- Keep writes into Blizzard tables to the usual ones: its own `StaticPopupDialogs.TACTARA_*` entries, `UISpecialFrames`, the slash command and key binding labels.
- **A skill that can't go off ends the press.** Lines behind it aren't tried, even when they're ready. Recorded with `/tac probe key` on December 18, 2026 (client 1.60.1 build 71542, Rogue): 37 presses in a row tried only Ghostly Strike, on cooldown, with Shank and Sinister Strike ready behind it; on the normal key, Eviscerate without combo points and Shank on cooldown each stopped a ready Sinister Strike. The exception seen so far is Premeditation: it failed and Garrote behind it was still tried. Premeditation doesn't use the global cooldown, which is probably why, but that's one skill, so check others before relying on it. After a `/cast` that goes off, or is queued in the last 0.4 seconds of the global cooldown, the next line is still tried. So indented fallback lines don't rescue a press whose first skill isn't ready; the next press just goes on to the next step (in the recorded fight that cost well under a second). A "hold until cast" key for Rogues, built on `/castsequence`, was tried in 0.21.0 test builds and taken out at the owner's request: it worked, but the gain was too small to notice. It's in the git history (commit 8d2e28a) if it's ever wanted.
- **Skills off the global cooldown are the exception to that rule,** wherever they stand: they're still tried behind a skill that failed, and one that fails doesn't stop the skills behind it. Recorded December 29, 2026 (build 71619): a level 33 Rogue, only skills on the global cooldown, 22 of 22 presses ended at the first one that wasn't ready; a level 17 Paladin, 35 of 38 went on, every one of them to or from Judgement, which goes off 0.28 sec after a Seal. Premeditation (above) is the same case.
- In game, `/tac probe key` records one fight: every press of the rotation key, how its skills looked just before, and what the game tried, cast or refused. Ask for this when the key "stalls" or "skips", before changing anything.
- In game, `/tac probe taint` walks the game's tables (all globals three levels deep, and the nameplate, CVar cache, Settings and tooltip tables in depth, first) and lists every value Tactara tainted; other addons are counted with a few examples each, so a big addon can't crowd Tactara's out. It also counts the keys the game won't let it check, by kind. It has to run before a /reload, which clears taint; it saves its report in `TactaraDB.taintCheck`. WoW's own log adds where each value was tainted: `/console taintLog 2`, restart, reproduce, then `Logs/taint.log`.
- Blizzard's UI source for WoW Forever is the `forever` branch of github.com/Gethe/wow-ui-source; line numbers in an error's stack match it.

## CurseForge uploads

Each new release is also uploaded to CurseForge (project 1795307, set by `## X-Curse-Project-ID` in `Tactara/Tactara.toc`) by `.github/scripts/curseforge_upload.py`, tagged with the WoW Forever game version that matches `## Interface` (16001 = 1.60.1). The release notes, on GitHub and CurseForge, are the CHANGELOG sections of every version since the last release, so a version that only had a test build (merged into testing, but not released on its own) still shows up. It needs the `CF_API_KEY` repository secret; without it the upload is skipped with a notice. To test the token without uploading, run the Release workflow by hand (Actions > Release > Run workflow) with **CurseForge: check**. If an upload fails, fix the cause and run it with **upload**.

## Look

Tactara's menus, windows, buttons and settings page are the game's own templates on purpose: they fit the rest of the UI, UI packs restyle them, and client patches keep them working. Its own look is only on the helper popup and the key bar, plus the logo in window titles, and lives in `Tactara/Style.lua`: the accent color (the logo's cyan, `#4fc3f7`, also the chat prefix and the "next" glow), the icon frames, and the Standard / Minimal display look. Change the accent there, not in each file.

## Games in other languages

Rotations and builds use English names; `Tactara/SpellIDs.lua` has the spell ID for each, and on other languages Tactara asks the game for the name in that language (`Tactara/Locale.lua`). `SpellIDs.lua` is made by `python3 tests/make_spell_ids.py` from `tests/spell_ids/icy_veins.json` (the spell links on the Icy Veins WoW Forever class guides; `_extra` for IDs found by hand in their spell database) and the talent IDs in `tests/talent_fixtures/`. When a rotation uses a spell that has no ID, the tests say which: add it to the JSON and run the script. When `/tac probe locale` on a live game says an ID is named differently or unknown, fix it in `OVERRIDE` / `DROP` at the top of the script (they win over the JSON, so refreshing the JSON from the pages doesn't undo them). `/tac probe locale` in game checks every ID against the game's own names.

## Supplies (reagents, ammo, totems)

The supply reminder's lists are in `Tactara/Reminders.lua`: `R.REAGENTS` (spell, the item ID it uses up, and for spells whose ranks use different items, each rank's spell ID and item) and `R.TOTEM_TOOLS` (the Shaman totem items). They come from the Icy Veins WoW Forever spell database (`db.icy-veins.com/wow-forever/spells/<id>` shows "Reagents:" or "Tools:"; `.../items/<id>` confirms an item ID), checked November 2026. Items go by ID, so they work in any game language. A reagent is only checked when the rotation casts its spell, unless it's marked `always` (the Ankh). If a patch adds, removes or changes a reagent, update the table and the supply tests in `tests/helper_test.lua`. `/tac probe reminders` shows what the game tells Tactara about ammo and reagents.

## Talent builds

Tactara's recommended talent builds live in `Tactara/TalentBuilds/<Class>.lua`, one `ns.RegisterTalentBuild` per spec, as a point-by-point order from level 10. Check them with the Forever guides when you check rotations. Players following one of these builds are asked before an update applies to them (they keep their version until they choose), so change a build only when the guides really changed, and **never rename a built-in build**: players are linked to it by name. Every build must be legal on the game's trees. The tests read the real trees in `tests/talent_fixtures/<class>.lua`, made from a `/tac probe talents` report (any level, even 1) with `python3 tests/make_talent_fixture.py report.txt`. When Blizzard changes a class's talents, get a new probe and remake its fixture.

Where the builds come from: the Icy Veins leveling guide for each spec (`icy-veins.com/wow-forever/<spec>-<class>-leveling`, checked November 2026). Each guide keeps the full level 10-60 order in its talent calculator link (`...-talent-calculator#tc-...`, also in the page as `data-talentcalculator-pointsurl`): one character per point, in order, where each character is a talent's own code, shown on the page as `data-talenturlid` next to the talent's name. Icy Veins has one Feral Druid guide, so Tactara has one Feral leveling build for Cat and Bear.

Level 60 builds (`level: 60`, named "<Class> - <Spec> (level 60)") come from the first build on each Icy Veins spec page (`icy-veins.com/wow-forever/<spec>-<class>-<role>-pve-spec-builds-talents`; for Druid, the Cat DPS and Bear Tank builds). Those calculator links keep the final 51 points but not in an order the game would take, so Tactara lists them top row first, its main tree before the others. The tests check them like the leveling builds, except that a level 60 build only needs its own tree to have the most points (some don't go 31 deep). The tests check that every build is legal on the real tree, has 51 points, matches the split on its `source:` line and puts at least 31 points in its tree. The one exception is Shaman - Enhancement: since November 13, 2026 the Icy Veins leveling build stops at 29 in Enhancement and spends the rest on Mana talents.

To re-check the builds, use the Icy Veins changelog to see which leveling and spec build pages changed. The normal web page reader gives a page's text but not its talent trees, and Icy Veins' site check turns away direct automated requests, so don't guess the points and don't try to get past the check. Ask the owner to open the changed pages in a browser and save them (Ctrl+S, "Web Page, HTML only"), then run `python3 -I tests/read_icy_veins_page.py page.htm ...`: it lists every build on each page, the order the points were taken in, and how Tactara's builds differ. Don't add the saved pages to the repo. A changed leveling build replaces the order in `Tactara/TalentBuilds/<Class>.lua` under the same name: players following the old version are asked before anything switches.

