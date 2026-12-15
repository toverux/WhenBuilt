return PlaceObj('ModDef', {
	'title', "When Built",
	'short_description', "Set a building’s priority, shifts, ranges, crops and more on its construction site. It starts with them the moment it’s built.",
	'description', "Set a building’s settings while it’s still a construction site and optionally get a notification on completion. Once built, the building starts with those settings, so you don’t have to come back to it (or forget to)!\n\n<style ModManagerHeading2>How it works</style>\nSelect a construction site. Its panel has a When Built section with the same rows as the finished building’s panel. Change them like you would on the building. The default values are the game’s.\n\nCtrl+click works like it does on built buildings: it sets the value on every construction site of the same building (not already built ones). Turn on “Notify When Built” to get a notification when the site completes. Click it to jump to the building. A site placed with the game’s Copy button starts with the copied building’s settings.\n\n<style ModManagerHeading2>What you can set</style>\n- Every building: priority, on/off, notify when built.\n- Workplaces: work shifts, worker slots, Heavy Workload, specialist-only workforce. If you have Machine Utopia, shifts can be set to Robots too.\n- Single-shift buildings: which shift they work.\n- Schools, sanatoriums, universities: trained traits or specialization, training mode, trainee slots.\n- Residences: closed slots.\n- Domes: birth policy, immigration, working and services in connected domes.\n- Farms: crops. Food processing plants: recipes.\n- Triboelectric scrubbers, subsurface heaters and other ranged buildings: range. Drone hubs: work radius.\n- Storage and elevators: shuttle access. Mechanized depots: storage mode.\n- Hotels: tourists only. Shuttle hubs: transport mode. Stirling generators: open or closed.\n- Freight stations: up to 3 placed side by side share one set of settings, which goes to the station they merge into.\n\n<style ModManagerHeading2>Not covered yet</style>\n\nDue to technical difficulties, these are not supported yet. Some will be implemented in later updates.\n\nThe game offers no facilities to list and reuse a built building’s setting rows. The mod cannot just show you all rows in advance dynamically, so it has to repeat them one way or another. The mod avoids hardcoding as much as possible, but there are still a lot of cases to cover by hand, so don’t expect every setting to be present (see below).\n\n- Dome traits filter.\n- Pasture and vegetation harvest choices.\n- Station transport policy.\n- Trade pad orders.\n- Cable and pipe switch state.\n- A mechanized depot’s shuttle access.\n- Robotics Hub work radius.\n- Building upgrades (you can’t queue them in advance).\n- Orders like queued drone or rover construction.\n\n<style ModManagerHeading2>Game updates</style>\nThe mod is built to be as resilient as possible to game updates.\nIf an update breaks a setting, the mod turns off just that one and informs you about it in the When Built section. The other settings keep working.\n\n<style ModManagerHeading2>Removing the mod & savegame safety</style>\nYou can remove the mod from a save that has used it, even if that save has settings set in construction sites.\nThose sites will keep what the game copies on its own: priority, on/off, work shifts and slots, residence slots, specialist-only workforce, a storage depot’s shuttle access and shuttle hub transport mode.\nThe rest, like ranges, crops and dome policies, is dropped safely.\n\n<style ModManagerHeading2>Found a bug?</style>\nOpen an issue on <h OpenUrl https://github.com/toverux/WhenBuilt/issues>GitHub</h> and attach your latest game log, from %AppData%\\Surviving Mars Relaunched\\logs\\. The mod’s lines in it start with “When Built:”.",
	'id', "WhenBuilt",
	'author', "toverux",
	'image', "Mod/WhenBuilt/Images/preview.jpg",
	'screenshots', {
		PlaceObj('ModScreenshot', { 'path', "Mod/WhenBuilt/Images/screenshot-1.jpg" }),
		PlaceObj('ModScreenshot', { 'path', "Mod/WhenBuilt/Images/screenshot-2.jpg" }),
		PlaceObj('ModScreenshot', { 'path', "Mod/WhenBuilt/Images/screenshot-3.jpg" }),
		PlaceObj('ModScreenshot', { 'path', "Mod/WhenBuilt/Images/screenshot-4.jpg" }),
	},
	'version', 1,
	'lua_revision', 411514,
	'saved_with_revision', 411514,
	'code', {
		"Code/Core.lua",
		"Code/Rows.lua",
		"Code/Settings.lua",
		"Code/Hooks.lua",
	},
})
