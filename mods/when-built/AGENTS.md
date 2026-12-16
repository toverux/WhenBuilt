# When Built

## After a game update

`/smr-game-update` runs these steps after its generic ones, against the update's diff in `~/Documents/Dev/smr-source`.
Report each item as unchanged, updated, or broken with what broke.

1. **The diff, against what the mod relies on.** Each changed file that `mods/when-built/` names a class, method, field, preset or text id of is checked against the mod code it reaches:
   - **Hooks** (`mod/Code/Hooks.lua`): each wrapped method keeps its signature and its return, and the game code each hook's comment cites still behaves as the comment says: `ConstructionSite:Complete` still applies `copy_params` (ADR 0001), `BaseBuilding:GetCopyParams` still gathers them.
   - **Settings** (`mod/Code/Settings.lua`): `Validate` catches a renamed name, never a changed meaning. A field, getter or setter a setting names that changed its values or its effects, an `initial` whose `Init` or `GameInit` changed, a law or DLC that now moves its value.
   - **Rows** (`mod/Code/Rows.lua`): each section of `Lua/XDef/` a row mirrors keeps the title, rollover, conditions and looks the row reads or copies.
   - **New in the game**: a building class, an infopanel section or a setting worth a row of its own goes to the roadmap through `/ca-roadmap`; a new DLC is checked like a law, against every setting whose value it moves.

   A change that breaks the mod is fixed in this run; a copied rule the fix touches gets its pin in `checks/pins.ts`.
2. **Looks.** With a site selected, `tools/game.sh shot update panel` beside the panel of `mod/Images/screenshot-1.jpg`: when the interface restyled, rebuild the images as `art/AGENTS.md` says.
3. **What the update puts within reach.** The mod copies a game rule only while it is out of reach (the root `AGENTS.md`, "Reuse before copying"); an update can bring one within reach. Go over every copy against the diff:
   - each pin of `checks/pins.ts`, which names its copy in the mod;
   - each `SETTINGS` `initial`, and each `apply`, `gather` or `check` that repeats game code;
   - each value, look, condition or text a row in `Rows.lua` builds itself where the building's control has its own, and each `T(id)` of text the game built inline.

   A copy is within reach when the game now holds it as a getter, a class method or field, a template property, a section's `Title` or `RolloverText`, or a method split out where the mod can call it. Rewrite each such copy to read the game's own and remove its pin.
   Report each copy as reused, or still out of reach.
