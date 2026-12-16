<!-- Version: 1.1.0 -->

# AGENTS.md

## Project overview

Surviving Mars: Relaunched mods (repo `toverux/WhenBuilt`, checked out as `Preconfigurer`), one folder each under `mods/`, sharing the tooling at the root. The one mod is When Built (`mods/when-built/`, id `WhenBuilt`): set a construction site's building settings (priority, shifts, ranges, ...) before it is built; optionally notify when it completes.
Its "When Built" section in the site's infopanel edits `site.copy_params`, which the game applies on completion (`ConstructionSite:Complete`); ADR 0003 says why.

## Standing goals

Bars every change is held to, in a review as much as in the work:

- **Exemplary UI/UX**: the When Built section reads as part of the game's infopanel: its rows look, hint and broadcast as the building's own do, gamepad included, and nothing is for the player to learn. A change is verified by driving the running game and looking at `game.sh shot`.
- **Exemplary robustness**: game updates and other mods change what the mod relies on. A break disables only the setting it hits, with one log line, a hook falls back to the game's own result, and the rest keeps working.
- **Exemplary code shape**: the code reads as if built for each change from the start. What is in the way is rewritten or removed, never wrapped; a compatibility path stays only where a released save obliges it.
- **Pinned assumptions**: a game behaviour the mod relies on, which an update could change with no error, gets a check that fails when it does and says what to change, as When Built's `checks/buttons.ts` does for button actions.

## Tech stack

- [mise-en-place](https://mise.jdx.dev): the repo's tools and tasks.
- Lua 5.3, the game's, in the mod sandbox, formatted by StyLua; bun for the `*.ts` tools; Python 3 for the art scripts.

## Repository structure

- `mods/<mod>/`: one mod, its folder name the `<mod>` every tool takes. `manifest.json`: its string-id block (`stringBlock`, nine digits under the repo's `594802`). `mod/`: its payload, linked as `Mods/<ModId>` and uploaded; its `metadata.lua` gives the id and title the tools read, and lists its code files in load order. `smoke/`: its in-game test, `sequence.sh` the steps `game.sh smoke` runs. `checks/*.ts`: its own `mise check` checks. `art/`: the scripts behind every image in `mod/Images/`; read its `AGENTS.md` before changing one. `store/`: the store page texts; edit them, not their copy in `mod/metadata.lua`. `README.md`.
- `mods/when-built/`: When Built, its code files sharing the `WhenBuilt` table; the bare paths of the Glossary, Guidelines and strings rules start from this folder. `smoke/place.lua`: per setting family, the `copy_params` the panel writes and the fields expected on the building and on a copy. `defaults.lua`: an untouched site's View matches the building it becomes, per template. `broadcast.lua`: Ctrl+click. `freight.lua`: freight lines, whose settings live on the line that becomes the station. `faults.lua`: the error paths. `health.lua`: fails on a disabled setting or a recorded failure. `AGENTS.md`: its steps after a game update. `.claude/skills/`: `/wb-save-safety`.
- `dev/DevBridge/`: dev-only mod `SmrDevBridge` running the Lua `tools/sm.ts` sends, with developer mode on (`Platform.cheats`: dev menu, console), and the dev-only building templates smoke places (`DevDepot.lua`). Never publish it.
- `dev/fixture.lua`: the new game `game.sh fixture` starts.
- `dev/release.lua`: the bridge side of `/smr-release <mod>`, uploading through the game's Mod Editor.
- `dev/play.lua`: the play harness (`SmrPlay`): game time with no popup pause or disaster, scene helpers, a watch streaming state changes to the log; `game.sh smoke` runs under it, and `/smr-play` drives it.
- `art/`: `fpk.py` unpacks the game's `.fpk` packs; `unpack.sh` unpacks the fonts and UI icons the mods' art scripts read into `art/work/game/`.
- `tools/`: the shared tools, each taking a `<mod>` (`mods.ts` reads a mod's facts).
- `lib/`: the shared library's source, which every mod ships a copy of (Guidelines, "The shared library").
- `docs/adr/`, `docs/solutions/`: decisions and learnings; search them before diagnosing or re-deciding. `docs/agents/cantrips-loop.md`: where the cantrips skills keep specs and tickets.

Outside the repo:

- Game: `~/.local/share/Steam/steamapps/common/Project Spark/` (appid 3215050, Proton). Its Lua source, the API reference: `<game>/ModTools/Src/`; modding docs: `<game>/ModTools/Docs/*.md.html`.
- `~/Documents/Dev/smr-source`: the game's Lua, one commit per game version: diff two to see what an update changed.
- `%AppData%`: `~/.local/share/Steam/steamapps/compatdata/3215050/pfx/drive_c/users/steamuser/AppData/Roaming/Surviving Mars Relaunched/`: `Mods/` (this repo's mods symlinked), `logs/`.

## Commands

A `[mod]` argument names one mod's folder; with none, the command acts on every mod. A command needing one mod, given none, exits listing them.

- `mise check [mod]`: read-only, no game: the language tables and string ids (`tools/strings.ts`: an id of the repo's prefix outside the mod's block fails), Lua format and syntax, the store texts' copy in `mod/metadata.lua`, the library copies (`tools/lib.ts`: a copy differing from `lib/`, a code list not opening with them, a `Lib*.lua` with no source in `lib/`; and `strings.ts`: a `T` string in one), and each mod's `checks/*.ts`. When Built's: `buttons.ts` (fails on a game button action neither a `SETTINGS` toggle nor in `checks/buttons.txt`) and `pins.ts` (fails on a game rule the rows or Ctrl+click mirror that the game's source no longer holds; to see one fail, edit its rule in a copy of `ModTools/Src` under a fake `HOME`). `mise fix [mod]` copies the store texts, formats the Lua, and copies the library.
- `bun tools/sm.ts '<lua>'` (or `-f file.lua`, `-` for stdin): evaluates Lua in the running game; statements need `return`. Exit 1 on a Lua error or no reply.
- `tools/game.sh`: `start`, `stop` (kills it), `restart`, `wait` (for the bridge), `load [save]`, `save [name]` (overwrites; both default to `SmrTest`), `reload <mod>` (re-runs its `mod/` in place, reopens the infopanel), `fixture` (new game, fixed seed, a dome: what smoke needs), `smoke [mod]` (each mod's `smoke/sequence.sh` under one play harness, its lines under its name), `verify [mod]` (`mise check`, cold restart, the links and no store copy of a repo mod enabled in the game (it loads beside the link, and smoke alone misses it: disable it from the bridge with `SetModEnabled(d, false)`, never unsubscribe), fixture, smoke, a log free of every mod's errors), `link [mod [payload]]` (links `Mods/<ModId>` to each mod's payload, or to a worktree's `payload`, and `Mods/DevBridge` to the bridge; leaves anything not a link alone), `errors`, `dismiss` (closes popups that pause the game), `log [regex]`, `watch file.lua` (runs a file starting `SmrPlay.Watch`, prints its lines until it ends: run it under Monitor), `shot [name] [panel]` (prints a JPEG's path; `panel` crops the infopanel).
- `mise images:optimize`: every mod's PNGs, after an art script rewrites an image.

Run `mise fix` and `game.sh smoke` after a change, `game.sh verify` before a commit.
A commit message is a Conventional Commit, scoped by what it touches, scopeless when it spans several: `core` (View, hooks, guards, logging), `rows`, `settings`, `broadcast`, `notify`, `i18n`, `art`, `store`, `smoke`, `bridge`, `tools`, `agents` (agent files, skills, loop config). A README, ADR or solution change is a scopeless `docs:`.
After a game update: `/smr-game-update`, which only the user can run: ask for it.
A release (upload to the stores): `/smr-release <mod>`, which only the user can run.

## Glossary

- **Site**: a construction site; its settings live in `site.copy_params`.
- **Setting**: a `SETTINGS` entry (`mods/when-built/mod/Code/Settings.lua`): a building field, the buildings that have it, its row, how it reaches the building.
- **View**: the read-only stand-in for the future building every panel value is read through: site settings, then template, then class, with modifiers.
- **Broadcast**: Ctrl+click, setting a value on every site of the same building.
- **Bridge**: DevBridge with `tools/sm.ts`.

## Guidelines

The dev loop:

- Drive the game through `game.sh` and `sm.ts`. Computer use is for input the bridge cannot produce (UI clicks, keys): stop and ask for it.
- `XCreateRolloverWindow(row, gamepad, true)` then `game.sh shot` shows a row's hint for mouse or gamepad, with no real input; a gamepad one keeps the UI in gamepad style until a restart, so take it last.
- `stop` loses unsaved state: use it at the main menu or on a throwaway save. It, `restart` and `verify` kill the game every session on this repo shares: with another session at work, ask the user first.
- Close the game with `game.sh stop` once your work no longer needs it, under the rule above.
- A new local mod is discovered only at startup. From the bridge, with `d = g_ModManager:GetAllModData(id)[1]`: `g_ModManager:SubscribeMod(d)`, `g_ModManager.active_playset:SetModEnabled(d, true)`, then `g_ModManager:AsyncApplyPlayset()` in a real-time thread, which loads it live.
- Test saves are throwaway; use cheats (`PlaceConstructionSite`, `site:Complete(true)`, unlocks). Delete what a test builds before `game.sh save`, a deleted hub's drones too (`OrphanDrone` label): hundreds of them stall the game for minutes whenever buildings complete.
- A bridge call running a UI action (an item dialog's `action`) can hang the reply: run it in `CreateRealTimeThread`, read the result in a second call.
- A Lua error in the mod raises a popup that pauses the game: `game.sh dismiss`. Reloading DevBridge kills it: restart instead. The bridge has no `MapForEach`: iterate `UICity.labels`.
- The game log is buffered: a `print` lands after `FlushLogFile()`.
- `dxvk.conf` beside `Mars.exe` caps the game at 15 fps to keep the laptop cool; write it again after a Steam validate.

The code:

- A new setting is a `SETTINGS` entry, its row (`Rows.lua`) and a `smoke/place.lua` case.
- Reuse before copying: take a row's values, looks, conditions and texts from the building's getters, its control (`Lua/XDef/`) or its class methods run on the View, and apply through the setter its UI calls: a subclass or DLC overrides what a copy misses (`FungalFarmBase`'s crop texts). Copy only what is out of reach: an `Init`/`GameInit` value (a `SETTINGS` `initial`), code inline in a section or file-local, a method with side effects or reading state a site lacks.
- Check a rule against what else moves its value: laws (`ActiveLaws`, and a `LawDef` `OnStart`, which reaches built buildings, never sites), a DLC overriding the method or adding a state (alan's Robots shifts), settings sharing its fields, and a disabled setting's key a copied site still carries (the View returns it). Call a method only under the setting naming it. Give each interaction a `smoke/` case, one for a fallback path also checking the condition that sends it there; pin a copied rule in `checks/pins.ts`.
- A game update renaming what a setting uses is expected: `Validate` disables that setting with one log line. Name every method an entry calls on the building in its `get`, `set`, `toggle`, `shows` or `needs`, and a game global it reads in its `check`, so validation sees it: only the globals its rows reach for the class it matches, none the whole mod reads (`Resources`).
- Run mod code the game calls under `M.Guard`, and return the game's own result from every hook; a hook answering in the game's place (the site's range preview) falls back to it.
- Never use `CurrentModPath`: it breaks on Steam and Paradox installs.
- The sandbox (`ModEnvBlacklist`, `CommonLua/Modding/Mod.lua`) has no `io`, `load`, `dofile`, sockets or async file I/O; the bridge runs in it too. It reads a file the shell drops in `%AppData%` at `AppData/...`; `UIL.MeasureImage` caches a hit, so it cannot tell a file was deleted. Assigning a game global, `rawset` included, leaves it in place: no case can fake a renamed one, though a class field can be (`rawset` it to nil, then a metatable whose `__index` raises on it). The game's `#nil` is 0, not an error. `assert` is only a statement: `local x = assert(...)` fails to compile ("unexpected symbol"), so check with `if not x then`.
- Indent with 2 spaces, lines within 100 columns (`.editorconfig`): StyLua lays out the Lua code, comments and the other languages are wrapped by hand. A `T` call's string stays whole on one line: `tools/strings.ts` reads it.

The shared library (`lib/Lib*.lua`), the machinery every mod starts from:

- Edit `lib/`, never a copy: `mise fix` copies it into each mod's `mod/Code/`, listed first in its `metadata.lua` and `items.lua`, and the copies are committed so each mod ships standalone. The `Lib` prefix in `mod/Code/` is the library's: never name a mod's own file with it.
- It holds what any mod needs and nothing of one mod: no `T` string (a string id would be one mod's in every other's), no mod's concept.
- It creates the mod's one global, its namespace, the table named `CurrentModId` (`WhenBuilt`); every other file reads it (`local M = WhenBuilt`) and defines no other global. A global created outside startup asserts, so a new mod's first load is a restart.
- It gives the namespace: `Log` (lines start with the mod's title and a colon), `Guard` and `Guarded`, the health records (`disabled`, `hook_problems`, `failures`), `Banner` (the load banner, logging `disabled`), `Hook` and `AddMethod`.
- `Hook` and `AddMethod` write each key on a game class as the mod's id plus the name given, and return it, so two mods' copies never share one. That key is what a released mod leaves on the class: keep a released name.
- `Hook` wraps a class method once and survives both load orders: at startup mods run before classes are built (the built class is a new table; combined methods like `Init` are its own), a reload after. The wrapper calls the `hook` it is given, which reaches the hook through the class global. A wrapper a reload adds, or a renamed hook, reaches subclasses only after a restart.
- `AddMethod` leaves a method the game or another mod already defines, as a hook problem: name an added method so no other mod would.
- A missing hook target is a hook problem, in `disabled` and the banner, never an error.

The strings:

- Text the mod shows is a `T`; `Untranslated` only for values.
- A row shows the game's own text wherever the building's control has some: its title, rollover, status line, empty-slot text, tags filled from the View. Find it in the control's section under `<game>/ModTools/Src/` (`Lua/XDef/`).
- Read game text from the game where it is data: a section class's `Title` or `RolloverText`, the class's text getter run on the View. Text the game builds inline is `T(id)`, the game's id with no English, and a short comment naming it: the game shows its own wording by id, in the player's language. `WithTags(text, view)` (`Rows.lua`) fills a game text's tags from the View, as the building's getters and fields would; `T{id, tag = value}` or WithTags' params are only for a tag the mod computes.
- A mod string is `T(id, "English")`, taking the next id of the mod's block after the highest in its `mod/Code/` (When Built: `594802000xxx`), and only for what the game has no words for: the mod's own concepts (When Built, Notify, Ctrl+click on sites, its failures). It says what the mod does and leaves every game mechanic to the game's text.
- English is simple, fluent, active, in the game's words for its concepts: a row name or button title in Title Case, a hint line an imperative after its click tag (`<left_click> Toggle`). No semicolons. A thing keeps one name everywhere; a description stays true at every value. A number joins its unit with U+00A0.
- A `T` string added, reworded or removed reaches every table of the mod's `mod/Localization/` in the same change, through `/smr-translate <mod>`, which only the user can run: ask for it.

## Save safety

What the mod writes into a save stays harmless without the mod and readable by every later release.

- Without the mod, a save loads after the game's missing-mod warning; sites complete with what the game copies itself (When Built's README, "Removing the mod"), and the mod's keys drop.
- A `copy_params` key keeps its name and value shape across releases; a release reads every shape an earlier one wrote.
- A change to what the mod writes is done when the game has shown a save written with the mod loading without it, and one from the previous release loading in the new code: When Built's `/wb-save-safety`.

## Boundaries

Never commit secrets, or edit a generated file by hand (a mod's `mod/Localization/*.csv` outside its Translation column).

Ask first before:

- Uploading the mod (Steam Workshop, Paradox Mods): every player sees the page.
- Changing a released `copy_params` key's name or value shape.
