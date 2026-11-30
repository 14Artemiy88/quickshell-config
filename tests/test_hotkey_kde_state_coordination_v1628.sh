#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const manager = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');
const parserSource = fs.readFileSync(path.join(root, 'js/hotkeys/KdeSignalParser.js'), 'utf8')
  .replace(/^\.pragma library\s*$/gm, '');
const context = {};
require('vm').runInNewContext(parserSource + '\nthis.api = { initialState, consumeLine };', context);
const api = context.api;
function ownerChange(state, oldOwner, newOwner) {
  const header = 'signal time=1 sender=org.freedesktop.DBus path=/org/freedesktop/DBus; interface=org.freedesktop.DBus; member=NameOwnerChanged';
  state = api.consumeLine(state, header, 'quickshell_widgets').state;
  let result;
  for (const value of ['org.kde.kglobalaccel', oldOwner, newOwner])
    result = api.consumeLine(state, `   string "${value}"`, 'quickshell_widgets'), state = result.state;
  return { state, result };
}
let state = api.initialState();
let event = ownerChange(state, ':1.20', '');
assert.strictEqual(event.result.backendOwnerLost, true);
event = ownerChange(event.state, '', ':1.42');
assert.strictEqual(event.result.backendOwnerAcquired, true);
assert(manager.includes('property bool kdeBackendRestarting: false'), 'explicit backend restart state exists');
assert(manager.includes('if (kdeBackendRestarting)'), 'registration is gated while service has no owner');
assert(manager.includes('kdeSyncRequestId += 1') && manager.includes('kdeSyncTimeout.stop()'),
  'in-flight response is invalidated on owner loss');
assert(manager.includes('if (result.backendOwnerChanged)'),
  'every owner change invalidates the previous backend generation, including direct replacement');
assert(manager.includes('result.backendOwnerAcquired && kdeBackendRestarting'),
  'only the transition out of restarting schedules recovery');
assert(manager.includes('function setKdeSignalMonitorIssue(message, state)'),
  'monitor diagnostics have an independent status channel');
assert(manager.includes('function refreshKdeBackendStatus()')
  && manager.includes('kdeSignalMonitorIssue + " " + kdeBackendRegistrationStatus'),
  'monitor and registration statuses are composed rather than overwriting each other');
assert(manager.includes('root.setKdeSignalMonitorIssue('), 'monitor lifecycle writes to its own status channel');
console.log('KDE backend/monitor state coordination and stale-response invalidation: PASS');
NODE
