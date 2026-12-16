#!/usr/bin/env bun
// Tripwire for game updates: the game rules the mod's rows, Ctrl+click, and copies mirror, read in
// the game's source (ModTools/Src).
// Each pin that no longer holds prints the mod code to look at.
// Prints PASS, or FAIL with those lines. Exit 1 on FAIL. Needs no running game.

import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

// The mod's folder, which the paths below start from.
const mod = join(import.meta.dir, '..');
const source = join(
  process.env.HOME!,
  '.local/share/Steam/steamapps/common/Project Spark/ModTools/Src',
);

const files = new Map<string, string>();

for (const dir of ['Lua', 'DLC', 'CommonLua']) {
  for (const name of readdirSync(join(source, dir), { recursive: true, encoding: 'utf8' })) {
    if (name.endsWith('.lua')) {
      files.set(join(dir, name), readFileSync(join(source, dir, name), 'utf8'));
    }
  }
}

// The parameter lists of every `function Class:name(...)` the game defines, by name.
const params = new Map<string, string[][]>();

for (const text of files.values()) {
  for (const match of text.matchAll(/function\s+\w+[:.](\w+)\s*\(([^)]*)\)/g)) {
    const list = params.get(match[1]!) ?? [];
    list.push(match[2]!.split(',').map(param => param.trim()));
    params.set(match[1]!, list);
  }
}

// The body of the game's `function name(...)`, up to its closing `end` at the line start.
function body(file: string, name: string): string {
  const text = files.get(file) ?? '';
  const start = text.indexOf(`function ${name}(`);

  return start < 0 ? '' : text.slice(start, text.indexOf('\nend', start));
}

const failures: string[] = [];

// A toggle broadcasts in the game when one of its definitions takes a broadcast parameter. A
// SETTINGS entry with broadcast = false has a row that does not.
const settings = readFileSync(join(mod, 'mod/Code/Settings.lua'), 'utf8');

for (const entry of settings.split(/\bkey = "/).slice(1)) {
  const key = entry.match(/^(\w+)"/)![1]!;
  const toggle = entry.match(/\btoggle = "(\w+)"/)?.[1];

  if (!toggle) {
    continue;
  }

  const single = /\bbroadcast = false\b/.test(entry);
  const definitions = params.get(toggle);

  if (!definitions) {
    failures.push(`${toggle}: the game defines it nowhere (SETTINGS ${key})`);
  } else if (definitions.some(list => list.includes('broadcast')) === single) {
    failures.push(
      single
        ? `${toggle} now takes broadcast: drop broadcast = false from SETTINGS ${key}`
        : `${toggle} no longer takes broadcast: give SETTINGS ${key} broadcast = false`,
    );
  }
}

const serviceHintBlanked =
  /if ActiveLaws\.Policy_Services_DomeFocused then\s*(--[^\n]*\s*)?self:SetRolloverHint\(""\)/;
const stationCycle =
  /local transport_states = \{\s*\{ "balance",[^\n]*\n\s*\{ "stockpile",[^\n]*\n\s*\{ "disabled",/;

const sectionUpgrades = files.get('Lua/XDef/sectionUpgrades.generated.lua') ?? '';
const storageDepot = files.get('Lua/Buildings/StorageDepot.lua') ?? '';
const sectionResourceGroupStorage =
  files.get('Lua/XDef/sectionResourceGroupStorage.generated.lua') ?? '';
const sectionStorageRow = files.get('Lua/XDef/sectionStorageRow.generated.lua') ?? '';
const contextResourceAcceptToggles =
  files.get('Lua/XDef/contextResourceAcceptToggles.generated.lua') ?? '';
const station = files.get('Lua/Buildings/Station.lua') ?? '';

const pins: [boolean, string][] = [
  [
    body('Lua/Buildings/Community.lua', 'Community:SetPolicyState').includes(
      'self.city.labels.Community',
    ),
    'Community:SetPolicyState no longer reaches every Community: check which domes the dome ' +
      'policies reach (broadcast = "DomeBuildings" in mod/Code/Settings.lua)',
  ],
  [
    (files.get('Lua/Buildings/Workplace.lua') ?? '').includes(
      'state == obj:GetWorkshiftState(shift)',
    ),
    "the game's shift broadcast no longer keeps to shifts in the clicked one's state: check " +
      'ShiftRows in mod/Code/Rows.lua',
  ],
  [
    body('Lua/Buildings/Building.lua', 'Building:TogglePriority').includes(
      'broadcast and not self:CanBuildOnlyOnce()',
    ) &&
      (files.get('Lua/XDef/ipBuilding.generated.lua') ?? '').includes(
        'context:CanBuildOnlyOnce()',
      ),
    'the priority button no longer drops its broadcast on a building built only once: check ' +
      'BuiltOnlyOnce in AddRow, mod/Code/Rows.lua',
  ],
  [
    serviceHintBlanked.test(files.get('Lua/XDef/sectionDome.generated.lua') ?? ''),
    "sectionDome's service row no longer blanks its hint under Policy_Services_DomeFocused: " +
      'check overridden on allow_service_in_connected, mod/Code/Settings.lua',
  ],
  [
    (files.get('Lua/XDef/sectionWorkshifts.generated.lua') ?? '').includes(
      'self:SetEnabled(not (building.HasAnyRobotShift and ' +
        'building:HasAnyRobotShift() and not building:HasShiftInState("open")))',
    ),
    'Heavy Workload no longer disables while every shift is a Robots one: check SetEnabled in ' +
      'OvertimeRow, mod/Code/Rows.lua',
  ],
  [
    (files.get('Lua/XDef/sectionWorkshifts.generated.lua') ?? '').includes(
      'local on = building.overtime',
    ),
    "Heavy Workload no longer draws its icon from the building's overtime alone: check " +
      'update in OvertimeRow, mod/Code/Rows.lua',
  ],
  [
    body('Lua/Buildings/Workplace.lua', 'Workplace:ToggleOvertime').includes(
      'if not old_overtime and ActiveLaws.Policy_HeavyWorkload_Protection then return end',
    ),
    'Workplace:ToggleOvertime no longer refuses only turning Heavy Workload on under ' +
      'Policy_HeavyWorkload_Protection: check change in OvertimeRow, mod/Code/Rows.lua',
  ],
  [
    sectionUpgrades.includes('if not obj:CanDisableUpgrade(id) or obj:IsUpgradeOn(id) then'),
    'sectionUpgrades no longer shows a built upgrade as working by CanDisableUpgrade and ' +
      'IsUpgradeOn: check gather in queued_upgrades, mod/Code/Settings.lua',
  ],
  [
    sectionUpgrades.includes('local cond = UIColony:IsUpgradeUnlocked(context:GetUpgradeID(i))'),
    'sectionUpgrades no longer offers only unlocked upgrades: check which upgrades UpgradeRows ' +
      'offers, mod/Code/Rows.lua',
  ],
  [
    ['"_01", "_02"', '"_01", "_03"'].every(swap =>
      sectionUpgrades.includes(`string.gsub(icon,${swap})`),
    ),
    "sectionUpgrades no longer swaps an upgrade icon's _01 for _02 or _03: check the icon in " +
      'UpgradeRows, mod/Code/Rows.lua',
  ],
  [
    [
      '"<description><newline><newline><status>"',
      'obj:GetCostsTArray(upgrade_id, obj:IsUpgradeBeingConstructedAndCanceled(upgrade_id))',
      'T(7516, "Upgrade construction cost: ") .. costs',
      'T(11433, "Available resources: ") .. available',
    ].every(text =>
      body('Lua/Buildings/UpgradableBuilding.lua', 'UISetupUpgradeButtonRollover').includes(text),
    ),
    "the game's upgrade rollover no longer reads description, then cost and available " +
      'resources: check QueuedRollover, mod/Code/Rows.lua',
  ],
  [
    /IsKindOf\(SelectedObj, "UpgradableBuilding"\) then\s+ReopenSelectionXInfopanel/.test(
      body('Lua/UpgradeUnlocks.lua', 'RefreshUpgradeInfopanel'),
    ) &&
      /DefineClass\.Building = \{\s*__parents = \{[^}]*"UpgradableBuilding"/.test(
        files.get('Lua/Buildings/Building.lua') ?? '',
      ),
    "an upgrade unlocked or locked no longer reopens a site's panel (UpgradeUnlocks.lua, " +
      "Building's parents): refresh UpgradeRows on UpgradeUnlocked and UpgradeLocked, " +
      'mod/Code/Rows.lua',
  ],
  [
    storageDepot.includes('local StorageDepotModes = { "store", "auto", "stockpile", "remove" }'),
    "the depot's resource row no longer cycles Store, Auto, Stockpile, Remove: check modes on " +
      'storage_modes, mod/Code/Settings.lua',
  ],
  [
    storageDepot.includes('for _, res in ipairs(params.forbidden_resources) do') &&
      storageDepot.includes('for _, res in ipairs(self.copy_forbidden_resources) do'),
    'the universal depot no longer reads forbidden_resources as a list of resources: check ' +
      'write on storage_modes, mod/Code/Settings.lua',
  ],
  [
    [
      'not self:IsStoring(res) then\n\t\treturn "remove"',
      'self.storage_modes[res] or "auto"',
    ].every(text =>
      body('Lua/Buildings/StorageDepot.lua', 'StorageDepot:GetResStorageMode').includes(text),
    ),
    "the depot's resource mode no longer reads Remove from refused resources, then " +
      'storage_modes, then Auto: check DepotMode, mod/Code/Settings.lua',
  ],
  [
    [
      'GroupResourceIds[context.group.id]  or context.group.id == "other_resources"',
      'not (context.group.id == "other_resources" and #context.ip_calculated_resources == 1)',
    ].every(text => sectionResourceGroupStorage.includes(text)),
    "the depot's storage section no longer shows only the known resource groups, each titled " +
      'but a lone group of other resources: check ResourceRows, mod/Code/Rows.lua',
  ],
  [
    sectionStorageRow.includes('shortcut == "ButtonX" and self.context[1].storage_row_hint'),
    "the depot's resource row no longer sets every resource on the gamepad's X under " +
      'storage_row_hint: check all on ResourceRow, mod/Code/Rows.lua',
  ],
  [
    stationCycle.test(station) &&
      body('Lua/Buildings/Station.lua', 'Station:ToggleAcceptResource').includes('idx % #'),
    "the station's resource row no longer cycles Balance, Stockpile, Remove: check modes on " +
      'transport_states, mod/Code/Settings.lua',
  ],
  [
    [
      'if not self:IsResourceEnabled(res_id) then\n\t\treturn "disabled"',
      'return self.transport_policy[res_id] or "balance"',
    ].every(text => body('Lua/Buildings/Station.lua', 'Station:GetTransportState').includes(text)),
    "the station's transport state no longer reads Disabled from refused resources, then " +
      'transport_policy, then Balance: check StationState, mod/Code/Settings.lua',
  ],
  [
    /DefineClass\.Station = \{[^]*?\n\tstorage_row_hint = false,/.test(station) &&
      sectionStorageRow.includes(
        'if context[1].storage_row_hint then\n\t\tlocal hint, hint_gamepad = ' +
          'context[1]:GetStorageRowHints()',
      ),
    "the station's resource row no longer keeps sectionStorageRow's own hints (storage_row_hint " +
      'false): check the hints in ResourceRow, mod/Code/Rows.lua',
  ],
  [
    body('Lua/Buildings/Station.lua', 'Station:GetResDesiredAmount').includes(
      'return req:GetDesiredAmount()',
    ) &&
      body(
        'Lua/Buildings/MultiResourceCubeVisuals.lua',
        'MultiResourceCubeVisuals:RegisterResourceRequest',
      ).includes('nil, self.desired_amount)') &&
      body('Lua/Buildings/StorageDepot.lua', 'StorageDepot:GetResModeDesiredAmount').includes(
        'return self.desired_amount',
      ) &&
      body('Lua/Buildings/StorageDepot.lua', 'StorageDepot:SetDesiredAmount').includes(
        'Clamp(amount, 0, self:GetMaxStorageForAnyOneResource())',
      ),
    "the station's per-resource desired amount is no longer its desired_amount, clamped to " +
      'GetMaxStorageForAnyOneResource: check StationDesired, mod/Code/Settings.lua',
  ],
  [
    body(
      'Lua/Buildings/MultiResourceDepot.lua',
      'MultiResourceDepotBase:ApplyResStorageMode',
    ).includes(
      'if modes and modes[resource] == "remove" then\n\t\tmodes[resource] = nil\n\t\t' +
        'self:SetAcceptResource(resource, false',
    ) &&
      body(
        'Lua/Buildings/MultiResourceDepot.lua',
        'MultiResourceDepotBase:RegisterResourceRequest',
      ).includes('self:ApplyResStorageMode(resource)'),
    'a station no longer refuses a resource whose request is created under a pending "remove" ' +
      'in storage_modes: check transport_states and StationState, mod/Code/Settings.lua',
  ],
  [
    body('Lua/Buildings/Station.lua', 'Station:SetAcceptResourceState').includes(
      'for _, station in ipairs(self.city.labels.Station) do',
    ) &&
      body('Lua/Buildings/ConstructionSite.lua', 'ConstructionSite:AddToCityLabels').includes(
        'self.city:AddToLabel(class .. suffix, self)',
      ),
    "the station's Ctrl+click no longer reaches every Station, or a site no longer joins its " +
      "template's label: check broadcast on transport_states, mod/Code/Settings.lua, and " +
      'LabelSites, mod/Code/Core.lua',
  ],
  [
    [
      'or table.copy(TransportableResourceIds)',
      'if IsGameRuleActive("NoTerraforming") then',
      'table.remove_entry(self.active_resource_groups, "Seeds")',
    ].every(text => body('Lua/Buildings/Station.lua', 'Station:Init').includes(text)),
    "the station's resource list no longer comes from every transportable resource, Seeds left " +
      'out under NoTerraforming: check StationResources, mod/Code/Settings.lua',
  ],
  [
    [
      'hide_expand = #context.ip_calculated_resources <= 1 or context.hide_ip_res_expansion',
      'child ~= section and child.Expanded then\n\t\t\t\tchild:SetExpanded(false)',
      'SetLastExpandedResourceGroup(section.group_id)',
    ].every(text => contextResourceAcceptToggles.includes(text)) &&
      [
        'if not expand_all and g_LastExpandedResourceGroup then',
        'target_win = target_win or sections[1]',
      ].every(text =>
        body('Lua/Resources.lua', 'ApplyStoredResourceGroupExpansion').includes(text),
      ),
    "the storage section's groups no longer open one at a time, the last one opened or the " +
      'first: check ResourceGroupTitle and ResourceRows, mod/Code/Rows.lua',
  ],
  [
    !sectionStorageRow.includes('OnAltActivate'),
    "the depot's resource row now takes a right click: check the own_hints right click in " +
      'AddRow, mod/Code/Rows.lua',
  ],
];

for (const [holds, text] of pins) {
  if (!holds) {
    failures.push(text);
  }
}

if (failures.length > 0) {
  console.log(`FAIL pins\n${failures.join('\n')}`);
  process.exitCode = 1;
} else {
  console.log(`PASS pins: ${pins.length} game rules, the toggles' broadcast parameters`);
}
