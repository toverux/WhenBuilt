-- Freight station groups (run three times by tools/game.sh smoke): lines placed side by side
-- merge into one station. Phase 1 builds, phase 2 acts, phase 3 compares and deletes. Each
-- station ends up on priority 3, turned off and Metals on "stockpile" ("remove" is not in
-- storage_modes, so vanilla copies and rebuilds lose it):
--   preset   a new 3-line group, set off and priority 3 from its last line's panel; its parts
--            keep the defaults
--   joined   a built station, configured, joined by a line with Notify on: it keeps its settings
--   rebuilt  a configured 3-line station destroyed and rebuilt, Notify set from its last line's
--            rebuild site: restored as without the mod
local WANT = { priority = 3, ui_working = false, metals = "stockpile" }

local function PlaceLines(x, from, count)
	local q, r = WorldToHex(point(x, 300000))
	local site
	for line = from, from + count - 1 do
		site = FreightStation:PlaceConstructionSite(UICity, "FreightStation", point(HexToWorld(q, r + 2 * (line - 1))), 0, {})
	end
	return site
end

local function Build(site)
	local leader = site.merge_leader
	leader:Complete(true)
	return leader.merge_parent
end

local function Configure(station)
	station:SetPriority(WANT.priority)
	station:SetUIWorking(WANT.ui_working)
	station:SetResStorageMode("Metals", WANT.metals)
end

local state = rawget(_G, "PreconfigurerFreight")
if not state then
	state = {}
	local site = PlaceLines(150000, 1, 3)
	local params = ConstructionSite.PreconfigurerParams(site)
	params.priority, params.ui_working = WANT.priority, WANT.ui_working
	state.preset = Build(site)
	state.joined = Build(PlaceLines(300000, 1, 1))
	state.rebuilt = Build(PlaceLines(450000, 1, 3))
	rawset(_G, "PreconfigurerFreight", state)
	return "freight: built"
end

if not state.acted then
	state.acted = true
	state.preset:SetResStorageMode("Metals", WANT.metals)
	Configure(state.joined)
	local line = PlaceLines(300000, 2, 1)
	ConstructionSite.PreconfigurerParams(line).notify = true
	Build(line)
	Configure(state.rebuilt)
	state.rebuilt:Destroy()
	local site = state.rebuilt:Rebuild()
	local group = site.merge_leader.construction_group
	ConstructionSite.PreconfigurerParams(group[#group]).notify = true
	state.rebuilt = Build(site)
	return "freight: acted"
end

rawset(_G, "PreconfigurerFreight", nil)
local notification = FindNotification("PreconfigurerBuilt")
local lines, failed = {}, false
for _, case in ipairs({ "preset", "joined", "rebuilt" }) do
	local station = state[case]
	local got = { priority = station.priority, ui_working = station.ui_working, metals = station:GetResStorageMode("Metals") }
	local bad = {}
	for key, want in sorted_pairs(WANT) do
		if got[key] ~= want then bad[#bad + 1] = string.format("%s=%s (want %s)", key, tostring(got[key]), tostring(want)) end
	end
	for i, part in ipairs(station.parts) do
		if not part.ui_working then bad[#bad + 1] = "part " .. i .. " turned off" end
	end
	if case ~= "preset" and not (notification and notification.objects and table.find(notification.objects, station)) then
		bad[#bad + 1] = "not in notification"
	end
	failed = failed or #bad > 0
	lines[#lines + 1] = "freight " .. case .. ": " .. (#bad == 0 and "ok" or table.concat(bad, ", "))
	DoneObject(station)
end
return (failed and "FAIL\n" or "PASS\n") .. table.concat(lines, "\n")
