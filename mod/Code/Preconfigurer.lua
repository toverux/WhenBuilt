-- Preconfigurer: set a building's settings on its construction site.
--
-- Settings live in site.copy_params, the table the game's Copy button fills and
-- ConstructionSite:Complete hands to bld:ApplyCopyParams, keyed by the building's own field
-- names. SETTINGS (at the end of the panel code) declares each one: which buildings have it,
-- its row, and how it reaches the building. The panel reads every value through a View of
-- the future building; this mod applies its keys once the building's GameInit is done and
-- gathers them back into GetCopyParams, so copies keep them.

local SETTINGS, SETTINGS_BY_KEY, SETTINGS_BY_GETTER -- declared below the row builders they reference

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
		if value ~= nil then return value end
		local getter = SETTINGS_BY_GETTER[key]
		if getter and Is(class, getter.class) then
			return function(view) return view[getter.key] end
		end
		local setting = SETTINGS_BY_KEY[key]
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

-- Once GameInit is done, which resets some settings (DroneHubBase sets the radius to its
-- maximum). Each setting is applied on its own, so one failing leaves the others applied.
local function ApplySettings(bld, params, whole)
	for _, setting in ipairs(SETTINGS) do
		local value = params[setting.key]
		if value ~= nil and setting.apply ~= false and Is(bld, setting.class) and (not whole or setting.whole) then
			procall(ApplySetting, bld, setting, value)
		end
	end
	ObjModified(bld)
end

local function GatherSettings(bld, params)
	for _, setting in ipairs(SETTINGS) do
		if setting.apply ~= false and setting.gather ~= false and Is(bld, setting.class) then
			local value
			if setting.gather then value = setting.gather(bld)
			elseif setting.get then value = bld[setting.get](bld)
			else value = bld[setting.key] end
			params[setting.key] = type(value) == "table" and table.copy(value) or value
		end
	end
end

-- GameInit runs from a thread after creation. Once the building's has started, a new thread
-- queues behind the GameInits of what it created (a mechanized depot's stockpile).
-- A site completing into a part of another building (a freight station line; selecting the
-- part selects the whole) applies only what applies to the whole.
local function ApplyExtras(bld, params)
	CreateGameTimeThread(function()
		while GameInitThreads[bld] do Sleep(1) end
		CreateGameTimeThread(function()
			if not IsValid(bld) then return end
			local whole = SelectionPropagate(bld)
			if whole == bld then
				ApplySettings(bld, params)
			elseif IsKindOf(whole, "Building") then
				ApplySettings(whole, params, true)
			end
		end)
	end)
end

if not NotificationPresets.PreconfigurerBuilt then
	PlaceObj('NotificationPreset', {
		id = "PreconfigurerBuilt",
		group = "Default",
		Title = Untranslated("Construction Complete"),
		ItemText = Untranslated("<DisplayName>"),
		Image = "UI/IconsRemaster/Notifications/drone.png",
		FxAction = "UINotification",
		Expiration = 60000,
		GameTime = false,
		CloseOnRead = true,
		UpdatePeriod = 1000, -- validation drops demolished buildings, which the cycle would view as nothing
	})
end

---- Panel rows -----------------------------------------------------------------
-- Row builders take (window, site, view, class, setting) and draw like the building's own
-- infopanel controls, named beside each.

local SECTIONS = "UI/IconsRemaster/Sections/"
local IPBUTTONS = "UI/IconsRemaster/IPButtons/"

-- Vanilla slot rollovers (OpenSlot/ClosedSlot in Workplace.lua, sectionResidenceList).
local OPEN_SLOT = {
	"Icon", "UI/Infopanel/colonist_empty.tga",
	"RolloverTitle", T(4218, "Free Work Slot"),
	"RolloverText", T(4219, "Free work slot. Unemployed Workers automatically seek jobs within their Dome.<newline><newline><red>Free work slots reduce workplace performance.</red>"),
	"RolloverHint", T(7529, "<right_click> Close this work slot"),
}
local CLOSED_SLOT = {
	"Icon", "UI/Infopanel/colonist_closed.tga",
	"RolloverTitle", T(4222, "Closed Work Slot"),
	"RolloverText", T(4223, "This work slot is closed. Workers will never occupy it.<newline><newline><red>Closed work slots reduce workplace performance.</red>"),
	"RolloverHint", T(7530, "<right_click> Open this work slot"),
}
local OPEN_HOME = {
	"Icon", "UI/Infopanel/colonist_empty.png",
	"RolloverTitle", T(3976, "Free slot"),
	"RolloverText", T(4175, "A free Residential slot."),
	"RolloverHint", T(8988, "<right_click> Close this residential slot"),
}
local CLOSED_HOME = {
	"Icon", "UI/Infopanel/colonist_closed.png",
	"RolloverTitle", T(4176, "Closed slot"),
	"RolloverText", T(4177, "This slot is closed. Colonists will never occupy it."),
	"RolloverHint", T(8990, "<right_click> Open this residential slot"),
}

-- Button icons are two-column sprites (idle, rollover) drawn with their own hex.
local function SetButtonIcon(row, icon)
	row:SetIconBack("")
	row:SetIcon(icon)
	row.idIcon:SetColumns(2)
	row.idIcon:SetColumn(1)
end

local function YesNo(value)
	return value and T(1138, "Yes") or T(1139, "No")
end

-- A clickable row; row.update(self, view) draws it from a fresh View, row.change(step, win)
-- edits the settings (step 1 on left click, -1 on right click; win is the row).
local function AddRow(parent, site, row)
	g_Classes[row.class or "InfopanelActiveSection"]:new({
		TitleHAlign = row.title_align or "center",
		RolloverHint = row.hint,
		OnContextUpdate = function(self) row.update(self, (View(site))) end,
		OnActivate = function(self) row.change(1, self) ObjModified(site) end,
		OnAltActivate = function(self, context, gamepad)
			if not gamepad then row.change(-1, self) ObjModified(site) end
		end,
	}, parent, site):OnContextUpdate(site)
end

-- A row cycling the setting through its values.
local function AddCycleRow(window, site, setting, row)
	row.change = function(step)
		Params(site)[setting.key] = NextValue(setting, View(site)[setting.key], step)
	end
	AddRow(window, site, row)
end

local function NotifyRow(window, site, view, class, setting)
	AddCycleRow(window, site, setting, {
		title_align = "left",
		hint = Untranslated("<left_click> Toggle"),
		update = function(self, view)
			self:SetIcon(SECTIONS .. "attention.png")
			self:SetIconBack(SECTIONS .. (view.notify and "ip_sections_on.png" or "ip_sections_base.png"))
			self:SetTitle(Untranslated("Notify When Built"))
			self:SetTitleRight(YesNo(view.notify))
			self:SetRolloverTitle(Untranslated("Notify When Built"))
			self:SetRolloverText(Untranslated("Show a notification when construction completes. Click it to view the building."))
		end,
	})
end

-- As the building's priority button (ipBuilding).
local function PriorityRow(window, site, view, class, setting)
	AddCycleRow(window, site, setting, {
		title_align = "left",
		hint = Untranslated("<left_click> Increase priority <right_click> Decrease priority"),
		update = function(self, view)
			local name = GetBuildingPriorityName(view.priority)
			SetButtonIcon(self, IPBUTTONS .. (({ "normal_priority.png", "high_priority.png" })[view.priority] or "urgent_priority.png"))
			self:SetTitle(T(172, "Priority"))
			self:SetTitleRight(name)
			self:SetRolloverTitle(Untranslated("Priority When Built"))
			self:SetRolloverText(Untranslated{"Priority affects how often the building is serviced by Drones and which buildings stop first when a grid runs short.<newline><newline>Priority when built:<right><em><name></em>", name = name})
		end,
	})
end

-- A building's top-bar toggle button (InfopanelButton) as a row: the button's own class
-- gives its static look (setting.button.class), its OnContextUpdate and the building's
-- <toggle>_Update its state. setting.button.status names the status getter (Get<status>)
-- shown on the right, else On/Off. Texts get the status and the value as parameters: a View
-- is a plain table, which text tags do not read.
local function ButtonRow(window, site, view, class, setting)
	local button = setting.button
	local vanilla = button.class and g_Classes[button.class]
	AddCycleRow(window, site, setting, {
		title_align = "left",
		hint = Untranslated("<left_click> Toggle"),
		update = function(self, view)
			local value = view[setting.key]
			local status = button.status and view["Get" .. button.status](view)
				or value and T(471481748053, "On") or T(561095844673, "Off")
			self:SetIcon(vanilla and vanilla.Icon or "")
			self:SetRolloverTitle(button.title or vanilla.RolloverTitle)
			self:SetRolloverText(T{button.text or vanilla.RolloverText, [button.status or ""] = status, [setting.key] = value})
			if vanilla and vanilla.OnContextUpdate ~= InfopanelButton.OnContextUpdate then
				vanilla.OnContextUpdate(self, view)
			end
			local update = view[setting.toggle .. "_Update"]
			if update then update(view, self) end
			SetButtonIcon(self, self.idIcon:GetImage()) -- the row keeps its icon on idIcon
			self:SetRolloverHint(Untranslated("<left_click> Toggle"))
			self:SetTitle(self:GetRolloverTitle())
			self:SetTitleRight(status)
		end,
	})
end

-- A row drawn like the dome's own policy rows (sectionDome): setting.looks[value] =
-- { icon, back, title, color }, setting.title and setting.text its rollover.
local function PolicyRow(window, site, view, class, setting)
	AddCycleRow(window, site, setting, {
		hint = Untranslated("<left_click> Change"),
		update = function(self, view)
			local look = setting.looks[view[setting.key]]
			self:SetIcon(SECTIONS .. look[1])
			self:SetIconBack(SECTIONS .. look[2])
			self:SetTitle(look[3])
			self:SetRolloverImageColor(look[4], true)
			self:SetRolloverTitle(setting.title)
			self:SetRolloverText(setting.text)
		end,
	})
end

-- As the depot's storage row (sectionStorageRow), drawn by the depot's own functions.
local function StorageModeRow(window, site, view, class, setting)
	local res = view.storable_resources[1] -- as MechanizedDepot:GameInit sets resource
	AddCycleRow(window, site, setting, {
		title_align = "left",
		hint = Untranslated("<left_click> Next storage mode <right_click> Previous storage mode"),
		update = function(self, view)
			self:SetIcon(view:GetResAcceptIcon(res))
			self:SetIconBack(SECTIONS .. "ip_sections_base.png")
			self:SetTitle(Resources[res].display_name)
			self:SetRolloverTitle(Resources[res].display_name)
			self:SetRolloverText(view:ResourceRolloverText(res))
		end,
	})
end

-- As the building's Heavy Workload row (sectionWorkshifts).
local function OvertimeRow(window, site, view, class, setting)
	AddRow(window, site, {
		title_align = "left",
		hint = Untranslated("<left_click> Toggle Heavy Workload"),
		update = function(self, view)
			local forbidden = ActiveLaws.Policy_HeavyWorkload_Protection
			local on = view.overtime and not forbidden
			self:SetIcon("UI/InfopanelRemaster/infopanel_workshift_time.png")
			self.idIcon:SetColumns(2)
			self.idIcon:SetRows(2)
			self.idIcon:SetColumn(1)
			self.idIcon:SetRow(on and 2 or 1)
			self:SetTitle(T(701688904107, "Heavy Workload"))
			self:SetTitleRight(forbidden and T(8884, "Forbidden") or on and T(471481748053, "On") or T(561095844673, "Off"))
			self:SetRolloverTitle(T(701688904107, "Heavy Workload"))
			self:SetRolloverText(Untranslated("Working on a <em>Heavy Workload</em> increases worker performance but inflicts <em>Sanity</em> and <em>Health</em> penalties on them."))
		end,
		change = function(step)
			if step > 0 and not ActiveLaws.Policy_HeavyWorkload_Protection then
				Params(site).overtime = not View(site).overtime
			end
		end,
	})
end

-- Worker or trainee slot icons in a sectionWorkshiftsRow's idWorkers strip (UIWorkshiftUpdate).
local function UpdateSlots(row, site, view, key, shift, max, shift_closed)
	local slots = row.idWorkers
	if #slots ~= max then
		slots:DeleteChildren()
		for i = 1, max do
			local person = XTemplateSpawn("InfopanelPerson", slots)
			person.OnPress = empty_func
			person.OnAltPress = function()
				local closed = table.copy(View(site)[key] or empty_table)
				closed[shift] = SlotsClosedAfterToggle(closed[shift] or 0, i, max)
				Params(site)[key] = closed
				ObjModified(site)
			end
		end
		slots:ResolveRelativeFocusOrder()
	end
	slots:SetVisible(not shift_closed)
	local open = max - ((view[key] or empty_table)[shift] or 0)
	for i, person in ipairs(slots) do
		SetObjPropertyList(person, i <= open and OPEN_SLOT or CLOSED_SLOT)
	end
end

local function ToggleShift(site, shift)
	local view = View(site)
	local closed = table.copy(view.closed_shifts)
	if view.active_shift > 0 then -- single-shift buildings move their shift
		Params(site).active_shift = shift
		for i = 1, view.max_shifts do closed[i] = i ~= shift end
	else
		closed[shift] = not closed[shift]
	end
	Params(site).closed_shifts = closed
end

-- As the building's Work Shifts rows (UIWorkshiftUpdate), with their worker or trainee slots
-- (closed_workplaces, closed_visitor_slots).
local function ShiftRows(window, site, view, class, setting)
	local workplace = IsKindOf(class, "Workplace") and view.max_workers > 0
	local training = IsKindOf(class, "TrainingBuilding") and view.max_visitors > 0
	local slots_key = workplace and "closed_workplaces" or training and "closed_visitor_slots"
	for shift = 1, view.max_shifts do
		AddRow(window, site, {
			class = "sectionWorkshiftsRow",
			hint = Untranslated("<left_click> Toggle work shift"),
			update = function(self, view)
				-- Night Shift Protection bans the night shift of colonist-staffed buildings.
				local banned = shift == 3 and ActiveLaws.Policy_NightWork_Protection
					and (workplace and view.automation == 0 or training)
				self.FoldWhenHidden = true
				self:SetVisible(not banned)
				local closed = view.closed_shifts[shift]
				local single_shift = view.active_shift > 0
				self:SetRolloverTitle(ShiftNames[shift])
				self:SetRolloverText(Untranslated(single_shift and "The shift this single-shift building works when construction completes."
					or slots_key and "Work shift state when construction completes. Right-click a slot to close or open it."
					or "Work shift state when construction completes."))
				if closed then
					self:SetIcon(SECTIONS .. "workshifts_stop.tga")
					self:SetTitle(workplace and single_shift and T(130, "N/A") or slots_key and T(7359, "Stopped Work Shift")
						or T{6771, "<red>OFF</red>", red = TLookupTag("<infopanel_red>"), ["/red"] = TLookupTag("</infopanel_red>")})
				else
					self:SetIcon(SECTIONS .. "workshifts_active.tga")
					self:SetTitle(slots_key and ""
						or T{6772, "<green>ON</green>", green = TLookupTag("<infopanel_green>"), ["/green"] = TLookupTag("</infopanel_green>")})
				end
				self:SetTitleRight("")
				UpdateSlots(self, site, view, slots_key, shift,
					workplace and view.max_workers or training and view.max_visitors or 0, closed)
			end,
			change = function(step) if step > 0 then ToggleShift(site, shift) end end,
		})
	end
end

-- As the building's Residents section (sectionResidence, sectionResidenceList).
local function ResidenceSection(window, site, view, class, setting)
	local capacity = view.capacity
	local section = InfopanelSection:new({
		Title = T(702480492408, "Residents"),
		Icon = SECTIONS .. "colonist.png",
		TitleHAlign = "stretch",
		RolloverTitle = Untranslated("Residents When Built"),
		RolloverText = Untranslated("Residential slots open when construction completes. Right-click a slot to close or open it."),
	}, window, site)
	local list = XWindow:new({ HAlign = "center", LayoutMethod = "HWrap" }, InfopanelSection.__content(section, site), site)
	local function closed() return Get(site, setting.key, 0) end
	for i = 1, capacity do
		InfopanelPerson:new({
			OnPress = empty_func,
			OnAltPress = function()
				local count = SlotsClosedAfterToggle(closed(), i, capacity)
				Params(site)[setting.key] = count > 0 and count or nil
				ObjModified(site)
			end,
		}, list)
	end
	section.OnContextUpdate = function(self)
		local open = capacity - closed()
		self:SetTitleRight(Untranslated(open .. " / " .. capacity))
		for i, person in ipairs(list) do
			SetObjPropertyList(person, i <= open and OPEN_HOME or CLOSED_HOME)
		end
	end
	section:OnContextUpdate(site)
end

-- As the building's Service area section (customTriboelectricScrubber, sectionServiceArea);
-- setting.range(view, class) gives min, max.
local function RangeSection(window, site, view, class, setting)
	local min, max = setting.range(view, class)
	local section = InfopanelSection:new({
		Title = T(994862568830, "Service area"),
		TitleRight = Untranslated(tostring(view[setting.key])),
		Icon = SECTIONS .. "facility.png",
		RolloverTitle = Untranslated("Service Area When Built"),
		RolloverText = Untranslated("Range the building gets when construction completes, in hexes."),
	}, window, site)
	local slider = InfopanelSlider:new({
		OnScroll = function(self, scroll)
			Params(site)[setting.key] = scroll
			section:SetTitleRight(Untranslated(tostring(scroll)))
		end,
	}, InfopanelSection.__content(section, site), site)
	slider:SetScrollRange(min, max)
	slider:SetScroll(view[setting.key])
end

-- Picker rows open the game's items dialog with the site as its object (see SITE_METHODS).
local function AddPickerRow(window, site, idx, hint, update)
	AddRow(window, site, {
		title_align = "left",
		hint = hint,
		update = update,
		change = function(step, win) if step > 0 then OpenInfopanelItems(site, win, idx) end end,
	})
end

-- As the building's trait slots (sectionTraits).
local function TraitRows(window, site, view)
	for n = 1, view.max_traits do
		AddPickerRow(window, site, n, Untranslated("<left_click> Change"), function(self, view)
			local trait_id = view["trait" .. n]
			local trait = TraitPresets[trait_id]
			self:SetIcon(SECTIONS .. "traits.png")
			self:SetTitle(trait_id == "auto" and T{7421, "Trait: <trait_name>", trait_name = T(669, "Auto")}
				or trait and T{7421, "Trait: <trait_name>", trait_name = trait.display_name} or T(7422, "Select a Trait"))
			self:SetRolloverTitle(Untranslated("Trait When Built"))
			self:SetRolloverText(T(257506711483, "Select a trait that is affected by this building."))
		end)
	end
end

local CROP_SLOTS = 3 -- sectionCrop's slot count

-- As the farm's crop slots (sectionCrop, UICropUpdate).
local function CropRows(window, site)
	for n = 1, CROP_SLOTS do
		AddPickerRow(window, site, n, Untranslated("<left_click> Select crop"), function(self, view)
			local crop = CropPresets[view.selected_crop[n]]
			self:SetIcon(crop and crop.icon or "UI/IconsRemaster/Buildings/crops_empty.tga")
			self.idIcon:SetColumns(2)
			self:SetTitle(crop and crop.DisplayName or T(6864, "None"))
			self:SetRolloverTitle(Untranslated("Crop When Built"))
			self:SetRolloverText(crop and crop.Desc or Untranslated("The farm plants its crops in order, one at a time."))
		end)
	end
end

-- As the building's recipe slots (sectionRecipeProductionBuilding, UIRecipeSlotUpdate).
local function RecipeRows(window, site, view)
	for slot, slot_def in ipairs(view.RecipeSlots) do
		local recipes = view:GetRecipes(slot_def.id)
		if recipes and next(recipes) then
			AddPickerRow(window, site, slot, T(342026793024, "<left_click> Select new recipe"), function(self, view)
				local recipe = ResourceProductionRecipes[view.selected_recipes[slot]]
				local slot_name = slot_def.display_name
				self:SetIcon(recipe and ((recipe.Icon or "") ~= "" and recipe.Icon or "UI/IconsRemaster/Meals/meal_placeholder.png")
					or "UI/InfopanelRemaster/ip_recipe_add.tga")
				self.idIcon:SetColumns(recipe and 2 or 1)
				self:SetTitle(recipe and recipe.DisplayName or (slot_name or "") ~= ""
					and T{195128034728, "Choose <slot_name> recipe", slot_name = slot_name} or T(811000765360, "Choose a recipe"))
				self:SetRolloverTitle(Untranslated("Recipe When Built"))
				self:SetRolloverText(recipe and recipe.Description or Untranslated("The building produces its recipes in order."))
			end)
		end
	end
end

-- As the university's Training row (customMartianUniversity).
local function SpecializationRow(window, site)
	AddPickerRow(window, site, 1, Untranslated("<left_click> Change"), function(self, view)
		local specialization = const.ColonistSpecialization[view.specialization]
		self:SetIcon(SECTIONS .. "traits.png")
		self:SetTitle(T(440284296071, "Training"))
		self:SetTitleRight(specialization and specialization.display_name or T(669, "Auto"))
		self:SetRolloverTitle(T(240, "Specialization"))
		self:SetRolloverText(Untranslated("The specialization graduates gain."))
	end)
end

---- Settings -------------------------------------------------------------------
-- One entry per copy_params key, in panel order:
--   key       the building's field (or a key the game's ApplyCopyParams reads)
--   class     the buildings that have it; when(view, class) narrows it
--   row       the row builder, or none for a key another row edits
--   values    the cycle of values a click steps through (default: booleans)
--   get, set  the building's own getter and setter method names, when the value is not a field
--   toggle    the building's own method stepping the value, used to apply it
--   apply     apply(bld, value) when no single setter does; false: the game applies it
--   gather    gather(bld) for GetCopyParams (default: get, or the field); false: copies leave it
--   initial   initial(view, class): the value the building sets itself in Init or GameInit
--   whole     also set from a site joining a built building as a part of it

local PRIORITIES, BIRTH_POLICIES = {}, {}
for priority = 1, const.MaxBuildingPriority do PRIORITIES[priority] = priority end
for policy = 0, BirthPolicy.MAX - 1 do BIRTH_POLICIES[#BIRTH_POLICIES + 1] = policy end
local SCHOOLS = { "SchoolBase", "SanatoriumBase" }

SETTINGS = {
	{ key = "notify", class = "Building", row = NotifyRow, gather = false, whole = true,
		apply = function(bld, value) if value then AddObjectToNotification(bld, nil, "PreconfigurerBuilt") end end },
	{ key = "priority", class = "Building", apply = false, row = PriorityRow,
		when = function(view) return view.prio_button end,
		values = PRIORITIES },
	{ key = "ui_working", class = "Building", apply = false, row = ButtonRow,
		when = function(view) return view.on_off_button end,
		toggle = "ToggleWorking",
		button = { title = T(627191661712, "Turn On/Off"), status = "UIWorkingStatus",
			text = T(382329017655, "Buildings that are turned off do not function and never consume Power or resources.<newline><newline>Current status:<right><em><UIWorkingStatus></em>") } },
	{ key = "working", class = "Building", apply = false, -- what working-dependent getters read
		initial = function(view) return view.ui_working end },
	{ key = "specialist_enforce_mode", class = "Workplace", row = ButtonRow,
		when = function(view) return view.max_workers > 0 end,
		toggle = "ToggleSpecialistEnforce", button = { class = "sectionWorkplace" } },
	{ key = "filter_residents", class = "HotelBase", row = ButtonRow,
		values = { "Everyone", "Tourists" }, toggle = "ToggleTouristOnly",
		button = { title = T(129927784288, "Tourist Restrictions On/Off"), status = "UITouristOnlyStatus",
			text = T(178777171911, "Buildings that only accept Tourists won't allow other Colonists to take residence.<newline><newline>Accepting:<right><em><UITouristOnlyStatus></em>") } },
	{ key = "transport_mode", class = "ShuttleHubBase", apply = false, row = ButtonRow,
		values = { "all", "cargo", "people" }, toggle = "ToggleTransportMode",
		button = { title = T(11423, "Toggle Transport Mode"), status = "UITransportModeCurrentStatus",
			text = T(11499, "Set Shuttles from this Hub to transport resources, Colonists or both.<newline><newline>Current status:<right><em><UITransportModeCurrentStatus></em>") } },
	{ key = "opened", class = "StirlingGeneratorBase", row = ButtonRow,
		toggle = "ToggleOpenedState", button = { class = "customStirlingGenerator", status = "UIOpenStatus" } },
	-- MechanizedDepot keeps this on a stockpile it creates in Init, out of a View's reach.
	{ key = "user_include_in_lrt", class = { "StorageDepot", "Elevator" }, row = ButtonRow,
		set = "SetLRTService", toggle = "ToggleLRTService",
		button = { title = T(11254, "Shuttle Access"),
			text = T(11233, "Storages with forbidden Shuttle Access are never serviced by Shuttles.<newline><newline>Current status:<right><em><on_off(user_include_in_lrt)></em>") } },
	{ key = "storage_mode", class = "MechanizedDepot", row = StorageModeRow,
		values = { "store", "stockpile", "remove" }, get = "GetStorageMode", set = "SetStorageMode",
		initial = function(view, class) return class.GetStorageMode(view) end },
	{ key = "birth_policy", class = "Dome", row = PolicyRow,
		values = BIRTH_POLICIES, toggle = "CycleBirthPolicy",
		title = T(8728, "Birth Control Policy"),
		text = Untranslated("Birth policy the Dome gets when construction completes. Colonists at high comfort will have children if births are allowed."),
		looks = {
			[BirthPolicy.Enabled] = { "birth_on.png", "ip_sections_on.png", T(8726, "Births are allowed"), "green" },
			[BirthPolicy.Limited] = { "birth_limit.png", "ip_sections_limit", T(13754, "Births are forbidden when full"), "yellow" },
			[BirthPolicy.Forbidden] = { "birth_off.png", "ip_sections_off.png", T(8727, "Births are forbidden"), "red" },
		} },
	{ key = "accept_colonists", class = "Dome", row = PolicyRow,
		toggle = "ToggleAcceptColonists",
		title = T(364, "Immigration Policy"),
		text = Untranslated("Whether the Dome accepts new Colonists when construction completes."),
		looks = {
			[true] = { "accept_colonists_on.png", "ip_sections_on", T(8735, "Accepts Colonists"), "green" },
			[false] = { "accept_colonists_off.png", "ip_sections_off", T(8736, "Quarantined"), "red" },
		} },
	{ key = "allow_work_in_connected", class = "Dome", row = PolicyRow,
		toggle = "ToggleWorkInConnected",
		title = Dome.GetUIWorkInConnectedText(),
		text = Untranslated("Whether residents may work in connected Domes when construction completes."),
		looks = {
			[true] = { "work_in_connected_domes_on.png", "ip_sections_on.png", Dome.GetUIWorkInConnectedText(), "green" },
			[false] = { "work_in_connected_domes_off.png", "ip_sections_off", Dome.GetUIWorkInConnectedText(), "red" },
		} },
	{ key = "allow_service_in_connected", class = "Dome", row = PolicyRow,
		toggle = "ToggleServiceInConnected",
		title = Dome.GetUIServiceInConnectedText(),
		text = Untranslated("Whether residents may use services in connected Domes when construction completes."),
		looks = {
			[true] = { "service_in_connected_domes_on.png", "ip_sections_on", Dome.GetUIServiceInConnectedText(), "green" },
			[false] = { "service_in_connected_domes_off.png", "ip_sections_off", Dome.GetUIServiceInConnectedText(), "red" },
		} },
	{ key = "trait1", class = SCHOOLS, row = TraitRows },
	{ key = "trait2", class = SCHOOLS },
	{ key = "trait3", class = SCHOOLS },
	{ key = "selected_crop", class = "FarmBase", row = CropRows,
		when = function(view) return view:ShowCropSelector() end,
		initial = function(view) -- FarmBase:GameInit plants the first available crop
			for _, crop_id in ipairs(view:GetCropsAvailable()) do
				if IsCropAvailable(crop_id) then return { crop_id } end
			end
			return {}
		end,
		apply = function(bld, value)
			for slot = 1, CROP_SLOTS do bld:SetCrop(slot, value[slot] or false) end
		end },
	{ key = "selected_recipes", class = "RecipeProductionBuilding", row = RecipeRows,
		initial = function(view) -- RecipeProductionBuilding:GameInit
			for slot, slot_def in ipairs(view.RecipeSlots) do
				local recipes = view:GetRecipes(slot_def.id)
				if recipes and next(recipes) then return { [slot] = recipes[1].id } end
			end
			return {}
		end,
		apply = function(bld, value)
			for slot = 1, #bld.RecipeSlots do bld:SetRecipeAtSlot(slot, value[slot] or false) end
		end },
	{ key = "training_policy", class = "MartianUniversityBase", row = PolicyRow,
		values = { "auto train", "train as needed" }, toggle = "CycleTrainPolicy",
		title = T(277137283475, "Training Mode"),
		text = Untranslated("Training mode the University gets when construction completes."),
		looks = {
			["auto train"] = { "train.png", "ip_sections_on.png", T(897843150643, "Train specialists continuously"), "green" },
			["train as needed"] = { "train_as_needed.png", "ip_sections_limit.png", T(657118553938, "Train specialists when needed"), "yellow" },
		} },
	{ key = "specialization", class = "MartianUniversityBase", row = SpecializationRow,
		set = "SetTrainedSpecialization" },
	{ key = "closed_residence_slots", class = "Residence", apply = false, row = ResidenceSection,
		when = function(view) return view.capacity > 0 end },
	{ key = "overtime", class = "Workplace", row = OvertimeRow,
		when = function(view) return view.max_workers > 0 end,
		toggle = "ToggleOvertime" },
	{ key = "closed_shifts", class = "ShiftsBuilding", apply = false, row = ShiftRows,
		initial = function(view) -- ShiftsBuilding:GameInit
			local closed = {}
			for shift = 1, view.max_shifts do
				closed[shift] = not view:IsShiftEnabledByDefault(shift)
					or view.active_shift > 0 and view.active_shift ~= shift
			end
			return closed
		end },
	{ key = "closed_visitor_slots", class = "TrainingBuilding",
		apply = function(bld, value)
			for shift, closed in pairs(value) do
				if closed > 0 and not bld:IsClosedShift(shift) then bld:ClosePositions(shift, bld.max_visitors - closed + 1) end
			end
		end },
	{ key = "UIRange", class = "UIRangeBuilding", row = RangeSection,
		range = function(view, class)
			local meta = class:GetPropertyMetadata("UIRange")
			return meta.min, meta.max
		end,
		when = function(view, class)
			local meta = class:GetPropertyMetadata("UIRange")
			return meta and meta.min < meta.max
		end,
		apply = function(bld, value) -- SetUIRange only acts on the selected building
			if value == bld.UIRange then return end
			bld:OnPreChangeRange(value)
			bld.UIRange = value
			bld:OnPostChangeRange()
		end },
	{ key = "UIWorkRadius", class = "DroneControl", row = RangeSection,
		when = function(view) return view.show_service_area end,
		range = function(view) return view.service_area_min, view.service_area_max end,
		initial = function(view, class) -- DroneHubBase:GameInit opens hubs at their maximum
			if IsKindOf(class, "DroneHubBase") then return view.service_area_max end
		end,
		set = "SetUIWorkRadius",
		gather = function(bld) return bld.work_radius end }, -- UIWorkRadius is not saved
}
SETTINGS_BY_KEY, SETTINGS_BY_GETTER = {}, {}
for _, setting in ipairs(SETTINGS) do
	SETTINGS_BY_KEY[setting.key] = setting
	if setting.get then SETTINGS_BY_GETTER[setting.get] = setting end
end

local function AddSections(window, site)
	local view, _, class = View(site)
	if not view then return end
	InfopanelSection:new({
		Title = Untranslated("When Built"),
		Icon = SECTIONS .. "construction.png",
		ShowRightTitle = false,
		RolloverTitle = Untranslated("When Built"),
		RolloverText = Untranslated("Settings the building gets when construction completes. The construction site's own priority and pause buttons only affect construction."),
	}, window, site)
	local joins = JoinsBuilt(site)
	for _, setting in ipairs(SETTINGS) do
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

---- Hooks ----------------------------------------------------------------------

-- Each class method is wrapped once; a code reload only swaps the hooks they call.
-- At startup this file runs before classes are built: the methods seen here are the
-- class's own (Init is a combined method once built) and the built class is a new
-- table, so the wrappers reach the hooks through the class globals at call time.
if not sectionConstructionSite.PreconfigurerAddSections then
	local original_init = sectionConstructionSite.Init
	sectionConstructionSite.Init = function(window, parent, site, ...)
		original_init(window, parent, site, ...)
		sectionConstructionSite.PreconfigurerAddSections(window, site)
	end
end
sectionConstructionSite.PreconfigurerAddSections = AddSections

if not ConstructionSite.PreconfigurerApplyExtras then
	local original_complete = ConstructionSite.Complete
	ConstructionSite.Complete = function(site, ...)
		local params = site.copy_params
		local bld = original_complete(site, ...)
		if params and IsValid(bld) then
			ConstructionSite.PreconfigurerApplyExtras(bld, params)
		end
		return bld
	end
end
ConstructionSite.PreconfigurerApplyExtras = ApplyExtras

if not BaseBuilding.PreconfigurerGatherSettings then
	local original_get = BaseBuilding.GetCopyParams
	BaseBuilding.GetCopyParams = function(bld, ...)
		local params = original_get(bld, ...)
		if not IsKindOf(bld, "ConstructionSite") then
			BaseBuilding.PreconfigurerGatherSettings(bld, params)
		end
		return params
	end
end
BaseBuilding.PreconfigurerGatherSettings = GatherSettings

for name in pairs(SITE_METHODS) do
	if not ConstructionSite["Preconfigurer" .. name] then
		ConstructionSite[name] = function(site, ...)
			return ConstructionSite["Preconfigurer" .. name](site, ...)
		end
	end
end
for name, method in pairs(SITE_METHODS) do
	ConstructionSite["Preconfigurer" .. name] = method
end
ConstructionSite.PreconfigurerView = View
ConstructionSite.PreconfigurerParams = Params -- for dev/smoke
