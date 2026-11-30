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

function loadApi(file, names) {
  const source = read(file).replace(/^\.pragma library\s*$/gm, '');
  const context = {};
  vm.runInNewContext(source + `\nthis.api = { ${names.join(', ')} };`, context);
  return context.api;
}

const signal = loadApi('js/hotkeys/KdeSignalParser.js', [
  'initialState', 'consumeLine', 'isMonitorReadySignal'
]);
const readyLine = 'signal time=1 sender=org.freedesktop.DBus -> destination=:1.0 serial=2 path=/org/freedesktop/DBus; interface=org.freedesktop.DBus; member=NameAcquired';
assert.strictEqual(signal.isMonitorReadySignal(readyLine), true,
  'the monitor readiness barrier recognizes the bus NameAcquired handshake');
assert.strictEqual(signal.isMonitorReadySignal(readyLine.replace('member=NameAcquired', 'member=NameLost')), false,
  'unrelated bus signals cannot unlock registration');
assert.strictEqual(signal.isMonitorReadySignal(readyLine.replace('path=/org/freedesktop/DBus', 'path=/component/other')), false,
  'a different object path cannot unlock registration');

let state = signal.initialState();
state = signal.consumeLine(state,
  'signal time=2 sender=:1.5 path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=pressed',
  'quickshell_widgets').state;
assert.strictEqual(state.mode, 'pressed', 'a component signal header starts a pending body');
state = signal.consumeLine(state, readyLine, 'quickshell_widgets').state;
assert.strictEqual(state.mode, '', 'an unrelated D-Bus header discards a partial component signal');
const afterReady = signal.consumeLine(state, '   string "open_dashboard"', 'quickshell_widgets');
assert.strictEqual(afterReady.actionId, '', 'body text after the handshake cannot dispatch a stale component action');

const status = loadApi('js/hotkeys/KdeStatusParser.js', ['waitingStatuses']);
const waiting = status.waitingStatuses({
  'shell.toggleLauncher': 'Meta+Space',
  'shell.openDashboard': 'Meta+D',
  'shell.openSettings': '',
  'shell.toggleDnd': 'Meta+N'
}, false);
assert.strictEqual(waiting['shell.toggleLauncher'].state, 'connecting');
assert.strictEqual(waiting['shell.openDashboard'].state, 'connecting');
assert.strictEqual(waiting['shell.openSettings'].state, 'unassigned');
assert.strictEqual(waiting['shell.toggleDnd'].state, 'inactive');

const manager = read('components/hotkeys/HotkeyManager.qml');
assert(manager.includes('property bool kdeSignalMonitorReady: false')
  && manager.includes('property bool kdeSignalMonitorSyncPending: false')
  && manager.includes('property bool kdeSignalMonitorSyncScheduled: false'),
  'monitor readiness and deferred initial synchronization are explicit state');
assert(manager.includes("member='NameAcquired'") && manager.includes('KdeSignalParser.isMonitorReadySignal(line)'),
  'dbus-monitor subscribes to and recognizes its D-Bus readiness handshake');
assert(manager.includes('if (!kdeSignalMonitorReady)')
  && manager.includes('KdeStatusParser.waitingStatuses('),
  'global shortcut registration is held until the monitor is ready');
assert(manager.includes('interval: 4000')
  && manager.includes('kdeSignalMonitor.running = false'),
  'a monitor that never completes the handshake is restarted after a bounded startup timeout');
assert(manager.includes('root.kdeSignalMonitorReady = false')
  && manager.includes('root.kdeSignalMonitorSyncPending = true'),
  'monitor exits invalidate readiness and preserve the latest pending sync');
assert(manager.includes('var isReconnect = root.kdeSignalMonitorWasStarted'),
  'reconnect lifecycle remains explicitly distinguished');
assert(manager.includes('function queueKdeGlobalBindingsSync()')
  && manager.includes('if (kdeSignalMonitorSyncScheduled || kdeSignalMonitorStopping)')
  && manager.includes('Component.onCompleted: root.queueKdeGlobalBindingsSync()'),
  'startup and reconnect first-sync requests are coalesced into one queued registration');
console.log('KDE signal startup barrier and first-sync ordering: PASS');
NODE
