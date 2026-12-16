#!/bin/bash
# mods/when-built/art/capture.sh setup | panels | factory | dome | all | teardown
# Captures the store images' raw material from the running game into work/captures/ (AGENTS.md).
set -u

cd "$(dirname "$0")/../../.."

SHOTS="$HOME/.local/share/Steam/steamapps/compatdata/3215050/pfx/drive_c/users/steamuser/AppData/Roaming/Surviving Mars Relaunched/shots"
OUT=mods/when-built/art/work/captures

mkdir -p "$OUT" "$SHOTS"

lua() { bun tools/sm.ts "$1 return true" >/dev/null || { echo "failed: $1" >&2; exit 1; }; }

shot() { # NAME: the screen as it is, at the window's size.
  rm -f "$SHOTS/art-$1.png"
  lua 'Art.Shield(true)'; sleep 0.5
  lua "local s = UIL.GetScreenSize() WriteScreenshot(\"AppData/shots/art-$1.png\", true, s:x(), s:y())"
  for _ in $(seq 1 60); do [ -s "$SHOTS/art-$1.png" ] && break; sleep 0.3; done

  local before=0 after=1   # The file is written over a few frames.
  while [ "$before" != "$after" ]; do
    before=$(stat -c %s "$SHOTS/art-$1.png"); sleep 0.7; after=$(stat -c %s "$SHOTS/art-$1.png")
  done

  mv "$SHOTS/art-$1.png" "$OUT/$1.png"
  lua 'Art.Shield(false)'
  echo "$OUT/$1.png"
}

# NAME: the scene with no interface. The game runs, as a paused one shows its pause sign.
scene() {
  lua 'SetGameSpeed("normal")'; sleep 4.4
  lua 'Art.Light() Art.UI(false)'; sleep 0.6

  shot "$1"
  lua 'Art.UI(true) SetGameSpeed("pause")'
}

matte() { # NAME: the interface over black, then over white.
  for colour in black white; do lua "Art.Matte(\"$colour\")"; sleep 1.2; shot "$1-$colour"; done
  lua 'Art.Matte()'
}

selected() { lua "Art.Select(\"$1\")"; sleep 1.5; }   # The panel takes a moment to open.

setup() {
  bun tools/sm.ts -f mods/when-built/art/capture.lua >/dev/null
  lua 'Art.Mode(3840, 2160)'; sleep 6
  lua 'Art.Setup()'; sleep 3
  lua 'Art.Setup2()'; sleep 4
  lua 'SetGameSpeed("pause")'
}

panels() {
  for class in MartianUniversity HydroponicFarm SmartApartmentsCCP1 FreightStation; do
    lua "Art.Panel(\"$class\")"; sleep 2.5
    lua 'SetGameSpeed("pause")'
    selected panel; matte "$class"
  done

  lua 'Art.PanelDone()'
  selected unbuilt; matte DomeBasic
}

factory() {
  lua 'Art.Factory()'; lua 'Art.View("factory")'
  selected factory; matte site
  scene site-clean

  lua 'Art.Complete()'; sleep 4
  lua 'SetGameSpeed("pause") Art.View("factory")'
  selected factory; scene built-clean

  lua 'Art.OnlyOurNotification()'
  selected factory; matte built
}

dome() {
  lua 'Art.View("unbuilt")'
  selected unbuilt; scene dome-clean
}

teardown() {
  lua 'Art.Mode(1920, 1080)'; sleep 6
  lua 'Art.Teardown()'
}

case "${1:-}" in
  setup | panels | factory | dome | teardown) "$1" ;;
  all) setup; panels; factory; dome ;;
  *) sed -n 2,3p "$0"; exit 1 ;;
esac
