# When Built

A Surviving Mars: Relaunched mod (id `WhenBuilt`; the repo keeps its old name, Preconfigurer): set a construction site's building settings (priority, shifts, ranges, ...) before it is built, applied on completion; optionally notify when it completes.

## Layout

- `mod/`: the mod itself (symlinked as `Mods/WhenBuilt`). It adds a "When Built" section to the construction site infopanel whose rows edit `site.copy_params`, which the game applies to the building on completion (`ConstructionSite:Complete`).
- `dev/DevBridge/`: dev-only mod running Lua sent by `tools/sm.ts`, and turning on developer mode (`Platform.cheats`: dev menu with Cheats, Editors, Map; console). Never publish it.
- `tools/sm.ts`: evaluates Lua in the running game. `bun tools/sm.ts '<lua>'`, `-f file.lua`, or `-` for stdin. An expression returns its value; statements need `return`. Exit 1 on a Lua error or no reply.
- `tools/game.sh`: `start`, `stop` (kills the process), `restart`, `wait` (until the bridge answers), `load [save]` (default `Test.savegame.sav`), `save [name]` (overwrites, default `PreconfigTest`), `reload` (re-runs `mod/` code in place and reopens the infopanel), `fixture` (new game on a fixed seed, with a dome: what smoke needs), `smoke`, `verify` (cold restart, fixture, smoke, and a game log free of mod errors: run it after a game update), `errors` (the log's mod errors), `dismiss` (closes popups that pause the game), `log [pattern]` (extended regex), `shot [name] [panel]` (1280x720 JPEG, or with `panel` a crop of the infopanel column; prints its path).
- `art/`: the scripts that make every image in `mod/Images/` (icons, row glyphs, store preview and screenshots); read its `AGENTS.md` before changing an image.
- `dev/smoke/`: the in-game test `game.sh smoke` runs; exit 1 on a failure. Each setting family has a case in `place.lua`: the `copy_params` the panel writes and the building fields expected after completion, checked on the building and on a copy of it. `defaults.lua` checks, setting by setting, that the View of an untouched site matches the building it completes into, for every template a setting more specific than `Building` has. `freight.lua` covers freight station lines, which merge into one station: settings live on the line that becomes it. `faults.lua` breaks settings at run time to check the error paths; `health.lua` fails on any disabled setting or recorded failure. `tools/buttons.ts` (in `verify`, no game needed) fails on an infopanel button action of the game that is neither a `SETTINGS` toggle nor in `dev/smoke/buttons.txt` with its reason.

## Paths

- Game: `~/.local/share/Steam/steamapps/common/Project Spark/` (appid 3215050, under Proton).
- Game Lua source, the API reference: `<game>/ModTools/Src/` (`Lua/`, `CommonLua/`, `DLC/`). Modding docs: `<game>/ModTools/Docs/*.md.html`.
- `%AppData%`: `~/.local/share/Steam/steamapps/compatdata/3215050/pfx/drive_c/users/steamuser/AppData/Roaming/Surviving Mars Relaunched/`. Local mods load from its `Mods/`, where each mod of this repo is a symlink; logs in `logs/`.

## Dev loop

- Drive the game through `tools/game.sh` and `tools/sm.ts`: state, selection, saves, screenshots. Computer use is for input the bridge cannot produce (clicks on UI, keys); stop and ask for it rather than work around it.
- `stop` loses unsaved state; it suits the main menu or a throwaway test save.
- A new local mod is discovered only at startup. Enable it from the bridge, which also loads it live: `g_ModManager:SubscribeMod(d)`, `g_ModManager.active_playset:SetModEnabled(d, true)` with `d = g_ModManager:GetAllModData(id)[1]`, then `g_ModManager:AsyncApplyPlayset()` in a real-time thread.
- Test saves are throwaway; use cheats freely (`PlaceConstructionSite`, `site:Complete(true)`, unlocks). Delete what a test builds before `game.sh save`, drones of a deleted hub too (`OrphanDrone` label): a save carrying hundreds of them stalls the game for minutes whenever many buildings complete. Smoke cleans up after itself.
- Run `game.sh smoke` after a change, and `game.sh verify` before a commit; add a case to `dev/smoke/place.lua` for a new setting.
- Errors: a game update renaming what a setting uses is expected, so `Validate` disables that setting with one log line; name every method an entry calls on the building in its `get`, `set`, `toggle` or `needs` so validation sees it. Run mod code the game calls under `M.Guard` (one log line per context, `procall` for the first), and return the game's own result from every hook. The mod's log lines start `When Built:` in the game log.
- Text the mod shows is `T(id, "English")`, a new string taking the next id after the highest `5948020000xx` in `mod/Code/`; `Untranslated` only for values.
- Translations: `bun tools/strings.ts <Language>` (a language the game ships: `French`, `Schinese`, ...) creates or refreshes `mod/Localization/<Language>.csv` from the code and registers it in `metadata.lua` and `items.lua`; fill its Translation column, keeping every `<tag>` intact. `--check` (in `verify`) fails on a stale or incomplete language file. The game reads a new table only after a restart.
- A new setting is an entry in `SETTINGS` (`mod/Code/Settings.lua`) plus its row (`Rows.lua`). Read values through the View and run the building class's own methods on it; apply through the setter the building's own UI calls. Copying game logic is the last resort, for values the building sets in `Init`/`GameInit` (a `SETTINGS` `initial`).
- Mod code that wraps a class method must survive both load orders: at startup mods run before classes are built (the built class is a new table, and combined methods like `Init` are the class's own method), while a reload runs after. Wrap once, and reach mutable hooks through the class global. A wrapper first added by a reload reaches subclasses only after a restart.
- A bridge call that runs a UI action (an item dialog's `action`) can hang the reply; run it in `CreateRealTimeThread` and read the result in a second call.
- The game log is buffered: a mod's `print` lands only after `FlushLogFile()`.

## Constraints

- Never use `CurrentModPath`: it works for a local mod only, and breaks on Steam and Paradox installs.
- Mod code runs in a sandbox (`ModEnvBlacklist` in `CommonLua/Modding/Mod.lua`): no `io`, `load`, `dofile`, sockets or async file I/O. The bridge's Lua runs in the same sandbox.
- `dxvk.conf` beside `Mars.exe` caps the game at 15 fps to keep the laptop cool. Keep it there; write it again after a Steam validate.
