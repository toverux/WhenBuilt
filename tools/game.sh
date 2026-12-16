#!/usr/bin/env bash
# Drives Surviving Mars: Relaunched (Steam appid 3215050, Proton) for dev runs; the commands are
# described in AGENTS.md (tools/game.sh) and the usage line at the bottom. dismiss closes message
# boxes ("Mod Flagged" after a mod Lua error) and story popups, and releases the pause a popup
# closed by code leaves behind.
set -euo pipefail

APPID=3215050
HERE="$(cd "$(dirname "$0")" && pwd)"
APPDATA="$HOME/.local/share/Steam/steamapps/compatdata/$APPID/pfx/drive_c/users/steamuser/AppData/Roaming/Surviving Mars Relaunched"
LOGS="$APPDATA/logs"

pid() { pgrep -x Mars.exe || true; }

# -nointro skips the boot logos, which play before mods load.
start() {
  [ -n "$(pid)" ] && { echo "already running: $(pid)"; return; }
  systemd-run --user --collect --quiet steam -applaunch "$APPID" -nointro
  echo started
}

# The Mod Editor runs as a second Mars.exe: pid lists one per line, and each is stopped.
stop() {
  local p; p="$(pid)"

  [ -z "$p" ] && { echo "not running"; return; }
  # shellcheck disable=SC2086 # one PID per word
  kill $p
  for _ in $(seq 1 30); do [ -z "$(pid)" ] && { echo stopped; return; }; sleep 1; done
  # shellcheck disable=SC2086
  kill -9 $p 2>/dev/null || true
  echo killed
}

# Waits until the DevBridge eval server answers. Steam can take a while to start Mars.exe (shader
# processing or a Proton prefix upgrade after an update), hence the long grace.
wait_bridge() {
  local limit="${1:-240}" start=$SECONDS
  while (( SECONDS - start < limit )); do
    if bun "$HERE/sm.ts" 'true' >/dev/null 2>&1; then
      echo "bridge up after $((SECONDS - start))s"; return
    fi
    [ -z "$(pid)" ] && (( SECONDS - start > 120 )) && { echo "game not running" >&2; return 1; }
    sleep 2
  done
  echo "bridge down after ${limit}s" >&2
  return 1
}

# The current session's game log.
newest_log() { ls -t "$LOGS"/Mars.exe-*.log | head -1; }

log() {
  local file; file="$(newest_log)"

  echo "== $file"
  if [ -n "${1:-}" ]; then grep -n -E "$1" "$file" || true; else tail -40 "$file"; fi
}

# Waits up to $2 seconds for the "[DevBridge] <marker>" line a real-time thread prints, and prints
# what follows the marker on it.
await_marker() {
  local marker="$1" file; file="$(newest_log)"

  for _ in $(seq 1 "$2"); do
    local line; line="$(grep -h "\[DevBridge\] $marker" "$file" || true)"
    if [ -n "$line" ]; then
      line="${line#*$marker }"; echo "${line%%$'\t'*}"; return
    fi
    sleep 1
  done

  return 1
}

load_save() {
  local save="${1:-Test}" marker="loaded-$(date +%s%N)"

  save="${save%.savegame.sav}.savegame.sav"

  bun "$HERE/sm.ts" "CreateRealTimeThread(function() local err = LoadGame(\"$save\") print(\"[DevBridge] $marker\", tostring(err)) FlushLogFile() end)" >/dev/null

  local err; err="$(await_marker "$marker" 90)" || { echo "load timed out" >&2; return 1; }
  [ "$err" = nil ] && { echo loaded; return; }
  echo "load error: $err" >&2; return 1
}

reload() {
  bun "$HERE/sm.ts" 'local d = table.find_value(ModsLoaded, "id", "WhenBuilt") d:LoadCode() local s = SelectedObj SelectObj(false) CreateRealTimeThread(function() Sleep(300) SelectObj(s) end) return "reloaded"'
}

# Prints the save's file name.
save_game() {
  local name="${1:-PreconfigTest}" marker="saved-$(date +%s%N)"

  bun "$HERE/sm.ts" "CreateRealTimeThread(function() local err, file = SaveGame(\"$name\", { savename = \"$name.savegame.sav\", silent = true }) print(\"[DevBridge] $marker\", tostring(err), tostring(file)) FlushLogFile() end)" >/dev/null

  local line; line="$(await_marker "$marker" 60)" || { echo "save timed out" >&2; return 1; }
  local err="${line%% *}" file="${line#* }"

  [ "$err" = nil ] || [ "$err" = false ] && { echo "$file"; return; }
  echo "save error: $err" >&2; return 1
}

# Runs dev/smoke/<step>.lua in the game; a step that does not run (a Lua error, no reply) prints its
# error and a FAIL line, which smoke's FAIL test catches.
step() { bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/$1.lua" 2>&1 || echo "FAIL $1: no result"; }

# Smoke runs paused under the play harness (dev/play.lua): a popup or disaster cannot reach it.
smoke() {
  local out=""

  bun "$HERE/sm.ts" -f "$HERE/../dev/play.lua" >/dev/null
  bun "$HERE/sm.ts" 'WhenBuiltPlay.Begin("pause") return true' >/dev/null
  out+=$'\n'"$(step place)"
  sleep 2
  out+=$'\n'"$(step check)"
  sleep 2
  out+=$'\n'"$(step check)"
  out+=$'\n'"$(step freight)"
  sleep 2
  out+=$'\n'"$(step freight)"
  sleep 2
  out+=$'\n'"$(step freight)"
  out+=$'\n'"$(SM_TIMEOUT_MS=30000 step panels)"
  out+=$'\n'"$(step broadcast)"
  sleep 2
  out+=$'\n'"$(step broadcast)"
  out+=$'\n'"$(step defaults)"
  sleep 3
  out+=$'\n'"$(SM_TIMEOUT_MS=30000 step defaults)"
  out+=$'\n'"$(step faults)"
  out+=$'\n'"$(step health)"
  bun "$HERE/sm.ts" 'WhenBuiltPlay.End() return true' >/dev/null || out+=$'\n'"FAIL play: no result"

  printf '%s\n' "${out#$'\n'}" | sed -e 's/^"//' -e 's/"$//' -e 's/\\$//'
  case "$out" in *FAIL*) return 1 ;; esac
}

fixture() {
  bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/newgame.lua" >/dev/null
  local result

  for _ in $(seq 1 60); do
    sleep 3
    result="$(bun "$HERE/sm.ts" 'return tostring(rawget(_G, "WhenBuiltFixture"))' \
      2>/dev/null || true)"
    case "$result" in
      '"true"') echo "fixture ready"; return 0 ;;
      '"nil"' | '') ;;
      *) echo "fixture failed: $result" >&2; return 1 ;;
    esac
  done

  echo "fixture timed out" >&2
  return 1
}

# Lines of the newest log that report a mod failure: When Built's own, or a [LUA ERROR] whose stack
# runs through Mod/WhenBuilt/, except faults.lua's injected one.
mod_errors() {
  bun "$HERE/sm.ts" 'FlushLogFile() return true' >/dev/null
  local file; file="$(newest_log)"
  awk '
    /^\[LUA ERROR\]/ { if (head != "" && mod && head !~ /injected/) print head; head = $0; mod = 0; next }
    head != "" && /Mod\/WhenBuilt\// { mod = 1 }
    /When Built: .* failed/ && !/injected/ { print }
    /^$/ { if (head != "" && mod && head !~ /injected/) print head; head = ""; mod = 0 }
    END { if (head != "" && mod && head !~ /injected/) print head }
  ' "$file"
}

verify() {
  local status=0

  (cd "$HERE/.." && mise check) || status=1
  stop >/dev/null; start >/dev/null
  wait_bridge
  fixture
  smoke || status=1
  local errors; errors="$(mod_errors)"

  if [ -n "$errors" ]; then printf 'FAIL log\n%s\n' "$errors"; status=1; else echo "PASS log"; fi
  return $status
}

dismiss() {
  bun "$HERE/sm.ts" '
    local n = 0
    for i = #terminal.desktop, 1, -1 do
      local w = terminal.desktop[i]
      if w.class == "StdMessageDialog" then w:Close("ok") n = n + 1 end
    end
    while Dialogs.PopupNotification do Dialogs.PopupNotification:Close() n = n + 1 end
    local reasons = {} for k in pairs(PauseReasons) do reasons[#reasons + 1] = k end
    for _, k in ipairs(reasons) do if type(k) == "table" and k.window_state == "destroyed" then Resume(k) end end
    return n'
}

# Runs a Lua file that starts WhenBuiltPlay.Watch, then prints the watch's lines as the game logs
# them, until its end line.
watch() {
  local file; file="$(newest_log)"
  local from; from=$(($(wc -l <"$file") + 1))

  bun "$HERE/sm.ts" -f "$1" >/dev/null || return 1
  local line
  exec 3< <(tail -n "+$from" -F "$file" 2>/dev/null)
  TAILING=$! # Global: the trap runs after the function has returned.
  trap 'kill "$TAILING" 2>/dev/null || true' EXIT INT TERM

  while IFS= read -r line <&3; do
    case "$line" in
      "WBPLAY end"*) printf '%s\n' "${line#WBPLAY }"; break ;;
      "WBPLAY "*) printf '%s\n' "${line#WBPLAY }" ;;
    esac
  done
}

shot() {
  local name="${1:-shot}-$(date +%H%M%S)"

  mkdir -p "$APPDATA/shots"
  bun "$HERE/sm.ts" \
    "return WriteScreenshot(\"AppData/shots/$name.jpg\", true, 1280, 720, nil, 75)" >/dev/null
  for _ in $(seq 1 20); do [ -s "$APPDATA/shots/$name.jpg" ] && break; sleep 0.25; done

  if [ "${2:-}" = panel ]; then
    python3 -c 'import sys; from PIL import Image; Image.open(sys.argv[1]).crop((990, 40, 1280, 720)).save(sys.argv[2])' \
      "$APPDATA/shots/$name.jpg" "$APPDATA/shots/$name-panel.png"
    echo "$APPDATA/shots/$name-panel.png"
  else
    echo "$APPDATA/shots/$name.jpg"
  fi
}

case "${1:-}" in
  start) start ;;
  stop) stop ;;
  restart) stop; start ;;
  wait) wait_bridge "${2:-}" ;;
  load) load_save "${2:-}" ;;
  save) save_game "${2:-}" ;;
  reload) reload ;;
  fixture) fixture ;;
  smoke) smoke ;;
  watch) watch "$2" ;;
  verify) verify ;;
  errors) mod_errors ;;
  dismiss) dismiss ;;
  log) log "${2:-}" ;;
  shot) shot "${2:-}" "${3:-}" ;;
  *)
    echo "usage: $0 start|stop|restart|wait [s]|load [save]|save [name]|reload|fixture|smoke|watch file.lua|verify|errors|dismiss|log [pattern]|shot [name] [panel]" >&2
    exit 2
    ;;
esac
