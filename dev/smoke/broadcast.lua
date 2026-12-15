-- Ctrl+click (run twice by tools/game.sh smoke: sites join their building's label in GameInit)
-- works as the game's own broadcast does: it edits each site of the building, without copying.
-- Two Farm sites, a SecurityStation and a SecurityPostCCP1 site, two MachinePartsFactory sites, an
-- ElectronicsFactory site, two School sites:
--   a row      a Ctrl+click on a Farm's priority sets it on the other Farm, whose own settings
--              stay; a plain click on the clicked Farm only; the gamepad's Y as Ctrl+click, one
--              step up; a Ctrl+click on the station's priority skips the post, another building in
--              the same label.
--   a picker   a crop picked with broadcast lands in that slot on both Farms, the others' slots
--              staying, even when the clicked Farm held it already; a trait picked with broadcast
--              lands on the clicked School and not on the one holding it in another slot.
--   a shift    a Ctrl+click on a factory's shift 1 closes it on the other factory too, whose other
--              shifts and closed slots stay.
--   an upgrade a Ctrl+click on a factory's Factory AI row queues it on both factories and not on an
--              ElectronicsFactory site, with a hint that toggles and never starts construction; a
--              second one unqueues it on both.

local state = rawget(_G, "WhenBuiltBroadcast")
if not state then
  local function Place(id, x, y)
    return PlaceConstructionSite(UICity, id, point(x, y or 470000), 0)
  end
  rawset(_G, "WhenBuiltBroadcast", {
    a = Place("Farm", 150000),
    b = Place("Farm", 190000),
    station = Place("SecurityStation", 240000),
    post = Place("SecurityPostCCP1", 290000),
    f1 = Place("MachinePartsFactory", 150000, 520000),
    f2 = Place("MachinePartsFactory", 200000, 520000),
    s1 = Place("School", 150000, 570000),
    s2 = Place("School", 200000, 570000),
    e = Place("ElectronicsFactory", 250000, 520000),
  })
  return "broadcast: placed"
end

rawset(_G, "WhenBuiltBroadcast", nil)
local a, b, station, post, f1, f2 = state.a, state.b, state.station, state.post, state.f1, state.f2
local s1, s2, e = state.s1, state.s2, state.e

local failures = {}
local function Expect(ok, text)
  if not ok then
    failures[#failures + 1] = text
  end
end

local Get, Params = WhenBuilt.Get, WhenBuilt.Params

-- Runs a click on the row of site whose rollover title has id title_id, Ctrl held or not, or the
-- gamepad's Y.
local function Click(site, title_id, ctrl, button_y)
  local window, row = XWindow:new({}, terminal.desktop)

  sectionConstructionSite.WhenBuiltAddSections(window, site)
  local function walk(win)
    if
      not row
      and IsKindOf(win, "InfopanelActiveSection")
      and TGetID(win:GetRolloverTitle()) == title_id
    then
      row = win
    end
    for _, child in ipairs(win) do
      walk(child)
    end
  end
  walk(window)

  local hint = row and TTranslate(row:GetRolloverHint(), site)

  if row then
    -- IsMassUIModifierPressed reads Ctrl through terminal.IsKeyPressed.
    local pressed = terminal.IsKeyPressed
    terminal.IsKeyPressed = function(key)
      if key == const.vkControl then
        return ctrl -- Not the real key, which a keystroke elsewhere on the machine can hold.
      end

      return pressed(key)
    end
    if button_y then
      row:OnAltActivate(site, true)
    else
      row:OnActivate(site)
    end
    terminal.IsKeyPressed = pressed
  end

  window:delete()
  return row, hint
end

Params(b).forbidden_resources = { Metals = true }

local row, hint = Click(a, 594802000011, true)
Expect(row, "no priority row on a Farm site")
Expect(hint and hint:find("Ctrl", 1, true), "the priority row's hint does not say Ctrl")

local want = Get(a, "priority")
Expect(
  want and Get(b, "priority") == want,
  "Ctrl+click: the other Farm site has priority "
    .. tostring(Get(b, "priority"))
    .. ", want "
    .. tostring(want)
)
Expect(
  Get(b, "forbidden_resources", empty_table).Metals,
  "Ctrl+click wiped the other Farm site's own settings"
)

Click(a, 594802000011, false)
Expect(
  Get(b, "priority") == want and Get(a, "priority") ~= want,
  "a plain click reached the other Farm site"
)

want = WhenBuilt.NextValue(WhenBuilt.SETTINGS_BY_KEY.priority, Get(a, "priority"), 1)
Click(a, 594802000011, false, true)
Expect(
  Get(a, "priority") == want and Get(b, "priority") == want,
  "the gamepad's Y did not step the priority up on both Farm sites"
)

Expect(station and post, "a SecurityStation or SecurityPostCCP1 site did not place")
Click(station, 594802000011, true)
Expect(
  Get(station, "priority") and Get(post, "priority") == nil,
  "Ctrl+click on a SecurityStation site reached a SecurityPostCCP1 site"
)

local function Crop(site, slot)
  return Get(site, "selected_crop", empty_table)[slot]
end

b:SetCrop(1, "Corn")
a:SetCrop(2, "Wheat", true)
Expect(
  Crop(a, 2) == "Wheat" and Crop(b, 2) == "Wheat",
  "a crop picked with broadcast is not in slot 2 on both Farm sites"
)
Expect(Crop(b, 1) == "Corn", "a crop picked with broadcast changed the other Farm site's slot 1")
b:SetCrop(2, "Corn")
a:SetCrop(2, "Wheat", true)
Expect(
  Crop(b, 2) == "Wheat",
  "a crop the clicked Farm site holds, picked with broadcast, did not reach the other"
)
a:SetCrop(2, "Potato")
Expect(Crop(b, 2) == "Wheat", "a crop picked without broadcast reached the other Farm site")

Params(f2).closed_shifts = { false, false, true }
Params(f2).closed_workplaces = { 0, 2, 0 }
Click(f1, TGetID(ShiftNames[1]), true)

local shifts, slots =
  Get(f2, "closed_shifts", empty_table), Get(f2, "closed_workplaces", empty_table)

Expect(
  Get(f1, "closed_shifts", empty_table)[1] and shifts[1],
  "Ctrl+click on shift 1 did not close it on both factory sites"
)
Expect(
  not shifts[2] and shifts[3] and slots[2] == 2,
  "Ctrl+click on shift 1 changed the other factory site's other shifts or slots"
)

Expect(s1 and s2, "a School site did not place")
Params(s2).trait2 = "Enthusiast"
s1:SetTrait(1, "Enthusiast", true)
Expect(
  Get(s1, "trait1") == "Enthusiast",
  "a trait picked with broadcast did not land on the clicked School"
)
Expect(
  Get(s2, "trait1") == nil,
  "a trait picked with broadcast landed on a School holding it in another slot"
)

local AI = "MachinePartsFactory_FactoryAI"
UIColony:UnlockUpgrade(AI)

local function Queued(site)
  return Get(site, "queued_upgrades", empty_table)[AI]
end

local ai_title =
  TGetID(table.find_value(BuildingTemplates.MachinePartsFactory.upgrades, "id", AI).display_name)
row, hint = Click(f1, ai_title, true)
Expect(row, "no Factory AI row on a MachinePartsFactory site")
Expect(
  hint and hint:find("Toggle", 1, true) and hint:find("Ctrl", 1, true),
  "the upgrade row's hint does not say Toggle and Ctrl: " .. tostring(hint)
)
Expect(
  hint and not hint:find("construction", 1, true),
  "the upgrade row's hint offers the game's construction hint: " .. tostring(hint)
)
Expect(Queued(f1) and Queued(f2), "Ctrl+click did not queue Factory AI on both factory sites")
Expect(Get(e, "queued_upgrades") == nil, "Ctrl+click on an upgrade reached an ElectronicsFactory")

Click(f1, ai_title, true)
Expect(
  Get(f1, "queued_upgrades") == nil and Get(f2, "queued_upgrades") == nil,
  "a second Ctrl+click did not unqueue Factory AI on both factory sites"
)

DoneObject(a)
DoneObject(b)
DoneObject(station)
DoneObject(post)
DoneObject(f1)
DoneObject(f2)
DoneObject(s1)
DoneObject(s2)
DoneObject(e)
return (#failures == 0 and "PASS broadcast" or "FAIL broadcast\n" .. table.concat(failures, "\n"))
