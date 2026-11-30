#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const file = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');

assert(file.includes('id: kdeSignalMonitorSyncQueueTimer'), 'deferred global sync is owned by a QML Timer');
assert(file.includes('kdeSignalMonitorSyncQueueTimer.start()'), 'queue schedules the owned timer');
assert(!file.includes('Qt.callLater('), 'manager has no uncancellable deferred sync closure');
assert(/id: kdeSignalMonitorSyncQueueTimer[\s\S]*?onTriggered:\s*\{[\s\S]*?kdeSignalMonitorSyncScheduled = false[\s\S]*?!root\.kdeSignalMonitorStopping[\s\S]*?root\.syncKdeGlobalBindings\(\)/.test(file),
  'queued sync clears its state and checks shutdown before dispatch');

const teardown = file.slice(file.indexOf('Component.onDestruction:'), file.indexOf('\n    Shortcut {'));
assert(teardown.includes('kdeSignalMonitorStopping = true'), 'shutdown flag is set before teardown');
for (const timer of [
  'kdeSignalMonitorSyncQueueTimer', 'kdeRecoveryTimer', 'kdeSyncTimeout',
  'kdeSignalMonitorRecoveryTimer', 'kdeSignalMonitorStartupTimer',
  'kdeSignalMonitorHealthyTimer', 'kdeSignalLegacySuppressionTimer'
]) {
  assert(teardown.includes(`${timer}.stop()`), `${timer} is stopped during teardown`);
}
assert(teardown.includes('if (kdeSyncProcess.running)\n            kdeSyncProcess.running = false'),
  'in-flight KGlobalAccel helper is terminated during teardown');
assert(teardown.includes('if (kdeSignalMonitor.running)\n            kdeSignalMonitor.running = false'),
  'dbus-monitor is terminated during teardown');
console.log('KDE hotkey deferred work and process/timer teardown: PASS');
NODE
