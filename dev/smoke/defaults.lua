-- For every template the mod has rows for: the View of an untouched site must match the
-- building it completes into, after GameInit. Run twice (tools/game.sh smoke): the first run
-- places and completes, the second compares. Lists the fields that differ. Spires go inside
-- the save's first dome (their GameInit needs it).
local KEYS = { "priority", "ui_working", "active_shift", "closed_shifts", "max_workers", "max_visitors", "capacity",
	"UIRange", "overtime", "trait1", "trait2", "trait3", "specialization", "training_policy", "selected_crop",
	"selected_recipes", "specialist_enforce_mode", "filter_residents", "transport_mode", "opened", "user_include_in_lrt", "stockpiling", "is_unloading", "birth_policy", "accept_colonists", "allow_work_in_connected", "allow_service_in_connected" }
local CLASSES = { "ShiftsBuilding", "Residence", "UIRangeBuilding", "DroneControl", "Dome", "TrainingBuilding",
	"FarmBase", "RecipeProductionBuilding", "Workplace", "HotelBase", "ShuttleHubBase", "StirlingGeneratorBase", "StorageDepot", "Elevator", "MechanizedDepot" }

local pending = rawget(_G, "PreconfigurerDefaults")
if not pending then
	pending = {}
	local i = 0
	for id, template in sorted_pairs(BuildingTemplates) do
		local class = g_Classes[template.template_class ~= "" and template.template_class or id]
		if class and not template.instant_build and IsKindOfClasses(class, table.unpack(CLASSES)) then
			i = i + 1
			local dome = template.dome_spot == "Spire" and UICity.labels.Dome[1]
			local pos = dome and dome:GetPos() or point(100000 + (i % 12) * 40000, 520000 + (i // 12) * 40000)
			local site = PlaceConstructionSite(UICity, id, pos, 0)
			local view = site:PreconfigurerView()
			local expected = {}
			for _, key in ipairs(KEYS) do
				local value = view[key]
				expected[key] = type(value) == "table" and table.copy(value) or value
			end
			expected.work_radius = view.UIWorkRadius
			local bld = site:Complete(true)
			pending[#pending + 1] = { id = id, handle = bld.handle, expected = expected }
		end
	end
	rawset(_G, "PreconfigurerDefaults", pending)
	return "placed " .. #pending
end
rawset(_G, "PreconfigurerDefaults", nil)
local function same(a, b)
	if type(a) == "table" and type(b) == "table" then
		for k = 1, 3 do if (a[k] or false) ~= (b[k] or false) then return false end end
		return true
	end
	return a == b
end
local lines = {}
for _, case in ipairs(pending) do
	local bld = HandleToObject[case.handle]
	local bad = {}
	for key, want in sorted_pairs(case.expected) do
		local got = bld[key]
		if got ~= nil and not same(want, got) then
			bad[#bad + 1] = string.format("%s=%s (view %s)", key, type(got) == "table" and TableToLuaCode(got, " ") or tostring(got),
				type(want) == "table" and TableToLuaCode(want, " ") or tostring(want))
		end
	end
	if #bad > 0 then lines[#lines + 1] = case.id .. ": " .. table.concat(bad, ", ") end
	DoneObject(bld)
end
-- A deleted drone hub leaves its drones behind; hundreds of them stall the game once saved.
for _, drone in ipairs(table.icopy(UICity.labels.OrphanDrone or empty_table)) do DoneObject(drone) end
return (#lines == 0 and "PASS" or "FAIL") .. " defaults of " .. #pending .. " buildings" .. (#lines > 0 and "\n" .. table.concat(lines, "\n") or "")
