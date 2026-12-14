-- Builds the When Built rows for a site of every building template, off screen, and lists
-- the templates whose rows raise an error (tools/game.sh smoke runs it after check.lua).
local failures, count = {}, 0
for id, template in sorted_pairs(BuildingTemplates) do
	local ok, site = pcall(PlaceConstructionSite, UICity, id, point(150000, 470000), 0)
	if ok and IsValid(site) then
		count = count + 1
		local window = XWindow:new({}, terminal.desktop)
		local built, err = pcall(sectionConstructionSite.PreconfigurerAddSections, window, site)
		if not built then failures[#failures + 1] = id .. ": " .. tostring(err) end
		window:delete()
		DoneObject(site)
	end
end
return (#failures == 0 and "PASS" or "FAIL") .. " panels of " .. count .. " sites"
	.. (#failures > 0 and "\n" .. table.concat(failures, "\n") or "")
