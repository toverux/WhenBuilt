#!/usr/bin/env bash
# Drives Surviving Mars: Relaunched (Steam appid 3215050, Proton) for dev runs.
#   game.sh start | stop | restart | wait [seconds] | load [save] | save [name] | reload | fixture | smoke | verify | errors | dismiss | log [grep-pattern] | shot [name] [panel]
# reload re-runs the When Built mod's code in place (no restart); reopen the infopanel to see UI changes.
# dismiss closes message boxes ("Mod Flagged" after a mod Lua error) and story popups, and
# releases the pause a popup closed by code leaves behind.
# fixture starts a new game on a fixed landing site and seed, with a dome: what smoke needs.
# smoke quick-builds one site per setting family and checks the buildings and copies of them,
# then builds the When Built rows for a site of every template, and checks that an untouched
# site's View matches the building it completes into (dev/smoke/).
# verify, the check after a game update: tools/buttons.ts, tools/strings.ts --check, cold restart, fixture, smoke, then the game log since
# the start holds no mod failure line and no Lua error through the mod's code (but the one
# faults.lua injects). Exit 1 on any. errors prints those lines alone.
# save writes <name>.savegame.sav (default PreconfigTest), overwriting it, and prints the file name.
# load opens a save (default Test.savegame.sav) and returns once it is in play.
# shot writes a 1280x720 JPEG of the game window (UI included) and prints its path;
# with "panel", a crop of the right-hand infopanel column instead (fewer tokens to read).
# stop kills the process (no save, no settings write): use it only where nothing needs saving.
set -euo pipefail

APPID=3215050
HERE="$(cd "$(dirname "$0")" && pwd)"
APPDATA="$HOME/.local/share/Steam/steamapps/compatdata/$APPID/pfx/drive_c/users/steamuser/AppData/Roaming/Surviving Mars Relaunched"
LOGS="$APPDATA/logs"

pid() { pgrep -x Mars.exe || true; }

start() {
	[ -n "$(pid)" ] && { echo "already running: $(pid)"; return; }
	systemd-run --user --collect --quiet steam "steam://rungameid/$APPID"
	echo started
}

stop() {
	local p; p="$(pid)"
	[ -z "$p" ] && { echo "not running"; return; }
	kill "$p"
	for _ in $(seq 1 30); do [ -z "$(pid)" ] && { echo stopped; return; }; sleep 1; done
	kill -9 "$p" 2>/dev/null || true
	echo killed
}

# Waits until the DevBridge eval server answers.
wait_bridge() {
	local limit="${1:-240}" start=$SECONDS
	while (( SECONDS - start < limit )); do
		if bun "$HERE/sm.ts" 'true' >/dev/null 2>&1; then echo "bridge up after $((SECONDS - start))s"; return; fi
		[ -z "$(pid)" ] && (( SECONDS - start > 20 )) && { echo "game not running" >&2; return 1; }
		sleep 2
	done
	echo "bridge down after ${limit}s" >&2
	return 1
}

log() {
	local file; file="$(ls -t "$LOGS"/Mars.exe-*.log | head -1)"
	echo "== $file"
	if [ -n "${1:-}" ]; then grep -n -E "$1" "$file" || true; else tail -40 "$file"; fi
}

load_save() {
	local save="${1:-Test.savegame.sav}" marker="loaded-$(date +%s%N)"
	bun "$HERE/sm.ts" "CreateRealTimeThread(function() local err = LoadGame(\"$save\") print(\"[DevBridge] $marker\", tostring(err)) FlushLogFile() end)" >/dev/null
	for _ in $(seq 1 90); do
		local line; line="$(grep -h "\[DevBridge\] $marker" "$LOGS"/Mars.exe-*.log 2>/dev/null || true)"
		if [ -n "$line" ]; then
			local err="${line#*$marker }"; err="${err%%$'\t'*}"
			[ "$err" = nil ] && { echo loaded; return; }
			echo "load error: $err" >&2; return 1
		fi
		sleep 1
	done
	echo "load timed out" >&2
	return 1
}

reload() {
	bun "$HERE/sm.ts" 'local d = table.find_value(ModsLoaded, "id", "WhenBuilt") d:LoadCode() local s = SelectedObj SelectObj(false) CreateRealTimeThread(function() Sleep(300) SelectObj(s) end) return "reloaded"'
}

save_game() {
	local name="${1:-PreconfigTest}" marker="saved-$(date +%s%N)"
	bun "$HERE/sm.ts" "CreateRealTimeThread(function() local err, file = SaveGame(\"$name\", { savename = \"$name.savegame.sav\", silent = true }) print(\"[DevBridge] $marker\", tostring(err), tostring(file)) FlushLogFile() end)" >/dev/null
	for _ in $(seq 1 60); do
		local line; line="$(grep -h "\[DevBridge\] $marker" "$LOGS"/Mars.exe-*.log 2>/dev/null || true)"
		if [ -n "$line" ]; then
			line="${line#*$marker }"; line="${line%%$'\t'*}"
			local err="${line%% *}" file="${line#* }"
			[ "$err" = nil ] || [ "$err" = false ] && { echo "$file"; return; }
			echo "save error: $err" >&2; return 1
		fi
		sleep 1
	done
	echo "save timed out" >&2
	return 1
}

smoke() {
	bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/place.lua" >/dev/null
	sleep 2
	local out; out="$(bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/check.lua")"
	sleep 2
	out+=$'\n'"$(bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/check.lua")"
	bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/freight.lua" >/dev/null
	sleep 2
	bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/freight.lua" >/dev/null
	sleep 2
	out+=$'\n'"$(bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/freight.lua")"
	out+=$'\n'"$(bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/panels.lua")"
	bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/defaults.lua" >/dev/null
	sleep 3
	out+=$'\n'"$(SM_TIMEOUT_MS=30000 bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/defaults.lua")"
	out+=$'\n'"$(bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/faults.lua")"
	out+=$'\n'"$(bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/health.lua")"
	printf '%s\n' "$out" | sed -e 's/^"//' -e 's/"$//' -e 's/\\$//'
	case "$out" in *FAIL*) return 1 ;; esac
}

fixture() {
	bun "$HERE/sm.ts" -f "$HERE/../dev/smoke/newgame.lua" >/dev/null
	local result
	for _ in $(seq 1 60); do
		sleep 3
		result="$(bun "$HERE/sm.ts" 'return tostring(rawget(_G, "WhenBuiltFixture"))' 2>/dev/null || true)"
		case "$result" in '"true"') echo "fixture ready"; return 0 ;; '"nil"' | '') ;; *) echo "fixture failed: $result" >&2; return 1 ;; esac
	done
	echo "fixture timed out" >&2
	return 1
}

# Lines of the newest log that report a mod failure: When Built's own, or a [LUA ERROR] whose
# stack runs through Mod/WhenBuilt/, except faults.lua's injected one.
mod_errors() {
	bun "$HERE/sm.ts" 'FlushLogFile() return true' >/dev/null
	local file; file="$(ls -t "$LOGS"/Mars.exe-*.log | head -1)"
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
	bun "$HERE/buttons.ts" || status=1
	bun "$HERE/strings.ts" --check || status=1
	stop >/dev/null; start >/dev/null
	wait_bridge
	fixture
	smoke || status=1
	local errors; errors="$(mod_errors)"
	if [ -n "$errors" ]; then printf 'FAIL log
%s
' "$errors"; status=1; else echo "PASS log"; fi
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

shot() {
	local name="${1:-shot}-$(date +%H%M%S)"
	mkdir -p "$APPDATA/shots"
	bun "$HERE/sm.ts" "return WriteScreenshot(\"AppData/shots/$name.jpg\", true, 1280, 720, nil, 75)" >/dev/null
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
	verify) verify ;;
	errors) mod_errors ;;
	dismiss) dismiss ;;
	log) log "${2:-}" ;;
	shot) shot "${2:-}" "${3:-}" ;;
	*) echo "usage: $0 start|stop|restart|wait [s]|load [save]|save [name]|reload|fixture|smoke|verify|errors|dismiss|log [pattern]|shot [name] [panel]" >&2; exit 2 ;;
esac
