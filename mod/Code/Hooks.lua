-- When Built: the "When Built" section, the items dialog's stand-in methods and the hooks into
-- the game.

local M = WhenBuilt
local Is, View, Params, JoinsBuilt = M.Is, M.View, M.Params, M.JoinsBuilt
local ApplyExtras, GatherSettings = M.ApplyExtras, M.GatherSettings

local function AddSections(window, site)
	local view, _, class = View(site)
	if not view then return end
	InfopanelSection:new({
		Title = Untranslated("When Built"),
		Icon = M.SECTIONS .. "construction.png",
		ShowRightTitle = false,
		RolloverTitle = Untranslated("When Built"),
		RolloverText = Untranslated("Settings the building gets when construction completes. The construction site's own priority and pause buttons only affect construction."),
	}, window, site)
	local joins = JoinsBuilt(site)
	for _, setting in ipairs(M.SETTINGS) do
		if setting.row and Is(class, setting.class) and (not joins or setting.whole)
			and (not setting.when or setting.when(view, class)) then
			setting.row(window, site, view, class, setting)
		end
	end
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

-- Each class method is wrapped once; a code reload only swaps the hooks they call.
-- At startup this file runs before classes are built: the methods seen here are the
-- class's own (Init is a combined method once built) and the built class is a new
-- table, so the wrappers reach the hooks through the class globals at call time.
if not sectionConstructionSite.WhenBuiltAddSections then
	local original_init = sectionConstructionSite.Init
	sectionConstructionSite.Init = function(window, parent, site, ...)
		original_init(window, parent, site, ...)
		sectionConstructionSite.WhenBuiltAddSections(window, site)
	end
end
sectionConstructionSite.WhenBuiltAddSections = AddSections

if not ConstructionSite.WhenBuiltApplyExtras then
	local original_complete = ConstructionSite.Complete
	ConstructionSite.Complete = function(site, ...)
		local params = site.copy_params
		local bld = original_complete(site, ...)
		if params and IsValid(bld) then
			ConstructionSite.WhenBuiltApplyExtras(bld, params)
		end
		return bld
	end
end
ConstructionSite.WhenBuiltApplyExtras = ApplyExtras

if not BaseBuilding.WhenBuiltGatherSettings then
	local original_get = BaseBuilding.GetCopyParams
	BaseBuilding.GetCopyParams = function(bld, ...)
		local params = original_get(bld, ...)
		if not IsKindOf(bld, "ConstructionSite") then
			BaseBuilding.WhenBuiltGatherSettings(bld, params)
		end
		return params
	end
end
BaseBuilding.WhenBuiltGatherSettings = GatherSettings

for name in pairs(SITE_METHODS) do
	if not ConstructionSite["WhenBuilt" .. name] then
		ConstructionSite[name] = function(site, ...)
			return ConstructionSite["WhenBuilt" .. name](site, ...)
		end
	end
end
for name, method in pairs(SITE_METHODS) do
	ConstructionSite["WhenBuilt" .. name] = method
end
ConstructionSite.WhenBuiltView = View
ConstructionSite.WhenBuiltParams = Params -- for dev/smoke
