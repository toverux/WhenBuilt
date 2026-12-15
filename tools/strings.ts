#!/usr/bin/env bun
// The mod's translation files. The mod's strings are T(id, "English") or T{id, "English", ...} in
// mod/Code/*.lua, ids starting with 594802. A language is mod/Localization/<Language>.csv, in the
// game's table format (ModTools/game.csv: ID,Text,Translation,VoiceActor,Context).
//
//   bun tools/strings.ts <Language>   creates or refreshes that language's file from the code:
//                                     new strings added untranslated, removed ones dropped, a
//                                     translation whose English changed cleared. Then registers
//                                     every language file in mod/metadata.lua and mod/items.lua.
//   bun tools/strings.ts --set <Language> <file.json>
//                                     sets Translation cells from a JSON file of id to text.
//   bun tools/strings.ts --check      fails on a duplicate id, on a language file that is not
//                                     current or has an untranslated string (tools/game.sh verify),
//                                     on a translation breaking the typography rules below, and on
//                                     a game string id (T(id), any other id) the game's Lua source
//                                     (ModTools/Src) no longer has.
//
// Prints what it did or found; exit 1 on a failure.

import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const MOD_ID = 'WhenBuilt';
const GAME_SOURCE = join(
  process.env.HOME!,
  '.local/share/Steam/steamapps/common/Project Spark/ModTools/Src',
);
const ID_PREFIX = '594802';
// The languages a player can pick: the packs the installed game ships
// (<game>/Local/<Language>.fpk). A table for another name never loads.
const LANGUAGES = readdirSync(
  join(process.env.HOME!, '.local/share/Steam/steamapps/common/Project Spark/Local'),
)
  .filter(name => name.endsWith('.fpk'))
  .map(name => name.slice(0, -'.fpk'.length));

const mod = join(import.meta.dir, '..', 'mod');
const localization = join(mod, 'Localization');

interface Row {
  id: string;
  text: string;
  translation: string;
}

function unescapeLua(literal: string): string {
  return literal.replace(/\\(.)/g, (_, char: string) => ({ n: '\n', t: '\t' })[char] ?? char);
}

// The mod's strings in code order. Fails on an id used for two different texts.
function codeStrings(): { strings: Map<string, string>; errors: string[] } {
  const strings = new Map<string, string>();
  const errors: string[] = [];
  const code = join(mod, 'Code');

  for (const name of readdirSync(code).filter(name => name.endsWith('.lua')).sort()) {
    const source = readFileSync(join(code, name), 'utf8');

    for (const match of source.matchAll(/T\s*[({]\s*(\d+)\s*,\s*"((?:[^"\\]|\\.)*)"/g)) {
      const [, id, literal] = match as unknown as [string, string, string];

      if (!id.startsWith(ID_PREFIX)) {
        continue;
      }

      const text = unescapeLua(literal);
      const known = strings.get(id);

      if (known !== undefined && known !== text) {
        errors.push(`id ${id} has two texts: "${known}" and "${text}"`);
      }

      strings.set(id, text);
    }
  }

  return { strings, errors };
}

// The game string ids the mod's code uses, each with its first use (file:line).
function codeGameIds(): Map<string, string> {
  const ids = new Map<string, string>();
  const code = join(mod, 'Code');

  for (const name of readdirSync(code).filter(name => name.endsWith('.lua')).sort()) {
    const source = readFileSync(join(code, name), 'utf8');

    for (const match of source.matchAll(/\bT\s*[({]\s*(?:--[^\n]*\n\s*)*(\d+)/g)) {
      const id = match[1]!;

      if (!id.startsWith(ID_PREFIX) && !ids.has(id)) {
        ids.set(id, `${name}:${source.slice(0, match.index).split('\n').length}`);
      }
    }
  }

  return ids;
}

// Every string id the game's Lua source declares (T(id, "...") or T{id, "...", ...}).
function gameIds(): Set<string> {
  const ids = new Set<string>();

  for (const path of readdirSync(GAME_SOURCE, { recursive: true }) as string[]) {
    if (path.endsWith('.lua')) {
      for (const match of readFileSync(join(GAME_SOURCE, path), 'utf8').matchAll(
        /\bT\s*[({]\s*(\d+)\s*,/g,
      )) {
        ids.add(match[1]!);
      }
    }
  }

  return ids;
}

function parseCsv(content: string): string[][] {
  const rows: string[][] = [];
  let row: string[] = [];
  let field = '';
  let quoted = false;

  for (let i = 0; i < content.length; i++) {
    const char = content[i]!;

    if (quoted) {
      if (char === '"' && content[i + 1] === '"') {
        field += '"';
        i++;
      } else if (char === '"') {
        quoted = false;
      } else {
        field += char;
      }
    } else if (char === '"') {
      quoted = true;
    } else if (char === ',') {
      row.push(field);
      field = '';
    } else if (char === '\n' || char === '\r') {
      if (char === '\r' && content[i + 1] === '\n') {
        i++;
      }

      row.push(field);
      rows.push(row);
      row = [];
      field = '';
    } else {
      field += char;
    }
  }

  if (field !== '' || row.length > 0) {
    rows.push([...row, field]);
  }

  return rows;
}

function csvField(value: string): string {
  return /[",\n\r]/.test(value) ? `"${value.replaceAll('"', '""')}"` : value;
}

function readLanguage(language: string): Row[] {
  const file = join(localization, `${language}.csv`);

  if (!existsSync(file)) {
    return [];
  }

  return parseCsv(readFileSync(file, 'utf8'))
    .slice(1)
    .filter(fields => fields[0])
    .map(([id = '', text = '', translation = '']) => ({ id, text, translation }));
}

function writeLanguage(language: string, rows: Row[]): void {
  mkdirSync(localization, { recursive: true });

  const lines = [
    'ID,Text,Translation,VoiceActor,Context',
    ...rows.map(row => [row.id, row.text, row.translation, '', ''].map(csvField).join(',')),
  ];

  writeFileSync(join(localization, `${language}.csv`), `${lines.join('\n')}\n`);
}

function languageFiles(): string[] {
  if (!existsSync(localization)) {
    return [];
  }

  return readdirSync(localization)
    .filter(name => name.endsWith('.csv'))
    .map(name => name.slice(0, -'.csv'.length))
    .sort();
}

// What a language file lacks against the code, by kind: a count and the first ids.
function staleness(strings: Map<string, string>, rows: Row[]): string[] {
  const byId = new Map(rows.map(row => [row.id, row]));
  const kinds = new Map<string, string[]>();
  const add = (kind: string, id: string) => kinds.set(kind, [...(kinds.get(kind) ?? []), id]);

  for (const [id, text] of strings) {
    const row = byId.get(id);

    if (!row) {
      add('missing', id);
    } else if (row.text !== text) {
      add('English changed', id);
    } else if (row.translation === '') {
      add('untranslated', id);
    }
  }

  for (const row of rows) {
    if (!strings.has(row.id)) {
      add('no longer in the code', row.id);
    }
  }

  return [...kinds].map(
    ([kind, ids]) =>
      `${ids.length} ${kind} (${ids.slice(0, 3).join(' ')}${ids.length > 3 ? ' ...' : ''})`,
  );
}

// Lists every language file in metadata.lua's loctables (what the game loads) and as
// ModItemLocTable entries in items.lua (what the Mod Editor rebuilds loctables from on save).
function register(languages: string[]): void {
  const path = (language: string) => `Mod/${MOD_ID}/Localization/${language}.csv`;

  const metadataFile = join(mod, 'metadata.lua');
  const metadata = readFileSync(metadataFile, 'utf8').replace(
    /\t'loctables', \{\n(?:\t\t.*\n)*\t\},\n/,
    '',
  );
  const loctables = languages.length === 0 ? ''
    : `\t'loctables', {\n${languages.map(language => `\t\t{ filename = "${path(language)}", language = "${language}" },\n`).join('')}\t},\n`;

  writeFileSync(metadataFile, metadata.replace(/\}\)\n?$/, `${loctables}})\n`));

  const itemsFile = join(mod, 'items.lua');
  const items = readFileSync(itemsFile, 'utf8').replace(/\tPlaceObj\('ModItemLocTable'.*\n/g, '');
  const entries = languages
    .map(language => `\tPlaceObj('ModItemLocTable', { 'language', "${language}", 'filename', "${path(language)}" }),\n`)
    .join('');

  writeFileSync(itemsFile, items.replace(/\}\n?$/, `${entries}}\n`));
}

function refresh(language: string): void {
  if (!LANGUAGES.includes(language)) {
    console.log(
      `not a language the game ships: ${language}\nlanguages: ${LANGUAGES.join(' ')}`,
    );
    process.exitCode = 1;
    return;
  }

  const { strings, errors } = codeStrings();

  if (errors.length > 0) {
    console.log(`FAIL strings\n${errors.join('\n')}`);
    process.exitCode = 1;
    return;
  }

  const old = new Map(readLanguage(language).map(row => [row.id, row]));
  let added = 0;
  let cleared = 0;
  const rows: Row[] = [];

  for (const [id, text] of strings) {
    const previous = old.get(id);

    if (!previous) {
      added++;
    } else if (previous.text !== text && previous.translation !== '') {
      cleared++;
    }

    rows.push({ id, text, translation: previous?.text === text ? previous.translation : '' });
  }

  const dropped = [...old.keys()].filter(id => !strings.has(id)).length;

  writeLanguage(language, rows);
  register(languageFiles());

  const untranslated = rows.filter(row => row.translation === '').length;

  console.log(
    `mod/Localization/${language}.csv: ${rows.length} strings, ${added} added, ${dropped} dropped, `
    + `${cleared} cleared because their English changed, ${untranslated} to translate`,
  );
}

// The typography of .claude/skills/wb-translate/languages.md a script can check: the English's
// tags kept, as many of each, and outside tags no banned character, straight quote, three dots or
// dash; French puts U+00A0 before : ; ? ! and inside « ».
function typography(language: string, rows: Row[]): string[] {
  const tags = (text: string) => (text.match(/<[^<>]*>/g) ?? []).sort().join('');
  const problems: string[] = [];

  for (const row of rows.filter(row => row.translation !== '')) {
    const prose = row.translation.replace(/<[^<>]*>/g, '\0');
    const found: string[] = [];

    if (tags(row.translation) !== tags(row.text)) {
      found.push("tags differ from the English's");
    }

    if (/[\u202f\u2009]/.test(prose)) {
      found.push('U+202F or U+2009, banned for U+00A0');
    }

    if (/['"\u2013\u2014]|\.\.\.| - /.test(prose)) {
      found.push('a straight quote, three dots or a dash');
    }

    if (language === 'French' && /[^\u00a0][:;?!»]|«[^\u00a0]/.test(prose)) {
      found.push('no U+00A0 before : ; ? ! » or after «');
    }

    if (found.length > 0) {
      problems.push(`mod/Localization/${language}.csv ${row.id}: ${found.join(', ')}`);
    }
  }

  return problems;
}

function set(language: string, file: string): void {
  const rows = readLanguage(language);
  const translations = JSON.parse(readFileSync(file, 'utf8')) as Record<string, string>;
  const unknown = Object.keys(translations).filter(id => !rows.some(row => row.id === id));

  if (rows.length === 0 || unknown.length > 0) {
    console.log(`no such row in mod/Localization/${language}.csv: ${unknown.join(' ') || 'any'}`);
    process.exitCode = 1;
    return;
  }

  for (const row of rows) {
    row.translation = translations[row.id] ?? row.translation;
  }

  writeLanguage(language, rows);
  console.log(`mod/Localization/${language}.csv: ${Object.keys(translations).length} set`);
}

function check(): void {
  const { strings, errors } = codeStrings();
  const problems = [...errors];
  const game = gameIds();
  const used = codeGameIds();

  for (const [id, use] of used) {
    if (!game.has(id)) {
      problems.push(`mod/Code/${use}: game string ${id} is gone from the game's source`);
    }
  }

  for (const language of languageFiles()) {
    if (!LANGUAGES.includes(language)) {
      problems.push(`mod/Localization/${language}.csv: not a language the game ships`);
    }

    const rows = readLanguage(language);
    const stale = staleness(strings, rows);

    if (stale.length > 0) {
      problems.push(
        `mod/Localization/${language}.csv (run: bun tools/strings.ts ${language}): ${stale.join(', ')}`,
      );
    }

    problems.push(...typography(language, rows));
  }

  if (problems.length > 0) {
    console.log(`FAIL strings\n${problems.join('\n')}`);
    process.exitCode = 1;
  } else {
    console.log(
      `PASS strings: ${strings.size} strings, ${used.size} game strings, languages: `
        + `${languageFiles().join(' ') || 'none'}`,
    );
  }
}

const arg = process.argv[2];

if (arg === '--check') {
  check();
} else if (arg === '--set' && process.argv[3] && process.argv[4]) {
  set(process.argv[3], process.argv[4]);
} else if (arg && !arg.startsWith('--')) {
  refresh(arg);
} else {
  console.log('usage: bun tools/strings.ts <Language> | --set <Language> <file.json> | --check');
  process.exitCode = 2;
}
