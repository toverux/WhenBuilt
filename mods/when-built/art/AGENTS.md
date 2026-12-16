# Art

When Built's icons and its store images, each written to its `mod/Images/` by a script of this folder. `work/` holds what the scripts regenerate (git-ignored): captures, cuts. The repo's `art/AGENTS.md` holds the rules every mod's art follows: read it first. Run the commands below from the repo's root.

## Rebuild an image

1. The repo's `art/unpack.sh`, when its `art/AGENTS.md` says.
2. The script that owns what changed:
   - `python3 mods/when-built/art/icons.py`: the mod's four icons and the preview's logo glyph. Styles and motifs sit at its top; each style copies one family of the game's glyphs.
   - `python3 mods/when-built/art/buttons.py`: `mod/Images/Buttons/`, the row icons cut from the game's button sprites. A new name goes in its lists and in `BUTTON_BACKS` (`mod/Code/Rows.lua`).
   - `python3 mods/when-built/art/store.py`: the preview, its square Steam version and the four screenshots, from `texts.txt`, `backgrounds/` and `work/`. A fresh clone has no `work/`: run `icons.py`, then capture, first.
3. `mise images:optimize`, then open every image rewritten. For an icon, also look at it in game: `tools/game.sh reload when-built`, then a construction site's panel; the notification icon shows once its notification is removed for a few seconds and raised again, greyed: only its light and shade count.

## Capture

The panels and scenes of the screenshots come from the running game, on a fresh `tools/game.sh fixture`, with nobody at its mouse or camera.

1. `mods/when-built/art/capture.sh all`: builds the scene, enlarges the window toward 3840x2160 (the interface scales with it, so the cuts come out sharper) and fills `work/captures/`.
2. `python3 mods/when-built/art/cut.py`: `work/cuts/` and `work/scenes/`.
3. `python3 mods/when-built/art/store.py`, then compare each screenshot with the one in git.
4. `mods/when-built/art/capture.sh teardown`: removes the scene and restores the window.

`mods/when-built/art/capture.sh panels`, `factory` or `dome` retakes one part of a scene already set up.

To reframe the dome shot: `bun tools/sm.ts 'Art.View("unbuilt")'`, move the camera by hand, then write `cameraRTS.GetPosLookAt()` into `DOME_VIEW` (`capture.lua`).

## Rules

- `store.py` prints each store image's size, against the repo's 1 MB cap.
- Screenshot 4 lists the README's "Not covered yet": change both together.
- `backgrounds/` are Morgan's own night shots of a colony; no script makes them.
- A game update that restyles the interface shows in a capture first: retake, then compare the icons' styles with the game's glyphs (`art/work/game/IconsRemaster/`).

## Requirements

The repo's art requirements, plus NumPy, SciPy and inkscape.
