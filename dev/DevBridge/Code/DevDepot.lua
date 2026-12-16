-- Dev-only building template for dev/smoke: the game's Universal Depot, built from a site as other
-- mods' universal depots are (Red Horizon's Large Universal Depot).
-- The game's own builds instantly: a site of it completes as soon as it is placed. Never publish.

DefineClass.WhenBuiltDevDepot = {
  __parents = { "UniversalStorageDepot" },
  instant_build = false,
}

-- As SetupBuildingTemplateTables registers a template, without a build menu entry.
function OnMsg.BuildingTemplatesCreated()
  BuildingTemplates.WhenBuiltDevDepot =
    setmetatable({ template_name = "WhenBuiltDevDepot" }, WhenBuiltDevDepot)
end
