# Stub

Stub (id `SmrStub`): records each construction site that completes, through a hook on `ConstructionSite:Complete`, the method When Built also hooks.
It proves the shared tooling and library on a second mod loaded beside When Built, and is the template a new mod copies: a copy renames its folder, id, title and string block, then replaces what the mod does.
The copy's smoke gets the shared health step with no file of its own; store images add an `art/capture.sh` and `art/capture.lua` (the repo's `art/AGENTS.md`); a pin on the game's source is a `checks/*.ts` importing `tools/game-source.ts`.
It is never uploaded.
Bare paths in this file start from `mods/stub/`.

## Structure

- `mod/Code/Stub.lua`: the hook and the load banner.
- `smoke/stub.lua`: its namespace, log prefix, `Guard` and string; on one completion its hook and When Built's both running, each by its own key on the class; the library's fallbacks (`Hook` on a missing target, `AddMethod` on a defined method or throwing), the records restored after for the shared health step.

## Commits

Areas, scoped `stub/<area>`: `core` (the hook), `i18n`, `store`, `smoke`, `agents` (this file).

## After a game update

`/smr-game-update` runs this step after its generic ones, against the update's diff in `~/Documents/Dev/smr-source`.
Report it as unchanged, updated, or broken with what broke.

1. **The hook** (`mod/Code/Stub.lua`): `ConstructionSite:Complete` is still a method the site completes through, so the hook still runs on each completion: `smoke/stub.lua` fails when it does not. A change that breaks the hook is fixed in this run.
