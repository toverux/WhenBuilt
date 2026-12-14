-- When Built: set a building's settings on its construction site.
--
-- Settings live in site.copy_params, the table the game's Copy button fills and
-- ConstructionSite:Complete hands to bld:ApplyCopyParams, keyed by the building's own field
-- names. Settings.lua declares each one: which buildings have it, its row (Rows.lua), and how
-- it reaches the building. The panel reads every value through a View of the future building;
-- the mod applies its keys once the building's GameInit is done and gathers them back into
-- GetCopyParams, so copies keep them (Hooks.lua). This file: the model and the apply.
-- The files share the WhenBuilt table, filled in load order (metadata.lua).

WhenBuilt = {}
local M = WhenBuilt
M.NOTIFICATION = "WhenBuiltComplete"
-- A loaded mod's files are mounted here, packed or not.
M.IMAGES = "Mod/" .. CurrentModId .. "/Images/"

---- Errors and log -------------------------------------------------------------
-- A game update that renames what a setting uses is expected: validation (Validate) disables
-- that setting with one log line, no error. Anything else runs under Guard. Hooks always
-- return the game's own result, whatever the mod's part does.

function M.Log(fmt, ...)
	ModLog("When Built: " .. fmt, ...)
end

M.disabled = {} -- { what, why } of each setting or hook turned off (M.hook_problems, Validate)
M.hook_problems = {}
M.failures = {} -- context -> count, for dev/smoke

-- Runs fn(...) and returns true and its results, or false and the error. The first failure
-- in a context goes through procall, which logs the error with its stack and lets the game
-- flag the mod; later ones, as the panel redraws, are only counted. Every failure is one log
-- line naming its context (setting, building class, phase), which the stack lacks.
function M.Guard(context, fn, ...)
	local seen = M.failures[context]
	local results = table.pack((seen and pcall or procall)(fn, ...))
	if not results[1] then
		M.failures[context] = (seen or 0) + 1
		if not seen then M.Log("%s failed: %s", context, tostring(results[2])) end
	end
	return table.unpack(results, 1, results.n)
end

-- fn wrapped in Guard, for UI callbacks.
function M.Guarded(context, fn)
	return function(...)
		local results = table.pack(M.Guard(context, fn, ...))
		return table.unpack(results, 2, results.n)
	end
end

---- Settings model -------------------------------------------------------------

-- Only sites of real buildings: cables, pipes and landscaping have no template.
local function Template(site)
	return not IsKindOf(site, "LandscapeConstructionSiteBase") and BuildingTemplates[site.building_class]
end

local function BuildingClass(site, template)
	return g_Classes[template.template_class ~= "" and template.template_class or site.building_class]
end

-- A construction group's sites complete together. Freight station lines merge into one
-- building (FreightStationConstructionSite:GetCompletedClass): the first line, or the station's
-- own site in a rebuild, becomes the station and the others parts of it, so the settings live
-- on that line alone; a line joining a built station keeps its own table, for what applies to
-- the whole (setting.whole). Other groups (an elevator's two ends) complete into a building
-- each and share one table. copy_params is false on a normally placed site.
local function JoinsBuilt(site)
	local leader = site.merge_leader
	return leader and IsValid(leader.merge_parent)
end

local function Holders(site)
	local leader = site.merge_leader
	if leader and not JoinsBuilt(site) then return { leader.construction_group[2] } end
	return not leader and site.construction_group or { site }
end

local function Shared(site)
	for _, holder in ipairs(Holders(site)) do
		if holder.copy_params then return holder.copy_params end
	end
end

local function Params(site)
	-- Workplace and universal depot ApplyCopyParams iterate these without a nil check.
	local params = Shared(site) or { closed_workplaces = {}, forbidden_resources = {} }
	for _, holder in ipairs(Holders(site)) do holder.copy_params = params end
	return params
end

local function Get(site, key, default)
	local params = Shared(site)
	local value = params and params[key]
	if value == nil then return default end
	return value
end

-- A stored value a setting can take: one of its values, a boolean for a toggled flag. Saved
-- games and other mods are input; anything else reads as unset.
local function Valid(key, value)
	local setting = M.SETTINGS_BY_KEY[key]
	if not setting then return true end
	if setting.values then return table.find(setting.values, value) ~= nil end
	if setting.toggle then return type(value) == "boolean" end
	return true
end

local function Is(obj, class)
	if type(class) == "table" then return IsKindOfClasses(obj, table.unpack(class)) end
	return IsKindOf(obj, class)
end

-- The labels the building will join (Building:AddToCityLabels), recorded instead of joined.
local function Labels(view, class)
	local labels = { class.class }
	local recorder = { AddToLabel = function(_, label) labels[#labels + 1] = label end }
	local default_label = view.default_label
	if default_label and default_label ~= class.class then
		labels[#labels + 1] = default_label
		if default_label == "Building" and not IsKindOf(class, "Dome") and not table.find(view.custom_labels or empty_table, "DomeBuildings") then
			labels[#labels + 1] = "BuildingNoDomes"
		end
	end
	class.SetCustomLabels(view, recorder, true)
	return labels
end

-- A modifiable property's value with the label modifiers (techs, upgrades) the building will get.
local function Modified(site, labels, view, key, value)
	local containers = { UIColony, site.city }
	if IsValid(site.parent_dome) then containers[#containers + 1] = site.parent_dome end
	local modifiers = {}
	for _, container in ipairs(containers) do
		for _, label in ipairs(labels) do
			for _, modifier in pairs((container.label_modifiers or empty_table)[label] or empty_table) do
				modifiers[#modifiers + 1] = modifier
			end
		end
	end
	return Modifiable.ModifyValueWithNonAppliedModifications(view, value, key, modifiers)
end

-- Read-only stand-in for the future building: its settings, then the value it sets itself
-- (a setting's initial), then template, then class, with modifiers on modifiable properties.
-- The building class's own methods run on it (item lists, button looks, shift defaults);
-- a setting's getter (setting.get) answers with the setting.
-- Returns view, template, class; nil for sites of anything but a building.
local function View(site)
	local template = Template(site)
	local class = template and BuildingClass(site, template)
	if not class then return end
	local labels
	local view = { city = site.city, player = site.player, class = class.class }
	setmetatable(view, { __index = function(view, key)
		local value = Get(site, key)
		if value ~= nil and Valid(key, value) then return value end
		local getter = M.SETTINGS_BY_GETTER[key]
		if getter and Is(class, getter.class) then
			return function(view) return view[getter.key] end
		end
		local setting = M.SETTINGS_BY_KEY[key]
		if setting and setting.initial and Is(class, setting.class) then
			value = setting.initial(view, class)
			if value ~= nil then return value end
		end
		if type(class[key]) == "function" then return class[key] end -- not the template's methods
		value = template[key]
		if value == nil then value = class[key] end
		if type(value) == "number" then
			local meta = class:GetPropertyMetadata(key)
			if meta and meta.modifiable then
				labels = labels or Labels(view, class)
				value = Modified(site, labels, view, key, value)
			end
		end
		return value
	end })
	return view, template, class
end

-- The value after value in the setting's cycle (setting.values, or booleans), step 1 or -1.
local function NextValue(setting, value, step)
	local values = setting.values
	if not values then return not value end
	local i = table.find(values, value) or 1
	return values[(i - 1 + step) % #values + 1]
end

-- Same arithmetic as the buildings' ClosePositions/OpenPositions on an empty building:
-- closing slot i closes it and every slot after it; opening it opens it and every slot before.
local function SlotsClosedAfterToggle(closed, i, max)
	return i <= max - closed and max - i + 1 or max - i
end

---- Applying what the game does not carry ---------------------------------------

-- Through the building's own setter (setting.set, or setting.apply), its own toggle (cycled
-- until the value comes round, at most one full cycle, while it changes anything), or the field.
local function ApplySetting(bld, setting, value)
	local key = setting.key
	if setting.set then
		bld[setting.set](bld, value)
	elseif setting.apply then
		setting.apply(bld, value)
	elseif setting.toggle then
		for _ = 1, setting.values and #setting.values or 2 do
			local before = bld[key]
			if before == value then break end
			bld[setting.toggle](bld)
			if bld[key] == before then break end -- refused (a law, a state)
		end
	else
		bld[key] = value
	end
end

-- What the building holds for the setting after applying, to compare with what was asked.
local function Observed(bld, setting)
	if setting.gather then return setting.gather(bld) end
	if setting.get then return bld[setting.get](bld) end
	return bld[setting.key]
end

-- Once GameInit is done, which resets some settings (DroneHubBase sets the radius to its
-- maximum). Each setting is applied on its own, so one failing leaves the others applied.
-- whole: only what applies to the whole a part belongs to. Logs one line with each setting's
-- outcome: applied, refused (the building holds another value) or failed.
local function ApplySettings(bld, params, whole)
	local outcomes = {}
	for _, setting in ipairs(M.SETTINGS) do
		local key, value = setting.key, params[setting.key]
		if value ~= nil and Is(bld, setting.class) and (not whole or setting.whole) then
			local outcome
			if not Valid(key, value) then
				outcome = "ignored, not a value it takes"
			elseif setting.apply ~= false and not M.Guard("apply " .. key .. " (" .. bld.class .. ")", ApplySetting, bld, setting, value) then
				outcome = "failed"
			else
				local ok, held = M.Guard("check " .. key .. " (" .. bld.class .. ")", Observed, bld, setting)
				outcome = ok and held ~= nil and type(value) ~= "table" and held ~= value
					and "refused, is " .. tostring(held) or "applied"
			end
			outcomes[#outcomes + 1] = key .. "=" .. ValueToLuaCode(value):gsub("%s+", " ") .. " " .. outcome
		end
	end
	if #outcomes > 0 then
		M.Log("%s %d built: %s", bld.class, bld.handle, table.concat(outcomes, ", "))
	end
	ObjModified(bld)
end

local function GatherSettings(bld, params)
	for _, setting in ipairs(M.SETTINGS) do
		if setting.apply ~= false and setting.gather ~= false and Is(bld, setting.class) then
			local ok, value = M.Guard("gather " .. setting.key .. " (" .. bld.class .. ")", Observed, bld, setting)
			if ok then params[setting.key] = type(value) == "table" and table.copy(value) or value end
		end
	end
end

-- GameInit runs from a thread after creation. Once the building's has started, a new thread
-- queues behind the GameInits of what it created (a mechanized depot's stockpile).
-- A site completing into a part of another building (a freight station line; selecting the
-- part selects the whole) applies only what applies to the whole.
local function ApplyExtras(bld, params)
	CreateGameTimeThread(function()
		while IsValid(bld) and GameInitThreads[bld] do Sleep(1) end
		CreateGameTimeThread(M.Guarded("apply (" .. bld.class .. ")", function()
			if not IsValid(bld) then return end
			local whole = SelectionPropagate(bld)
			if whole == bld then
				ApplySettings(bld, params)
			elseif IsKindOf(whole, "Building") then
				ApplySettings(whole, params, true)
			end
		end))
	end)
end

if not NotificationPresets[M.NOTIFICATION] then
	M.Guard("notification preset", PlaceObj, 'NotificationPreset', {
		id = M.NOTIFICATION,
		group = "Default",
		Title = T(594802000001, "Construction Complete"),
		ItemText = T(594802000002, "<DisplayName>"),
		Image = M.IMAGES .. "notification.png",
		FxAction = "UINotification",
		Expiration = 60000,
		GameTime = false,
		CloseOnRead = true,
		UpdatePeriod = 1000, -- validation drops demolished buildings, which the cycle would view as nothing
	})
end

---- Validation -----------------------------------------------------------------

-- Why the setting cannot work in this game, or nil: a class it names is gone, or a method it
-- calls by name (get, set, toggle, needs), its button class or status getter, or what its
-- check() reports. Methods are looked up on built classes, which hold inherited ones.
local function Broken(setting)
	if setting.dlc and not IsDlcAvailable(setting.dlc) then return end
	local classes = type(setting.class) == "table" and setting.class or { setting.class }
	local methods = { setting.get, setting.set, setting.toggle }
	for _, name in ipairs(setting.needs or empty_table) do methods[#methods + 1] = name end
	local button = setting.button
	if button and button.status then methods[#methods + 1] = "Get" .. button.status end
	for _, name in ipairs(classes) do
		local class = g_Classes[name]
		if not class then return "no class " .. name end
		for _, method in pairs(methods) do
			if type(class[method]) ~= "function" then return "no " .. name .. ":" .. method end
		end
	end
	if button and button.class and not g_Classes[button.class] then return "no button class " .. button.class end
	return setting.check and setting.check()
end

-- Splits M.ALL into the working M.SETTINGS and M.disabled, logs the load banner. Runs once
-- classes are built: at ClassesBuilt on startup, at once on a code reload (Hooks.lua).
function M.Validate()
	M.SETTINGS, M.SETTINGS_BY_KEY, M.SETTINGS_BY_GETTER = {}, {}, {}
	M.disabled = table.icopy(M.hook_problems)
	local skipped = {}
	for _, setting in ipairs(M.ALL or empty_table) do
		local ok, why = M.Guard("validate " .. setting.key, Broken, setting)
		why = ok and why or not ok and "validation failed"
		if why then
			M.disabled[#M.disabled + 1] = { what = "setting " .. setting.key, why = why }
		elseif setting.dlc and not IsDlcAvailable(setting.dlc) then
			skipped[#skipped + 1] = string.format("skipped setting %s: needs DLC %s", setting.key, setting.dlc)
		else
			M.SETTINGS[#M.SETTINGS + 1] = setting
			M.SETTINGS_BY_KEY[setting.key] = setting
			if setting.get then M.SETTINGS_BY_GETTER[setting.get] = setting end
		end
	end
	local lines = { string.format("version %s on game revision %s: %d settings, %d disabled",
		tostring(CurrentModDef.version), tostring(LuaRevision), #M.SETTINGS, #M.disabled) }
	for _, entry in ipairs(M.disabled) do lines[#lines + 1] = "disabled " .. entry.what .. ": " .. entry.why end
	table.iappend(lines, skipped)
	local banner = table.concat(lines, "\n")
	if banner ~= M.banner then -- ClassesBuilt can come again with nothing changed
		M.banner = banner
		for _, line in ipairs(lines) do M.Log("%s", line) end
	end
end

M.SETTINGS, M.SETTINGS_BY_KEY, M.SETTINGS_BY_GETTER = {}, {}, {} -- until Validate


M.Is, M.View, M.Params, M.Get, M.JoinsBuilt = Is, View, Params, Get, JoinsBuilt
M.NextValue, M.SlotsClosedAfterToggle = NextValue, SlotsClosedAfterToggle
M.ApplyExtras, M.GatherSettings = ApplyExtras, GatherSettings
M.Observed = Observed -- for dev/smoke
