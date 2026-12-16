---
date: 2026-12-14
status: superseded by 0003
area: mods/when-built
---

# Settings ride in the site's copy_params

## Context

A construction site has no building yet, so its settings need a home until completion. The game already has one: `ConstructionSite.copy_params`, which the Copy button and destroyed-building rebuilds fill and `ConstructionSite:Complete` applies through the building's `ApplyCopyParams`. The alternative was a table the mod owns, applied by its own hook. Some settings have no state before the building exists at all: upgrades, build orders, anything about occupants.

## Decision

The mod writes every setting into `site.copy_params` and applies only the keys the game does not apply itself, after the building's `GameInit`. Settings with no pre-build state stay out of scope.

## Consequences

- A save made with the mod still gets the settings the game copies (priority, on/off, shifts and slots, most others) once the mod is removed; only Notify When Built needs it.
- Copy and rebuild carry the mod's keys too, through a `GetCopyParams` wrapper.
- The game's `ApplyCopyParams` shapes what the mod writes: tables it iterates must exist, and keys it knows are applied by the game, not by the mod.
- Upgrades and orders are listed in the README's "Not covered yet".
