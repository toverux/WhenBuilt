---
name: wb-release
description: Release a new version of the mod: check it, write its change note, upload it to Paradox Mods and Steam Workshop through the game, commit, tag, and publish the GitHub release.
disable-model-invocation: true
---

# Release a version

Invoking this skill is the go-ahead to upload that `AGENTS.md` (Boundaries) asks for.
The uploads run through the game's Mod Editor, driven from the bridge by [`dev/release.lua`](../../../dev/release.lua); its header says what it adjusts in memory and why.

## 1. Preflight

```
git switch main && git pull --rebase
git status -s
git describe --tags --abbrev=0
git log --oneline <last tag>..HEAD
```

The release goes out from `main`, on a clean tree, at the pushed tip.
Stop and ask the user where the tree is dirty or the branch has diverged.

## 2. Verify

```
tools/game.sh verify
```

It must pass whole: smoke, `mise check` (which runs `bun tools/strings.ts --check`: every language table current with the source's string ids and translated), and a log free of mod errors.
A stale or untranslated table goes to `/wb-translate`, which only the user can run: ask for it, and resume here once it is done.

## 3. Choose the version

The game shows `<major>.<minor>-<revision>` (`version_major`, `version_minor`, `version` in `mods/when-built/mod/metadata.lua`).
Every release adds 1 to `'version'` by hand; a new capability the player can see also adds 1 to `version_minor`.
The file's version is the one the stores, the commit and the tag carry: the Mod Editor bumps it only in memory, after Paradox has read it.

## 4. Write the change note

`'last_changes'` in `mods/when-built/mod/metadata.lua` is the note both stores show, replaced whole each release.
Read the full commit messages (`git log <last tag>..HEAD`) and rule on every commit: it earns a line, or the player cannot see it.
One line per visible change, in the player's words, by the rules of `hof-release`'s changelog step (`~/Documents/Dev/HallOfFame/.agents/skills/hof-release/SKILL.md`, step 5); plain text, lines joined by `\n`.

## 5. Gate: the user reviews

Show the version and the note, then stop and wait.
Re-read `mods/when-built/mod/metadata.lua` when the user hands back: their text is what ships.

## 6. Upload

```
cp mods/when-built/mod/metadata.lua mods/when-built/mod/items.lua /tmp/
tools/game.sh restart && tools/game.sh wait
bun tools/sm.ts -f dev/release.lua
bun tools/sm.ts 'return WBRelease.open()'
until bun tools/sm.ts 'return WBRelease.upload("paradox")' | grep -q confirm; do sleep 5; done
```

The Mod Editor takes up to a minute to open: until it has, `upload` answers "editor not open yet".

Each upload asks for confirmation in the Mod Editor window: have the user click **Ok**, or click it with computer use where the user granted it.
Paradox has succeeded when `WBRelease.state()`'s `pdx_version` went up; `tools/game.sh log 'was not uploaded'` shows a failure, its reason only in the editor's dialog.

Paradox's upload then saved the mod, rewriting `mods/when-built/mod/metadata.lua` and `mods/when-built/mod/items.lua` from memory, Paradox's adjustments included.
Steam packs the files from disk: restore both from `/tmp/` and copy `state()`'s `pdx_version` into `mods/when-built/mod/metadata.lua`, so `git diff mods/when-built/mod/` shows only the version, the note and `pdx_version`.
Then Steam, last, so no later upload clears the screenshots it is still sending.
It sends copies of the screenshots named for the version (`dev/release.lua` says why), which `upload` names until they exist:

```
v=$(grep -oP "^\t'version', \K\d+" mods/when-built/mod/metadata.lua)
up="$HOME/.local/share/Steam/steamapps/compatdata/3215050/pfx/drive_c/users/steamuser/AppData/Roaming/Surviving Mars Relaunched/WhenBuiltUpload"
rm -rf "$up" && mkdir -p "$up"
for f in mods/when-built/mod/Images/screenshot-*.jpg; do cp "$f" "$up/$(basename "$f" .jpg)-$v.jpg"; done
bun tools/sm.ts 'return WBRelease.upload("steam")'
```

Steam has succeeded when the item's `time_updated` moved (`ISteamRemoteStorage/GetPublishedFileDetails` for the `steam_id` in `mods/when-built/mod/metadata.lua`).
Keep the game running until every image on the item's Workshop page answers 200: Steam takes them from the game while it runs.
Then `tools/game.sh stop` and `mise check`.

## 7. Commit, tag, and publish the GitHub release

With `<version>` as the file's (e.g. `1.01-012`):

```
git add mods/when-built/mod/metadata.lua
git commit -m "chore(store): release version <version>"
git push
gh release create "v<version>" --title "v<version>" --target "$(git rev-parse HEAD)" --notes "<the change note>"
git fetch --tags
```

Report the GitHub release URL, the Workshop page (`https://steamcommunity.com/sharedfiles/filedetails/?id=<steam_id>`) and the Paradox page (`https://mods.paradoxplaza.com/mods/<pdx_id>/Any`).
