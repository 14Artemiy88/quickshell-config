#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const read = file => fs.readFileSync(path.join(root, file), 'utf8');

const manager = read('components/hotkeys/HotkeyManager.qml');
const backend = read('scripts/kde_global_hotkeys.sh');
const signalParser = read('js/hotkeys/KdeSignalParser.js');
const statusParser = read('js/hotkeys/KdeStatusParser.js');
const check = read('CHECK.sh');

// The manager owns every timer it starts and stops all of them before tearing
// down either helper process.
const timers = [
  'kdeRecoveryTimer', 'kdeSyncTimeout', 'kdeSignalMonitorSyncQueueTimer',
  'kdeSignalMonitorRecoveryTimer', 'kdeSignalMonitorStartupTimer',
  'kdeSignalMonitorHealthyTimer', 'kdeSignalLegacySuppressionTimer'
];
const teardownStart = manager.indexOf('Component.onDestruction:');
const shortcutStart = manager.indexOf('\n    Shortcut {', teardownStart);
assert(teardownStart >= 0 && shortcutStart > teardownStart, 'manager teardown block exists');
const teardown = manager.slice(teardownStart, shortcutStart);
assert(teardown.includes('kdeSignalMonitorStopping = true'), 'shutdown flag is set before cleanup');
for (const timer of timers) {
  assert(new RegExp('\\bid: ' + timer + '\\b').test(manager), `${timer} has a QML Timer owner`);
  assert(teardown.includes(`${timer}.stop()`), `${timer} is stopped during teardown`);
  assert(!new RegExp('root\\.' + timer + '\\b').test(manager), `${timer} is referenced as a local QML id`);
}
for (const process of ['kdeSyncProcess', 'kdeSignalMonitor']) {
  assert(manager.includes(`id: ${process}`), `${process} is owned by the manager`);
  assert(teardown.includes(`if (${process}.running)`), `${process} is conditionally stopped on teardown`);
  assert(teardown.includes(`${process}.running = false`), `${process} is stopped on teardown`);
}
assert(!manager.includes('Qt.callLater('), 'deferred work has explicit cancellable ownership');

// A timed-out/deferred operation advances the request generation before it
// stops the process, so late stream completion cannot overwrite newer state.
const timeoutStart = manager.indexOf('function handleKdeSyncTimeout()');
const deferStart = manager.indexOf('function deferKdeGlobalBindingsSync(');
const failureStart = manager.indexOf('function setKdeBackendFailure(');
assert(timeoutStart >= 0 && deferStart > timeoutStart && failureStart > deferStart,
  'request lifecycle functions exist in expected order');
const timeout = manager.slice(timeoutStart, deferStart);
const defer = manager.slice(deferStart, failureStart);
assert(timeout.indexOf('kdeSyncRequestId += 1') < timeout.indexOf('kdeSyncProcess.running = false'),
  'timeout invalidates generation before terminating the process');
assert(defer.indexOf('kdeSyncRequestId += 1') < defer.indexOf('kdeSyncProcess.running = false'),
  'deferred sync invalidates generation before terminating the process');
assert(manager.includes('parsed.requestId !== String(kdeSyncRequestId) || !parsed.hasProtocolOutput'),
  'late/unrelated output is rejected');

// Backend owner serialization and per-call timeouts protect restart races.
assert(backend.includes('flock -x 9'), 'guarded backend operations are serialized');
assert(backend.includes('active_token" != "$instance_token"'), 'stale owner suspension is rejected');
assert(backend.includes('"$BUSCTL_BIN" --timeout=2 --user call'), 'individual D-Bus calls are bounded');
assert(backend.includes('mv -f "$owner_tmp" "$owner_file"'), 'manager token update is atomic');

// Only the expected D-Bus service/interface/path can drive owner recovery;
// targeted retry parsing is scoped to the failed actions.
assert(signalParser.includes('sender === "org.freedesktop.DBus"')
  && signalParser.includes('member === "NameOwnerChanged"'), 'owner recovery validates the D-Bus daemon signal');
assert(signalParser.includes('path !== "/component/" + expectedComponent')
  && signalParser.includes('iface !== "org.kde.kglobalaccel.Component"'),
  'component activation validates exact path and interface');
assert(statusParser.includes('targetSet[String(targets[targetIndex] || "")] = true'),
  'status parser scopes results to requested action ids');
assert(statusParser.includes('retryableActionIds'), 'retry scope is represented per action');

// CHECK.sh must register every test file exactly once, including this guard.
const registered = [...check.matchAll(/tests\/([A-Za-z0-9_.-]+\.sh)/g)].map(match => match[1]);
const unique = [...new Set(registered)];
const files = fs.readdirSync(path.join(root, 'tests')).filter(name => name.endsWith('.sh')).sort();
assert.strictEqual(registered.length, unique.length, 'CHECK.sh contains no duplicate test registration');
assert.deepStrictEqual(unique.slice().sort(), files, 'CHECK.sh registers every test file exactly once');
assert.strictEqual(registered.filter(name => name === 'test_hotkey_kde_stage_contract_v1640.sh').length, 1,
  'v1640 stage contract test is registered exactly once');
console.log(`KDE hotkey stage contract: PASS (${files.length} tests registered exactly once)`);
NODE
