return PlaceObj('ModDef', {
	'title', "Dev Bridge (local only)",
	'description', "Runs Lua sent by tools/sm.ts, turns on developer mode, and never flags itself in an error popup. Never publish.",
	'id', "PreconfigurerDevBridge",
	'author', "toverux",
	'version', 1,
	'lua_revision', 411514,
	'saved_with_revision', 411514,
	'code', {
		"Code/DevBridge.lua",
		"Code/DevDepot.lua",
	},
})
