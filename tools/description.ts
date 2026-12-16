#!/usr/bin/env bun
// A mod's store texts. The game uploads the ModDef's description (Steam Workshop, Paradox Mods)
// and short_description (the Paradox Mods summary) from the mod's mod/metadata.lua, which can load
// no file and which the Mod Editor rewrites on save. Their source is the mod's
// store/{description,summary}.txt, in XText (ModTools/Src/CommonLua/Modding/ModDescription.lua
// lists the markup the upload converts). [mod] is a folder name under mods/, every mod when none.
//
//   bun tools/description.ts [mod]           copies both texts into mod/metadata.lua.
//   bun tools/description.ts --check [mod]   fails on a text metadata.lua does not hold, or one
//                                            over the length the upload allows.
//
// Prints what it did or found; exit 1 on a failure.

import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

import { type Mod, shown, some } from './mods.ts';

// The ModDef properties, their source, and their max_len in the Mod Editor (ModDef, Mod.lua),
// checked in UTF-8 bytes, the stricter count: a ’ is one character but three bytes.
const FIELDS = [
  { id: 'description', file: 'store/description.txt', max: 8000 },
  { id: 'short_description', file: 'store/summary.txt', max: 200 },
];

// A property line as the Mod Editor writes it: a quoted string with backslash escapes.
function pattern(id: string): RegExp {
  return new RegExp(`^\\t'${id}', ("(?:[^"\\\\]|\\\\.)*"|'(?:[^'\\\\]|\\\\.)*'),\\n`, 'm');
}

function unescapeLua(literal: string): string {
  return literal
    .slice(1, -1)
    .replace(/\\(.)/g, (_, char: string) => ({ n: '\n', t: '\t' })[char] ?? char);
}

// Quotes the way the Mod Editor does: double quotes, single ones when the text has a double quote.
function toLua(text: string): string {
  const quote = text.includes('"') ? "'" : '"';
  const escaped = text.replaceAll('\\', '\\\\').replaceAll(quote, `\\${quote}`);

  return quote + escaped.replaceAll('\n', '\\n') + quote;
}

function source(mod: Mod, file: string): string {
  return readFileSync(join(mod.dir, file), 'utf8').trimEnd();
}

function sync(mod: Mod): void {
  const metadataFile = join(mod.payload, 'metadata.lua');
  let metadata = readFileSync(metadataFile, 'utf8');

  for (const { id, file } of FIELDS) {
    const line = `\t'${id}', ${toLua(source(mod, file))},\n`;

    metadata = pattern(id).test(metadata)
      ? metadata.replace(pattern(id), () => line)
      : metadata.replace(/^\t'title', .*\n/m, title => title + line);
  }

  writeFileSync(metadataFile, metadata);
  console.log(
    `copied ${FIELDS.map(field => shown(join(mod.dir, field.file))).join(', ')} into `
      + shown(join(mod.payload, 'metadata.lua')),
  );
}

function check(mod: Mod): void {
  const metadata = readFileSync(join(mod.payload, 'metadata.lua'), 'utf8');
  const problems: string[] = [];

  for (const { id, file, max } of FIELDS) {
    const text = source(mod, file);
    const literal = metadata.match(pattern(id))?.[1];

    if (literal === undefined || unescapeLua(literal) !== text) {
      problems.push(
        `${shown(join(mod.payload, 'metadata.lua'))} ${id} differs from `
          + `${shown(join(mod.dir, file))}: run \`mise fix\``,
      );
    }

    const bytes = Buffer.byteLength(text);

    if (bytes > max) {
      problems.push(
        `${shown(join(mod.dir, file))} is ${bytes} bytes, over the ${max} the upload allows`,
      );
    }
  }

  console.log(
    problems.length === 0 ? `PASS description ${mod.folder}`
      : `FAIL description ${mod.folder}\n${problems.join('\n')}`,
  );

  if (problems.length > 0) {
    process.exitCode = 1;
  }
}

if (process.argv[2] === '--check') {
  some(process.argv[3]).forEach(check);
} else {
  some(process.argv[2]).forEach(sync);
}
