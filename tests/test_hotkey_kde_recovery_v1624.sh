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
const parseOutput = context.api.parseOutput;
const sequences = {
  'shell.toggleLauncher': 'Meta+Space',
  'shell.openDashboard': 'Ctrl+Meta',
  'shell.openSettings': 'Alt+S',
  'shell.toggleDnd': 'Meta+N'
};

const unavailable = parseOutput('REQUEST|71\nBACKEND|ERROR|busctl не найден', sequences, true);
assert.strictEqual(unavailable.retryable, true, 'backend availability errors are retryable');
assert.strictEqual(unavailable.requestId, '71');

const partial = parseOutput([
  'REQUEST|72',
  'RESULT|toggle_launcher|OK|268435488',
  'RESULT|open_dashboard|ERROR|register-failed',
  'RESULT|open_settings|CONFLICT|268435521',
  'RESULT|toggle_dnd|DISABLED|0'
].join('\n'), sequences, true);
assert.strictEqual(partial.retryable, true, 'transport/registration failure requests bounded recovery');
assert.strictEqual(partial.statuses['shell.toggleLauncher'].state, 'active', 'successful actions retain their status');
assert.strictEqual(partial.statuses['shell.openDashboard'].state, 'error');
assert.strictEqual(partial.statuses['shell.openSettings'].state, 'conflict');

const invalidInput = parseOutput('REQUEST|73\nRESULT|toggle_launcher|ERROR|invalid-key-code', sequences, true);
assert.strictEqual(invalidInput.retryable, false, 'invalid local input must not trigger futile retries');
const conflict = parseOutput('REQUEST|74\nRESULT|toggle_launcher|CONFLICT|268435488', sequences, true);
assert.strictEqual(conflict.retryable, false, 'user-resolvable shortcut conflicts must not auto-retry');
const success = parseOutput('REQUEST|75\nRESULT|toggle_launcher|OK|268435488', sequences, true);
assert.strictEqual(success.retryable, false, 'successful registration must cancel recovery');

const manager = read('components/hotkeys/HotkeyManager.qml');
assert(manager.includes('function scheduleKdeRecovery()'), 'manager exposes a dedicated recovery scheduler');
assert(manager.includes('var delays = [1000, 2000, 4000, 8000, 15000, 30000]'), 'retry delay grows and is capped');
assert(manager.includes('if (parsed.retryable)') && manager.includes('scheduleKdeRecovery()'),
  'only parser-classified transient errors schedule a retry');
assert(manager.includes('root.syncKdeGlobalBindings(true)'), 'timer retries through the normal generation-guarded sync path');
assert(manager.includes('cancelKdeRecovery(true)'), 'manual sync and suspended contexts cancel stale retry timers');
assert(manager.includes('!root.inShellContext()'), 'recovery is not attempted while shell shortcuts are intentionally suspended');
console.log('KDE hotkey bounded recovery policy and parser: PASS');
NODE
