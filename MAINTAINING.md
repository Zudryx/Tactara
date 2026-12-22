# Maintaining Tactara rotations

These are the steps the scheduled rotation review follows. A person can follow them too.

## Ground rules

- **Tactara stays an assistant.** Never add anything that casts without the player's own key press, repeats presses, changes what the key casts mid-fight on its own, or controls the game from outside (the updater only downloads files). If a guide's advice could only be followed by automating play, leave it out and say so in the pull request.
- **Don't name other rotation or one-button addons** in the addon, its guide, the changelog or pull requests, and never suggest Tactara is one of them or works with them. (Listing the action-bar addons the glow works with is fine.)
- **License headers.** Tactara is GPL-3.0 only. New Lua files start with the same two license lines as the others (`-- Copyright (C) 2026 Zudryx. ...` and `-- SPDX-License-Identifier: GPL-3.0-only`). Don't change `LICENSE`, which must stay the unmodified GPL text; the name and logo terms live in `NOTICE.md`.
- **The owner tests before anything reaches players.** Work goes on the `testing` branch. Each push there publishes a GitHub **pre-release** test build (`vX.Y.Z-test.N`): not on CurseForge, and the normal updater skips it ("Update Tactara (testing).bat" installs it). Merge `testing` into `main` only after the owner approves; that publishes the normal GitHub release and uploads to CurseForge. A test build needs a version that isn't released yet: bump the version first (pushes for an already-released version, like docs-only changes, make no test build).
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
- Keep stuns and crowd control commented out (`# /cast ...`) unless the guide treats them as part of the normal rotation.

## 3. Test

```
python3 tests/runlua.py tests/syntax.lua Tactara
python3 tests/taint_scan.py Tactara --check
python3 tests/runlua.py tests/compile_test.lua Tactara
python3 tests/runlua.py tests/smoke_test.lua Tactara
python3 tests/runlua.py tests/helper_test.lua Tactara
python3 tests/runlua.py tests/level_coverage.lua Tactara   # every rotation, levels 1-60: key, AoE key and helper never empty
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

## When WoW Forever patches

If the game's interface version changes, update `## Interface:` in `Tactara/Tactara.toc`. The number comes from `/dump select(4, GetBuildInfo())` in game, or from patch notes and other Forever addons. Then bump the version, as in step 4.

## Values the game hides

In some fights (dungeons especially) WoW Forever hides values from addons: your target's name and ID, auras, cooldowns, range and more. A hidden value doesn't always cause an error when used: joining it into text just gives more hidden text. Using it as a table key, comparing it, or putting it into `table.concat` is a Lua error. So check with `ns.IsSecret(v)` (Core.lua) before using a game value as a key, in a comparison or in chat text, and treat a hidden value as "can't tell". Don't rely on an error to tell you it's hidden. `ns.Print` already shows hidden values as "(hidden)". Tests copy the game's rule with an `issecretvalue` stub and a timer table that refuses hidden keys (see `tests/helper_test.lua`).

Your own current health is always hidden on Forever (0.19.3 probe: `UnitHealth`, `UnitHealthMissing`, `UnitHealthPercent` and the player frame's bar all hidden, only the max readable). The game can still show an icon by it: `ns.LiveGate` turns a hidden `@health` check into a gate, `ns.ApplyHealthGate` builds a step curve (`C_CurveUtil.CreateCurve`, health given as 0-1) and sets the icon's alpha to `UnitHealthPercent("player", true, curve)`, and the display stacks one icon per gated line (first on top). Tactara never reads the result, so gated icons get no bar glow and no sound. If a WoW Forever patch makes health readable again, `@health` works directly and the gates step aside. `/tac probe health` re-checks all of this in game (two test squares; the 0-1 one should vanish above 90%). Run it after each WoW Forever update.

## Two games: WoW Forever and retail

One folder of code, two downloads, built by `.github/scripts/package.py` (`python3 .github/scripts/package.py --out build`):

- **Tactara Forever** (WoW Forever): `Tactara/` as it is, without `Retail/`. Its `Tactara.toc` is the repo's, `## Interface: 16001` only. The zip keeps the name `Tactara-X.zip`: every copy of the updater installs the first `Tactara-*.zip` on a release, so the retail zip must never be called that. CurseForge gets this one, and "Update Tactara.bat" installs it.
- **Tactara** (the main game, `_retail_`): `TactaraRetail-X.zip`, installed by "Update Tactara Retail.bat" / "(testing).bat" (`Update-Tactara.ps1 -Retail`: its own `tactara-updater-retail.json`, the `_retail_` folder, and a refusal to install a download whose `## Interface:` is the other game's). The shared code, `Retail/`'s rotations and talent builds in place of WoW Forever's, and a `Tactara.toc` made from `Tactara.toc` and `Retail/Retail.toc`: the shared files keep their order, `## Field:` lines in `Retail.toc` replace that field (Interface, Title, Notes), and the data files `Retail.toc` lists go where WoW Forever's were. So a new code file goes in `Tactara.toc` only and both games get it; `Retail.toc` lists only `Rotations\` and `TalentBuilds\` files (paths from `Tactara/Retail/`), and `Retail/` holds nothing else.
- Both unpack to a folder named `Tactara` with the same SavedVariables, so nobody's settings move. Only the title in the AddOns list differs.
- The build refuses a download that loads a file it doesn't have, has the other game's Interface number, or carries the other game's data: every retail rotation and talent build needs `game: retail` (or `any`), and WoW Forever's need none (or `forever`). `tests/package_test.py` checks all of that.
- In game, `ns.GAME` is `"forever"` or `"retail"` (`ns.IS_RETAIL`), from the Interface number `GetBuildInfo` reports (`ns.INTERFACE`): 100000 and up is retail. `ns.ForThisGame` still skips the other game's built-ins, in case one download ends up in the other game.
- Retail picks a rotation by specialization: `spec:` with the specialization ID (`ns.RetailSpec()` gives the ID, name and role), before `tree:`/`detect:`/`weapon:`. WoW Forever's talent reader (three trees) and the talent planner, its reminders and learning are off on retail (`ns.Talents.RETAIL_NOTE`).
- `/tac probe spells` lists the spellbook with exact names and IDs and saves it in `TactaraDB.spellDumps`: write retail rotations from those names.
- Retail rotations live in `Tactara/Retail/Rotations/<Class>.lua`, one `ns.RegisterBuiltin` per specialization with `game: retail` and `spec: <ID>`, listed in `Retail/Retail.toc`. Spell names come from the game, never from memory: a player runs `/tac probe spells` in each specialization (spellbook plus every talent in its trees), the dump goes in `tests/retail_spells/CLASS-Spec.txt` (General tab left out), and `python3 tests/make_retail_spell_ids.py` writes `Retail/SpellIDs.lua` from all of them. That file replaces WoW Forever's `SpellIDs.lua` in the retail download, and on retail `ns.IsKnown` falls back to those IDs (`IsPlayerSpell`) for talents the spellbook doesn't show. `tests/retail_rotations.lua build/retail/Tactara` refuses any name the dumps don't have, and any `@missing`/`@nodebuff` until a `/tac probe combat` has shown the buff names; it also prints what each key and AoE button plays for the dump's character. On retail a rotation is picked by `spec:` only: a specialization without one gets none (never another specialization's), and only rotations without a `spec:` (the player's own) are left for the usual picking. Until a `/tac probe combat` shows a class's combo points, Holy Power, Chi, Arcane Charges or Soul Shards mid-fight, its key spends them on a count (builders per finisher), and spells that move you stay out of the key. An opener's first step has to reach the target: out of a fight the key repeats that step until the fight starts, so a buff on yourself or a spell at your feet there never starts it (Stormkeeper did, test 109); `tests/retail_rotations.lua` refuses those. Ground-placed spells can't be aimed at the target by a macro (`[@target]` doesn't work on them): ranged specs cast them `[@cursor]` (where the mouse points), tanks and melee `[@player]`, and spells with a targeted talent version (Earthquake, Rain of Fire) are cast plainly so that version lands on the target. Healers get their solo damage rotation, as on WoW Forever; their spells that heal a friendly target (Holy Shock, Penance) are cast `[harm,nodead]`. When both choices of a talent share a name, `/tac probe spells` writes the taken one's ID ("took Earthquake (462620)").
- `/tac probe combat 10` shows what the game lets Tactara read mid-fight on that character: power and runes, every spell's cooldown, charges, usability and proc glow (`@lit`), buffs and debuffs. Retail `[priority]` lists are written from it; the dumps are kept in `tests/retail_spells/combat/`. What retail 12.1.7 showed on Death Knights (test 99): readable are `C_Spell.IsSpellUsable` (usable / short on runes or Runic Power), `IsSpellOverlayed` (procs: Killing Machine lights Obliterate and Frostscythe), `GetRuneCooldown` (`UnitPower` for runes always says 6), a cooldown's `isActive` and `isOnGCD` (test 101: `nil` off the global cooldown, `false` for a real cooldown such as Raise Dead or Abomination Limb, so `isActive` tells real cooldowns apart) and `maxCharges`. Hidden: Runic Power, cooldown start and duration, charges left, and every aura (`GetAuraDataByIndex` errors: "Auras cannot be accessed when secret while tainted"). A charge spell counts as on cooldown until all its charges are back. `/tac probe auras` (test 103, Blood) showed buffs and debuffs only out of combat and as a fight starts, never mid-fight, so retail rotations time them from casts: `ns.APPLIED_BY` in Tracker.lua says which cast puts up which buff or debuff of another name (Marrowrend: Bone Shield), with lengths from that probe in `DEFAULT_DURATIONS`. `@missing`/`@nodebuff` names must appear in a `tests/retail_spells/combat/*-auras.txt` dump. A proc can light up a spell's replacement under its own ID (Vampiric Strike for Heart Strike): `@lit` checks every ID the spell goes by, including the ones `/tac probe combat` saw (make_retail_spell_ids.py reads those dumps too).
- Tests: build first, then `smoke_test.lua build/retail/Tactara retail` plays the retail download in the retail client, `smoke_test.lua Tactara retail` the Forever download in retail, and `syntax.lua build/retail/Tactara` checks the made TOC. The other suites are WoW Forever's and run on `Tactara`.

## Taint

Blizzard's own code fails with "attempted to index a table that cannot be accessed while tainted (execution tainted by 'Tactara')" when it reads a value Tactara's code wrote, then reaches a table the game locks against addons (enemy aura lists on nameplates, for example). Every value Tactara writes into a global or a Blizzard table is tainted, and so is anything Blizzard code stores while Tactara's code is running it.

- `python3 tests/taint_scan.py Tactara` lists every global Tactara writes, every write into a Blizzard table, and every Blizzard function it calls. With `--check` (run by CI) it fails on any leaked global: always declare names `local`.
- Keep writes into Blizzard tables to the usual ones: its own `StaticPopupDialogs.TACTARA_*` entries, `UISpecialFrames`, the slash command and key binding labels.
- **A skill that can't go off ends the press.** Lines behind it aren't tried, even when they're ready. Recorded with `/tac probe key` on December 18, 2026 (client 1.60.1 build 71542, Rogue): 37 presses in a row tried only Ghostly Strike, on cooldown, with Shank and Sinister Strike ready behind it; on the normal key, Eviscerate without combo points and Shank on cooldown each stopped a ready Sinister Strike. The exception seen so far is Premeditation: it failed and Garrote behind it was still tried. Premeditation doesn't use the global cooldown, which is probably why, but that's one skill, so check others before relying on it. After a `/cast` that goes off, or is queued in the last 0.4 seconds of the global cooldown, the next line is still tried. So indented fallback lines don't rescue a press whose first skill isn't ready; the next press just goes on to the next step (in the recorded fight that cost well under a second). A "hold until cast" key for Rogues, built on `/castsequence`, was tried in 0.21.0 test builds and taken out at the owner's request: it worked, but the gain was too small to notice. It's in the git history (commit 8d2e28a) if it's ever wanted.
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

