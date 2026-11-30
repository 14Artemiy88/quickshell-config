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
  'shell.toggleDnd': 'Meta+N'
};

const stale = api.parseOutput([
  'REQUEST|51',
  'RESULT|toggle_launcher|OK|268435488'
].join('\n'), sequences, true);
const latest = api.parseOutput([
  'REQUEST|52',
  'RESULT|toggle_launcher|CONFLICT|268435488',
  'RESULT|open_dashboard|OK|335544320'
].join('\n'), sequences, true);
assert.strictEqual(stale.requestId, '51');
assert.strictEqual(latest.requestId, '52');
assert.strictEqual(stale.statuses['shell.toggleLauncher'].state, 'active');
assert.strictEqual(latest.statuses['shell.toggleLauncher'].state, 'conflict');

const manager = read('components/hotkeys/HotkeyManager.qml');
const script = read('scripts/kde_global_hotkeys.sh');
assert(manager.includes('parsed.requestId !== String(kdeSyncRequestId)'),
  'the manager must discard every stale response before publishing any action state');
assert(manager.includes('beginKdeSyncRequest()')
  && manager.includes('kdeSyncProcess.exec(["bash", script, "suspend", String(suspendRequestId),')
  && manager.includes('kdeManagerInstanceToken])'),
  'suspension requests must also have unique IDs');
assert(script.includes('REQUEST|%s') && script.includes('"$request_id"'),
  'the backend must stamp every response stream before doing D-Bus work');
assert(script.includes('codes=("${1:-0}" "${2:-0}" "${3:-0}" "${4:-0}")'),
  'the backend must parse registration codes after the optional request token');
console.log('KDE hotkey synchronization generation guard: PASS');
NODE
