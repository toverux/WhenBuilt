-- Builds the When Built rows for a site of every building template, off screen, and lists
-- the templates whose rows recorded a failure (tools/game.sh smoke runs it after check.lua).
local failures, count = {}, 0
for id in sorted_pairs(BuildingTemplates) do
	local ok, site = pcall(PlaceConstructionSite, UICity, id, point(150000, 470000), 0)
	if ok and IsValid(site) then
		count = count + 1
		local before = table.copy(WhenBuilt.failures)
		local window = XWindow:new({}, terminal.desktop)
		sectionConstructionSite.WhenBuiltAddSections(window, site)
		window:delete()
		DoneObject(site)
		for context, n in pairs(WhenBuilt.failures) do
			if n ~= before[context] then failures[#failures + 1] = id .. ": " .. context end
		end
	end
end
return (#failures == 0 and "PASS" or "FAIL") .. " panels of " .. count .. " sites"
	.. (#failures > 0 and "\n" .. table.concat(failures, "\n") or "")
