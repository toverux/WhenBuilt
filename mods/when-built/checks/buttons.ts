#!/usr/bin/env bun
// Tripwire for game updates: every infopanel button action the game ships (OnPressParam in its XDef
// source, ModTools/Src) must be a SETTINGS toggle (mod/Code/Settings.lua) or a line of
// checks/buttons.txt with its reason. Prints PASS, or FAIL with the actions to look at and the
// skip lines naming an action the game lacks. Exit 1 on FAIL. Needs no running game.

import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

// The mod's folder, which the paths below start from.
const mod = join(import.meta.dir, '..');
const source = join(
  process.env.HOME!,
  '.local/share/Steam/steamapps/common/Project Spark/ModTools/Src',
);

function luaFiles(dir: string): string[] {
  return readdirSync(dir, { recursive: true, encoding: 'utf8' })
    .filter(name => name.endsWith('.lua'))
    .map(name => join(dir, name));
}

const xdefDirs = [
  join(source, 'Lua/XDef'),
  ...readdirSync(join(source, 'DLC')).map(dlc => join(source, 'DLC', dlc, 'Code/XDef')),
].filter(dir => {
  try {
    return readdirSync(dir).length > 0;
  } catch {
    return false;
  }
});

const actions = new Set<string>();

for (const file of xdefDirs.flatMap(luaFiles)) {
  for (const match of readFileSync(file, 'utf8').matchAll(/OnPressParam = "(\w+)"/g)) {
    actions.add(match[1]!);
  }
}

const toggles = new Set(
  [
    ...readFileSync(join(mod, 'mod/Code/Settings.lua'), 'utf8').matchAll(/toggle = "(\w+)"/g),
  ].map(match => match[1]!),
);

const skipped = new Map<string, string>();

for (const line of readFileSync(join(mod, 'checks/buttons.txt'), 'utf8').split('\n')) {
  const match = line.match(/^(\w+): (.+)$/);

  if (match) {
    skipped.set(match[1]!, match[2]!);
  }
}

const uncovered = [...actions]
  .filter(action => !toggles.has(action) && !skipped.has(action))
  .sort();
const stale = [...skipped.keys()].filter(action => !actions.has(action)).sort();

if (actions.size === 0) {
  console.log(`FAIL buttons: no OnPressParam found under ${source}`);
  process.exitCode = 1;
} else if (uncovered.length > 0 || stale.length > 0) {
  const lines = [
    ...uncovered.map(
      action => `new button action, not a setting nor in checks/buttons.txt: ${action}`,
    ),
    ...stale.map(
      action => `checks/buttons.txt lists ${action}, which the game no longer has`,
    ),
  ];
  console.log(`FAIL buttons\n${lines.join('\n')}`);
  process.exitCode = 1;
} else {
  console.log(`PASS buttons: ${actions.size} actions, ${actions.size - skipped.size} settings`);
}
