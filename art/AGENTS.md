# Art

The game-pack scripts every mod's art reads from; a mod's own art scripts sit in its `art/`, with their own `AGENTS.md`. Run the commands from the repo's root.

- `art/unpack.sh`, on a fresh clone and after a game update: the game's fonts and UI icons, into `art/work/game/` (git-ignored, the game's files). `art/fpk.py` reads and extracts the game's `.fpk` packs; its usage is at its top.
- A script that rewrites an image in a mod's `mod/Images/` is followed by `mise images:optimize`, and the image opened to look at it.
- The store images sit in the payload's `Images/`, named as `/smr-release` uploads them: `preview.jpg` (16:9, Paradox), `preview-steam.jpg` (square, Steam), `screenshot-*.jpg`. Each stays under 1 MB, the Steam upload's cap.
- Requirements: Python 3 with Pillow, and `zstandard` before Python 3.14; a mod's `art/AGENTS.md` adds what its scripts need.
