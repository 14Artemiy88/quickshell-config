#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const root = process.argv[2];
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
const source = read('js/hotkeys/KdeStatusParser.js').replace(/^\.pragma library\s*$/gm, '');
const context = {};
vm.runInNewContext(source + '\nthis.api = { parseOutput };', context);
const api = context.api;
const sequences = {
  'shell.toggleLauncher': 'Meta+Space',
  'shell.openDashboard': 'Ctrl+Meta',
  'shell.openSettings': 'Alt+S',
  'shell.toggleDnd': ''
};

let parsed = api.parseOutput([
  'RESULT|toggle_launcher|OK|268435488',
  'RESULT|open_dashboard|ERROR|registration-failed',
  'RESULT|open_settings|OK|134217808',
  'RESULT|toggle_dnd|DISABLED|0',
  'BACKEND|ERROR|не удалось получить D-Bus component path'
].join('\n'), sequences, true);
assert.strictEqual(parsed.hasProtocolOutput, true,
  'a structured partial backend response is sufficient to preserve per-action results');
assert.strictEqual(parsed.statuses['shell.toggleLauncher'].state, 'active');
assert.strictEqual(parsed.statuses['shell.openDashboard'].state, 'error');
assert.strictEqual(parsed.statuses['shell.openSettings'].state, 'active');
assert.strictEqual(parsed.statuses['shell.toggleDnd'].state, 'unassigned');
assert(parsed.errors.includes('не удалось получить D-Bus component path'));

parsed = api.parseOutput('plain unexpected output', sequences, true);
assert.strictEqual(parsed.hasProtocolOutput, false,
  'unstructured command output must still use the generic process failure fallback');
parsed = api.parseOutput('RESULT|toggle_launcher|FUTURE_STATE|0', sequences, true);
assert.strictEqual(parsed.hasProtocolOutput, true);
assert.strictEqual(parsed.statuses['shell.toggleLauncher'].state, 'error',
  'unknown protocol states must be explicit instead of silently dropping the action status');
parsed = api.parseOutput('STATUS|SUSPENDED', sequences, true);
assert.strictEqual(parsed.hasProtocolOutput, true);
assert.strictEqual(parsed.suspended, true);

parsed = api.parseOutput('REQUEST|17\nRESULT|toggle_launcher|OK|268435488', sequences, true);
assert.strictEqual(parsed.requestId, '17',
  'the parser exposes a request token for response correlation');

const manager = read('components/hotkeys/HotkeyManager.qml');
assert(manager.includes('property bool kdeSyncReceivedProtocolOutput: false'),
  'manager tracks whether the current sync returned a structured protocol response');
assert(manager.includes('property int kdeSyncRequestId: 0')
  && manager.includes('kdeSyncRequestId += 1'),
  'every process invocation receives a unique generation token');
assert(manager.includes('parsed.requestId !== String(kdeSyncRequestId)'),
  'late output from an older process invocation is ignored');
assert(manager.includes('kdeSyncPending = false')
  && manager.includes('kdeSyncTimeout.stop()'),
  'a matching protocol reply completes the pending request');
assert(manager.includes('interval: 5000')
  && manager.includes('KDE не ответил на последнюю операцию регистрации'),
  'a process that emits no matching reply eventually produces an explicit failure');
assert(!manager.includes('onExited: function(exitCode)'),
  'an uncorrelated process-exit callback cannot overwrite a newer result');
console.log('KDE mixed-result diagnostics preservation: PASS');
NODE
