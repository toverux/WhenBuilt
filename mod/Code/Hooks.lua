-- When Built: the "When Built" section, the items dialog's stand-in methods and the hooks into the
-- game.

local M = WhenBuilt
local Is, View, Params, Get, JoinsBuilt = M.Is, M.View, M.Params, M.Get, M.JoinsBuilt
local ApplyExtras, GatherSettings = M.ApplyExtras, M.GatherSettings

-- Each setting's rows are built on their own: one failing leaves the others.
local function AddSections(window, site)
  local view, class = View(site)
  if not view then
    return
  end

  local section = InfopanelSection:new({
    Title = T(594802000003, "When Built"),
    Icon = M.IMAGES .. "when_built.png",
    ShowRightTitle = false,
    RolloverTitle = T(594802000004, "When Built"),
    RolloverText = T(
      594802000005,
      "Settings the building gets when construction completes. The site's own priority and on/off buttons affect construction only."
    ),
  }, window, site)

  if #M.disabled > 0 then
    InfopanelText:new({
      Text = T {
        594802000042,
        "<count> features are off: this game version changed what they use. The game log lists them.",
        count = #M.disabled,
      },
    }, InfopanelSection.__content(section, site), site)
  end

  local joins = JoinsBuilt(site)
  for _, setting in ipairs(M.SETTINGS) do
    M.row_context = setting.key .. " (" .. class.class .. ")"
    M.Guard("build " .. M.row_context, function()
      if
        setting.row
        and Is(class, setting.class)
        and (not joins or setting.whole)
        and (not setting.when or setting.when(view, class))
      then
        setting.row(window, site, view, class, setting)
      end
    end)
  end

  M.row_context = nil
end

-- The items dialog (OpenInfopanelItems) lists dataset.object:GetInfopanelSelectorItems and its
-- items call setters on dataset.object, which must be a valid object: the site stands in for the
-- building, its list comes from the building class on a View, its setters edit the settings (on
-- every site of the building when the item passes broadcast: Ctrl+click).
local function SetListEntry(key)
  return function(site, slot, value, broadcast)
    M.Broadcast(site, broadcast, function(target)
      local list = table.copy(View(target)[key] or empty_table)
      list[slot] = value or false
      Params(target)[key] = list
    end)
  end
end

local SITE_METHODS = {
  GetInfopanelSelectorItems = function(site, dataset, list)
    local view, class = View(site)
    if not view or not class.GetInfopanelSelectorItems then
      return empty_table
    end

    return class.GetInfopanelSelectorItems(view, dataset, list)
  end,
  SetTrait = function(site, idx, trait, broadcast)
    M.Broadcast(site, broadcast, function(target)
      local view, class = View(target)
      local key = "trait" .. idx

      -- The building's own SetTrait decides, refusing a trait another slot holds. It writes to the
      -- View, a stand-in made for this call, and the site keeps what it wrote.
      class.SetTrait(view, idx, trait)

      if rawget(view, key) ~= nil then
        Params(target)[key] = rawget(view, key)
      end
    end)
  end,
  SetTrainedSpecialization = function(site, specialization, broadcast)
    M.Broadcast(site, broadcast, function(target)
      Params(target).specialization = specialization
    end)
  end,
  SetCrop = SetListEntry("selected_crop"),
  SetRecipeAtSlot = SetListEntry("selected_recipes"),
  -- The recipe picker's rollover (RolloverRecipeItem) reads these; a site stores nothing.
  GetRecipeOutputAmount = function(site, amount)
    local view, class = View(site)
    return class.GetRecipeOutputAmount(view, amount)
  end,
  GetStoredResourceAmount = function()
    return 0
  end,
}

local SITE_FALLBACKS = { -- What a failing method returns.
  GetInfopanelSelectorItems = empty_table,
  GetRecipeOutputAmount = 0,
}

---- Hooks ----------------------------------------------------------------------
-- Each class method is wrapped once, by wrap(original); a code reload only swaps the hook the
-- wrapper reaches through the class global at call time, class[hook]. At startup this file runs
-- before classes are built: the methods seen here are the class's own (Init is a combined method
-- once built) and the built class is a new table. A wrapper returns the game's own result, except
-- the site's range preview, which answers in the game's place and falls back to its result; the
-- hook it calls runs under Guard. A target missing from this game leaves the hook out, logged by
-- Validate.

local function Hook(class_name, method, hook, fn, wrap)
  local class = rawget(_G, class_name)
  if type(class) ~= "table" or type(class[method]) ~= "function" then
    M.hook_problems[#M.hook_problems + 1] =
      { what = "hook " .. class_name .. "." .. method, why = "not in this game" }
    return
  end

  if not class[hook] then
    class[method] = wrap(class[method])
  end

  class[hook] = fn
end

Hook(
  "sectionConstructionSite",
  "Init",
  "WhenBuiltAddSections",
  M.Guarded("panel", AddSections),
  function(original)
    return function(window, parent, site, ...)
      local results = table.pack(original(window, parent, site, ...))
      sectionConstructionSite.WhenBuiltAddSections(window, site)
      return table.unpack(results, 1, results.n)
    end
  end
)

Hook("ConstructionSite", "Complete", "WhenBuiltApplyExtras", function(bld, params)
  M.Guard("complete (" .. bld.class .. ")", ApplyExtras, bld, params)
end, function(original)
  return function(site, ...)
    local params = site.copy_params
    local results = table.pack(original(site, ...))
    local bld = results[1]

    if params and IsValid(bld) then
      ConstructionSite.WhenBuiltApplyExtras(bld, params)
    end

    return table.unpack(results, 1, results.n)
  end
end)

-- Copying a site carries the settings set on it. The game puts the site's construction priority
-- under priority, the key the building's is applied from (Building:GatherCopyParams).
local function CopySettings(site, params)
  params.priority = nil

  for key, value in pairs(table.copy(M.Shared(site) or empty_table, true)) do
    params[key] = value
  end
end

-- The Copy button and Building:Destroy (for the rebuild) gather through GetCopyParams; the Copy
-- button works on a site too.
Hook("BaseBuilding", "GetCopyParams", "WhenBuiltGatherSettings", function(bld, params)
  if type(params) == "table" then
    M.Guard(
      "gather (" .. bld.class .. ")",
      IsKindOf(bld, "ConstructionSite") and CopySettings or GatherSettings,
      bld,
      params
    )
  end
end, function(original)
  return function(bld, ...)
    local results = table.pack(original(bld, ...))
    BaseBuilding.WhenBuiltGatherSettings(bld, results[1])

    return table.unpack(results, 1, results.n)
  end
end)

-- A range preview (HexRange) asks for GetSelectionRadiusScale, which the game answers from the
-- building class's defaults, on a site as on the construction cursor. The range stored for the
-- building (copy_params: set on the site, or carried by a copy) is what it will show: these hooks
-- answer with it, and leave the game's answer where none is stored.
local function StoredRange(value_of)
  for _, setting in ipairs(M.SETTINGS) do
    local value = setting.range and value_of(setting.key)
    if type(value) == "number" then
      return value
    end
  end
end

Hook("ConstructionSite", "GetSelectionRadiusScale", "WhenBuiltSiteRadius", function(site)
  return StoredRange(function(key)
    return Get(site, key)
  end)
end, function(original)
  return function(site, ...)
    local ok, range = M.Guard("range preview", ConstructionSite.WhenBuiltSiteRadius, site)
    if ok and range then
      return range
    end

    return original(site, ...)
  end
end)

-- Activate and RecreateCursorObj set the cursor's range from the template and draw it
-- (Construction.lua); this runs after both and redraws it.
local function CursorRange(controller)
  local params, cursor = controller.copy_params, controller.cursor_obj
  local range = params and StoredRange(function(key)
    return params[key]
  end)

  if range then
    cursor.GetSelectionRadiusScale = range
    RefreshObjHexRanges(cursor)
  end
end

for _, method in ipairs { "Activate", "RecreateCursorObj" } do
  local hook = "WhenBuiltCursorRange" .. method
  Hook(
    "ConstructionController",
    method,
    hook,
    M.Guarded("cursor range", CursorRange),
    function(original)
      return function(controller, ...)
        local results = table.pack(original(controller, ...))
        ConstructionController[hook](controller)

        return table.unpack(results, 1, results.n)
      end
    end
  )
end

-- The items dialog's methods are new on sites; the mod leaves alone one the game already defines.
for name, method in pairs(SITE_METHODS) do
  local hook = "WhenBuilt" .. name
  if ConstructionSite[name] and not ConstructionSite[hook] then
    M.hook_problems[#M.hook_problems + 1] =
      { what = "items dialog " .. name, why = "the game defines it on sites" }
  else
    if not ConstructionSite[hook] then
      ConstructionSite[name] = function(site, ...)
        return ConstructionSite[hook](site, ...)
      end
    end

    local fallback = SITE_FALLBACKS[name]
    ConstructionSite[hook] = function(...)
      local results = table.pack(M.Guard("items dialog " .. name, method, ...))
      if not results[1] then
        return fallback
      end

      return table.unpack(results, 2, results.n)
    end
  end
end

-- Validation needs built classes and the building templates (a broadcast label). At startup the
-- templates fill after DataLoaded, so it waits for ModsReloaded; a code reload runs after both.
function OnMsg.ModsReloaded()
  M.Guard("validate", M.Validate)
end
if next(BuildingTemplates) then
  M.Guard("validate", M.Validate)
end
