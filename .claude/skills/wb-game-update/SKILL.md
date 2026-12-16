---
name: wb-game-update
description: Bring the mod in line with a new game version, from the game's source diff to the vanilla logic it can stop copying.
disable-model-invocation: true
---

# After a game update

The mod hooks into the game's code and copies some of its rules; a patch can move either with no error until a player reaches it.
Go through every step, in order, and report each item as unchanged, updated, or broken with what broke.

## 1. The game's source, mirrored

With the tree of `~/Documents/Dev/smr-source` clean (a refresh stages and commits everything; its `AGENTS.md` says how it works):

```
python3 ~/Documents/Dev/smr-source/refresh.py
```

It commits the installed version where the mirror lacks it.
A line `ModTools/Src misses or differs from the packs` means the source the mod's tools read (When Built's `checks/pins.ts` and `checks/buttons.ts`, `tools/strings.ts`) lags the code the game runs: report it to the user before going on, since every check below would read stale code.

The update's diff is the one between the last two version commits (`git log --oneline` in the mirror); `git diff <previous> <new> --stat` lists its files.

## 2. The diff, against what the mod relies on

Account for every changed file of `src/`: either nothing of it reaches the mod, or each change that does is checked against the mod code it reaches. A file reaches the mod when `mods/when-built/`, `dev/` or `tools/` names a class, method, field, preset or text id it defines or changes.

- **Hooks** (`mods/when-built/mod/Code/Hooks.lua`): each wrapped method keeps its signature and its return, and the game code each hook's comment cites still behaves as the comment says: `ConstructionSite:Complete` still applies `copy_params` (ADR 0001), `BaseBuilding:GetCopyParams` still gathers them.
- **Settings** (`mods/when-built/mod/Code/Settings.lua`): `Validate` catches a renamed name, never a changed meaning. A field, getter or setter a setting names that changed its values or its effects, an `initial` whose `Init` or `GameInit` changed, a law or DLC that now moves its value.
- **Rows** (`mods/when-built/mod/Code/Rows.lua`): each section of `Lua/XDef/` a row mirrors keeps the title, rollover, conditions and looks the row reads or copies.
- **New in the game**: a building class, an infopanel section or a setting worth a row of its own goes to the roadmap through `/ca-roadmap`; a new DLC is checked like a law, against every setting whose value it moves.

A change that breaks the mod is fixed in this run; a copied rule the fix touches gets its pin in `mods/when-built/checks/pins.ts`.

## 3. The checks

```
tools/game.sh verify
```

It runs `mise check` first, which fails on a game button action, string id or pinned rule the game no longer holds, each failure naming the mod code to look at.
`verify` also fails on a setting `Validate` disabled, a recorded failure, a broken smoke case, or a mod error in the log.

## 4. Around the mod

- **Revision.** Set `lua_revision` and `saved_with_revision` in `mods/when-built/mod/metadata.lua` to the new `LuaRevision` (`src/Lua/Config/_LuaRevision.lua` in the mirror).
- **Frame cap.** `dxvk.conf` still sits beside `Mars.exe`, holding `dxgi.maxFrameRate = 15`; write it again when the update removed it.
- **Looks.** `art/unpack.sh`, then, with a site selected, `tools/game.sh shot update panel` beside the panel of `mods/when-built/mod/Images/screenshot-1.jpg`: when the interface restyled, rebuild the images as `mods/when-built/art/AGENTS.md` says.

## 5. What the update puts within reach

The mod copies a game rule only while it is out of reach (`AGENTS.md`, "Reuse before copying"); an update can bring one within reach. Go over every copy against the diff:

- each pin of `mods/when-built/checks/pins.ts`, which names its copy in the mod;
- each `SETTINGS` `initial`, and each `apply`, `gather` or `check` that repeats game code;
- each value, look, condition or text a row in `Rows.lua` builds itself where the building's control has its own, and each `T(id)` of text the game built inline.

A copy is within reach when the game now holds it as a getter, a class method or field, a template property, a section's `Title` or `RolloverText`, or a method split out where the mod can call it. Rewrite each such copy to read the game's own, remove its pin, and run step 3 again.
Report each copy as reused, or still out of reach.
