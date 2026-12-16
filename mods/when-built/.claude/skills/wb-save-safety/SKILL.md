---
name: wb-save-safety
description: Run the root AGENTS.md's two save-safety loads in the game: a save written with the mod loaded without it, and a save from the previous release loaded in the new code. Use before calling done a change to what the mod writes into a save (a copy_params key, its value shape).
---

# Save-safety loads

Both loads restart the game, so they take the game every session on this repo shares: with another session at work, ask the user first (the root `AGENTS.md`).
Keep the scratch scripts in `/tmp`; placement traps are in [`docs/solutions/test-placements-from-the-bridge.md`](../../../../../docs/solutions/test-placements-from-the-bridge.md).

## 1. Stage

A staged save holds sites placed unbuilt, each with the `copy_params` its `mods/when-built/smoke/place.lua` case writes, at positions a later script finds them by.
Write two scripts from a `place.lua` case table: one places the sites, the other completes them, puts them in the global `WhenBuiltSmoke` as `place.lua` does, and reports each building's fields.
Skip cases with an `after`: it acts on a built building.

## 2. The previous release's save

1. `git worktree add /tmp/<dir> <previous release tag>`, and point the `Mods/WhenBuilt` link at its payload: `tools/game.sh link when-built /tmp/<dir>/<payload>`, the payload being `mod/` in a release made before the move to `mods/`, `mods/when-built/mod/` after.
2. `game.sh stop`, `start`, `wait`, `fixture`; confirm `ModsLoaded` holds the release's code, then stage from the tag's `place.lua` cases, placing `SmrDevDepot` where one names `WhenBuiltDevDepot` (the bridge's depot before its rename), and `game.sh save <name>`.
3. Point the link back at the repo's payload (`tools/game.sh link`), restart, `game.sh load` the save.
4. Load the play harness (`bun tools/sm.ts -f dev/play.lua`), call `SmrPlay.Begin("pause")`, complete the sites, then run `mods/when-built/smoke/check.lua` twice: it checks the buildings, then their copies. Done when both PASS and `game.sh errors` is empty.

## 3. A save loaded without the mod

1. `game.sh fixture`, stage from the current `place.lua` cases, `game.sh save <name>`.
2. Disable the mod from the bridge: `d = g_ModManager:GetAllModData("WhenBuilt")[1]`, `g_ModManager.active_playset:SetModEnabled(d, false)`, then `g_ModManager:AsyncApplyPlayset()` in a real-time thread. The playset persists once that call returns: wait for it, then restart.
3. `game.sh load` times out on this save, as `LoadGame` waits on the missing-mod question: run `LoadGame` in a real-time thread that prints a marker instead.
4. The question is a `PopupNotification` in `GetLoadingScreenDialog()`: `game.sh shot` it, then its `Close(1)` picks Load anyway. Wait for the marker.
5. Complete the sites. Done when every site completes, each building holds only what `ApplyCopyParams` copies and none of the mod's own keys took effect, and `game.sh errors` is empty.

## 4. Restore

Enable the mod the same way, restart, `git worktree remove --force /tmp/<dir>`, and record both outcomes where the work is tracked.
