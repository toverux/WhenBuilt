// The repo's mods, one folder each under mods/: its payload in mod/, its id and title read from
// mod/metadata.lua, its string-id block from manifest.json (the one fact the Mod Editor, which
// rewrites metadata.lua on save, would not keep).
//
//   bun tools/mods.ts [mod]   prints each mod, or the one named, as "<folder>\t<id>\t<title>", for
//                             tools/game.sh and mise.

import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join, relative } from 'node:path';

const REPO = join(import.meta.dir, '..');
const MODS = join(REPO, 'mods');

/** A path as the repo names it, for messages. */
export const shown = (path: string) => relative(REPO, path);

export interface Mod {
  /** Folder name under mods/, the name every tool takes. */
  folder: string;
  /** The mod's folder, absolute. */
  dir: string;
  /** The payload, linked into the game and uploaded. */
  payload: string;
  id: string;
  title: string;
  /** The mod's thousand string ids start with these nine digits. */
  stringBlock: string;
}

export function folders(): string[] {
  return readdirSync(MODS, { withFileTypes: true })
    .filter(entry => entry.isDirectory() && existsSync(join(MODS, entry.name, 'manifest.json')))
    .map(entry => entry.name)
    .sort();
}

function load(folder: string): Mod {
  const dir = join(MODS, folder);
  const payload = join(dir, 'mod');
  const metadata = readFileSync(join(payload, 'metadata.lua'), 'utf8');
  const field = (name: string) => {
    const value = metadata.match(new RegExp(`^\\t'${name}', "([^"]*)"`, 'm'))?.[1];
    if (value === undefined) {
      throw new Error(`mods/${folder}/mod/metadata.lua has no ${name}`);
    }
    return value;
  };
  const manifest = JSON.parse(readFileSync(join(dir, 'manifest.json'), 'utf8'));

  return { folder, dir, payload, id: field('id'), title: field('title'), ...manifest };
}

/** The mod a tool was given, or exits listing the folders. */
export function one(folder: string | undefined): Mod {
  if (folder === undefined || !folders().includes(folder)) {
    console.error(
      `${folder === undefined ? 'no mod given' : `no such mod: ${folder}`}; `
        + `mods: ${folders().join(' ')}`,
    );
    process.exit(2);
  }
  return load(folder);
}

/** The mod a tool was given, or every mod when none was. */
export function some(folder: string | undefined): Mod[] {
  return folder === undefined ? folders().map(load) : [one(folder)];
}

if (import.meta.main) {
  const lines = some(process.argv[2]).map(mod => `${mod.folder}\t${mod.id}\t${mod.title}`);

  console.log(lines.join('\n'));
}
