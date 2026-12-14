return PlaceObj('ModDef', {
	'title', "When Built",
	'description', "Set a building's settings on its construction site; they apply when it is built.",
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
