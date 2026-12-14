-- Smoke test: the error paths, by breaking settings at run time and restoring them.
--   gone     a setting whose game method is gone is disabled at validation: its row is absent,
--            the other rows build, one log line, no failure
--            and the section says settings are off
--   failing  a setting raising an error is one failure and one log line, and the game's own
--            result comes back whole (GetCopyParams)
--   bad      a stored value the setting does not take reads as unset and is not applied
-- The game's "mod-related problem" popup is off meanwhile (config.DisableErrorReporting).
local M = WhenBuilt
local lines, failed = {}, false
local function Expect(ok, what)
	if not ok then failed = true lines[#lines + 1] = what end
end
local function Logged(text)
	for i = #ModMessageLog, math.max(1, #ModMessageLog - 30), -1 do
		if ModMessageLog[i]:find(text, 1, true) then return true end
	end
end
local function Titles(site)
	local titles, window = {}, XWindow:new({}, terminal.desktop)
	sectionConstructionSite.WhenBuiltAddSections(window, site)
	local function walk(win)
		if IsKindOf(win, "InfopanelActiveSection") then titles[_InternalTranslate(win:GetTitle())] = true end
		if IsKindOf(win, "InfopanelText") then titles.note = _InternalTranslate(win:GetText()) end
		for _, child in ipairs(win) do walk(child) end
	end
	walk(window)
	window:delete()
	return titles
end

-- gone
local overtime = table.find_value(M.ALL, "key", "overtime")
local toggle = overtime.toggle
overtime.toggle = "WhenBuiltNoSuchMethod"
M.Validate()
local site = PlaceConstructionSite(UICity, "MachinePartsFactory", point(100000, 470000), 0)
local titles = Titles(site)
DoneObject(site)
overtime.toggle = toggle
M.Validate()
Expect(#M.disabled == 0, "gone: still disabled after restoring")
Expect(Logged("disabled setting overtime: no Workplace:WhenBuiltNoSuchMethod"), "gone: no log line")
Expect(not titles[_InternalTranslate(T(701688904107, "Heavy Workload"))], "gone: its row is still there")
Expect(titles[_InternalTranslate(T(172, "Priority"))], "gone: the other rows are missing")
Expect((titles.note or ""):find("settings are off", 1, true), "gone: the section does not say settings are off")
Expect(not next(M.failures), "gone: recorded a failure")

-- failing
local reporting = config.DisableErrorReporting
config.DisableErrorReporting = true
local range = table.find_value(M.ALL, "key", "UIRange")
local gather = range.gather
range.gather = function() error("injected") end
local bld = PlaceConstructionSite(UICity, "TriboelectricScrubber", point(100000, 470000), 0):Complete(true)
local params = bld:GetCopyParams()
range.gather = gather
config.DisableErrorReporting = reporting
DoneObject(bld)
local context = "gather UIRange (TriboelectricScrubber)"
Expect(params and params.priority and params.UIRange == nil, "failing: GetCopyParams did not return the game's table")
Expect(M.failures[context] == 1, "failing: not recorded once")
Expect(Logged(context .. " failed"), "failing: no log line")
M.failures[context] = nil

-- bad
local dome = PlaceConstructionSite(UICity, "DomeBasic", point(100000, 470000), 0)
dome.copy_params = { birth_policy = "garbage", accept_colonists = 7, closed_workplaces = {}, forbidden_resources = {} }
local view = dome:WhenBuiltView()
Expect(view.birth_policy == BirthPolicy.Enabled and view.accept_colonists == true, "bad: the View reads stored garbage")
Titles(dome)
local built = dome:Complete(true)
Sleep(1000) -- the apply waits for GameInit, in game time
Expect(built.birth_policy == BirthPolicy.Enabled and built.accept_colonists == true, "bad: garbage applied")
Expect(Logged("birth_policy=\"garbage\" ignored"), "bad: no log line")
DoneObject(built)
Expect(not next(M.failures), "bad: recorded a failure")

return (failed and "FAIL faults\n" .. table.concat(lines, "\n")) or "PASS faults"
