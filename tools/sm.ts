#!/usr/bin/env bun
// Evaluates Lua in the running Surviving Mars: Relaunched through the dev/DevBridge mod.
//
//   bun tools/sm.ts '<lua expression or statements>'
//   bun tools/sm.ts -f file.lua
//   echo '<lua>' | bun tools/sm.ts -
//
// The code runs in DevBridge's mod env, as an expression, else as statements (use `return`).
// Transport: writes dev/DevBridge/Inbox/request.lua, which the game runs within ~250 ms, then reads the
// reply between "[DevBridge#<id>]" markers in the newest game log. Exits 1 on timeout or Lua error.

import { mkdirSync, readdirSync, renameSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const inboxDir = join(import.meta.dir, '../dev/DevBridge/Inbox');
const logsDir = join(
    process.env.HOME!,
    '.local/share/Steam/steamapps/compatdata/3215050/pfx/drive_c/users/steamuser/AppData/Roaming/Surviving Mars Relaunched/logs',
);
const timeoutMs = Number(process.env.SM_TIMEOUT_MS ?? 10_000);

async function readCode(args: string[]): Promise<string> {
    if (args[0] === '-f' && args[1]) return Bun.file(args[1]).text();
    if (args[0] === '-') return Bun.stdin.text();
    if (args.length > 0) return args.join(' ');
    throw new Error('usage: sm.ts <lua> | -f file.lua | -');
}

function newestLog(): string {
    const logs = readdirSync(logsDir)
        .filter(name => name.startsWith('Mars.exe-') && name.endsWith('.log'))
        .map(name => join(logsDir, name));
    return logs.sort((a, b) => statSync(b).mtimeMs - statSync(a).mtimeMs)[0]!;
}

// A Lua long string whose level does not occur in the code.
function longString(code: string): string {
    let level = 0;
    while (code.includes(`]${'='.repeat(level)}]`)) level++;
    const eq = '='.repeat(level);
    return `[${eq}[${code}]${eq}]`;
}

// The engine appends timing lines ("\t\t\tLua 0:01:02:003") to the log; they are not part of the reply.
const timingLine = /\t+\S+ \d+:\d+:\d+:\d+$/;

async function evaluate(code: string): Promise<{ ok: boolean; text: string }> {
    const id = Date.now().toString();
    mkdirSync(inboxDir, { recursive: true });
    const request = join(inboxDir, 'request.lua');
    writeFileSync(`${request}.tmp`, `DevBridgeHandle("${id}", ${longString(code)})\n`);
    renameSync(`${request}.tmp`, request);

    const open = `[DevBridge#${id}] `;
    const close = `[/DevBridge#${id}]`;
    const deadline = Date.now() + timeoutMs;
    try {
        while (Date.now() < deadline) {
            const log = await Bun.file(newestLog()).text();
            const start = log.lastIndexOf(open);
            const end = start >= 0 ? log.indexOf(close, start) : -1;
            if (end >= 0) {
                const [status, ...rest] = log.slice(start + open.length, end).split('\n');
                const text = rest
                    .map(line => line.replace(timingLine, ''))
                    .join('\n')
                    .replace(/\n$/, '');
                return { ok: status!.trim() === 'ok', text };
            }
            await Bun.sleep(100);
        }
        throw new Error(`no reply within ${timeoutMs} ms (game not running, or DevBridge not enabled?)`);
    } finally {
        rmSync(request, { force: true });
    }
}

try {
    const { ok, text } = await evaluate(await readCode(process.argv.slice(2)));
    (ok ? process.stdout : process.stderr).write(`${text}\n`);
    process.exitCode = ok ? 0 : 1;
} catch (error) {
    process.stderr.write(`sm.ts: ${(error as Error).message}\n`);
    process.exitCode = 1;
}
