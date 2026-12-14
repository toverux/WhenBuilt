-- When Built: the "When Built" section, the items dialog's stand-in methods and the hooks into
-- the game.

local M = WhenBuilt
local Is, View, Params, JoinsBuilt = M.Is, M.View, M.Params, M.JoinsBuilt
local ApplyExtras, GatherSettings = M.ApplyExtras, M.GatherSettings

-- Each setting's rows are built on their own: one failing leaves the others.
local function AddSections(window, site)
	local view, _, class = View(site)
	if not view then return end
	local section = InfopanelSection:new({
		Title = T(594802000003, "When Built"),
		Icon = M.IMAGES .. "when_built.png",
		ShowRightTitle = false,
		RolloverTitle = T(594802000004, "When Built"),
		RolloverText = T(594802000005, "Settings the building gets when construction completes. The construction site's own priority and pause buttons only affect construction."),
	}, window, site)
	if #M.disabled > 0 then
		InfopanelText:new({
			Text = T{594802000042, "<count> settings are off: this game version changed what they use. The game log lists them.", count = #M.disabled},
		}, InfopanelSection.__content(section, site), site)
	end
	local joins = JoinsBuilt(site)
	for _, setting in ipairs(M.SETTINGS) do
		M.row_context = setting.key .. " (" .. class.class .. ")"
		M.Guard("build " .. M.row_context, function()
			if setting.row and Is(class, setting.class) and (not joins or setting.whole)
				and (not setting.when or setting.when(view, class)) then
				setting.row(window, site, view, class, setting)
			end
		end)
	end
	M.row_context = nil
end

-- The items dialog (OpenInfopanelItems) lists dataset.object:GetInfopanelSelectorItems and its
-- items call setters on dataset.object, which must be a valid object: the site stands in for
-- the building, its list comes from the building class on a View, its setters edit the settings.
local function SetListEntry(key)
	return function(site, slot, value)
		local list = table.copy(View(site)[key] or empty_table)
		list[slot] = value or false
		Params(site)[key] = list
		ObjModified(site)
	end
end

local SITE_METHODS = {
	GetInfopanelSelectorItems = function(site, dataset, list)
		local view, _, class = View(site)
		if not view or not class.GetInfopanelSelectorItems then return empty_table end
		return class.GetInfopanelSelectorItems(view, dataset, list)
	end,
	SetTrait = function(site, idx, trait) Params(site)["trait" .. idx] = trait ObjModified(site) end,
	SetTrainedSpecialization = function(site, specialization) Params(site).specialization = specialization ObjModified(site) end,
	SetCrop = SetListEntry("selected_crop"),
	SetRecipeAtSlot = SetListEntry("selected_recipes"),
}
local SITE_FALLBACKS = { GetInfopanelSelectorItems = empty_table } -- what a failing method returns

---- Hooks ----------------------------------------------------------------------
-- Each class method is wrapped once, by wrap(original); a code reload only swaps the hook the
-- wrapper reaches through the class global at call time, class[hook]. At startup this file
-- runs before classes are built: the methods seen here are the class's own (Init is a
-- combined method once built) and the built class is a new table. A wrapper returns the
-- game's own result; the hook it calls runs under Guard. A target missing from this game
-- leaves the hook out, logged by Validate.

local function Hook(class_name, method, hook, fn, wrap)
	local class = rawget(_G, class_name)
	if type(class) ~= "table" or type(class[method]) ~= "function" then
		M.hook_problems[#M.hook_problems + 1] = { what = "hook " .. class_name .. "." .. method, why = "not in this game" }
		return
	end
	if not class[hook] then class[method] = wrap(class[method]) end
	class[hook] = fn
end

Hook("sectionConstructionSite", "Init", "WhenBuiltAddSections", M.Guarded("panel", AddSections), function(original)
	return function(window, parent, site, ...)
		local results = table.pack(original(window, parent, site, ...))
		sectionConstructionSite.WhenBuiltAddSections(window, site)
		return table.unpack(results, 1, results.n)
	end
end)

Hook("ConstructionSite", "Complete", "WhenBuiltApplyExtras", function(bld, params)
	M.Guard("complete (" .. bld.class .. ")", ApplyExtras, bld, params)
end, function(original)
	return function(site, ...)
		local params = site.copy_params
		local results = table.pack(original(site, ...))
		local bld = results[1]
		if params and IsValid(bld) then ConstructionSite.WhenBuiltApplyExtras(bld, params) end
		return table.unpack(results, 1, results.n)
	end
end)

-- The Copy button and Building:Destroy (for the rebuild) gather through GetCopyParams.
Hook("BaseBuilding", "GetCopyParams", "WhenBuiltGatherSettings", function(bld, params)
	if type(params) == "table" and not IsKindOf(bld, "ConstructionSite") then
		M.Guard("gather (" .. bld.class .. ")", GatherSettings, bld, params)
	end
end, function(original)
	return function(bld, ...)
		local results = table.pack(original(bld, ...))
		BaseBuilding.WhenBuiltGatherSettings(bld, results[1])
		return table.unpack(results, 1, results.n)
	end
end)

-- The items dialog's methods are new on sites; one the game already defines is left alone.
for name, method in pairs(SITE_METHODS) do
	local hook = "WhenBuilt" .. name
	if ConstructionSite[name] and not ConstructionSite[hook] then
		M.hook_problems[#M.hook_problems + 1] = { what = "items dialog " .. name, why = "the game defines it on sites" }
	else
		if not ConstructionSite[hook] then
			ConstructionSite[name] = function(site, ...) return ConstructionSite[hook](site, ...) end
		end
		local fallback = SITE_FALLBACKS[name]
		ConstructionSite[hook] = function(...)
			local results = table.pack(M.Guard("items dialog " .. name, method, ...))
			if not results[1] then return fallback end
			return table.unpack(results, 2, results.n)
		end
	end
end

ConstructionSite.WhenBuiltView = View
ConstructionSite.WhenBuiltParams = Params -- for dev/smoke

-- Validation needs built classes: at startup it waits for ClassesBuilt; a code reload runs
-- after, on classes already built (they hold __ancestors).
function OnMsg.ClassesBuilt() M.Validate() end
if rawget(g_Classes.ConstructionSite or empty_table, "__ancestors") then M.Validate() end
