#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const root = process.argv[2];
const parserSource = fs.readFileSync(path.join(root, 'js/hotkeys/KdeSignalParser.js'), 'utf8')
  .replace(/^\.pragma library\s*$/gm, '');
const context = {};
vm.runInNewContext(parserSource + '\nthis.api = { initialState, consumeLine };', context);
const api = context.api;
function ownerChange(oldOwner, newOwner) {
  let state = api.initialState();
  const header = 'signal time=1 sender=org.freedesktop.DBus path=/org/freedesktop/DBus; interface=org.freedesktop.DBus; member=NameOwnerChanged';
  state = api.consumeLine(state, header, 'quickshell_widgets').state;
  for (const value of ['org.kde.kglobalaccel', oldOwner, newOwner]) {
    var result = api.consumeLine(state, `   string "${value}"`, 'quickshell_widgets');
    state = result.state;
  }
  return result;
}
let lost = ownerChange(':1.20', '');
assert.strictEqual(lost.backendOwnerLost, true, 'service owner loss is detected');
assert.strictEqual(lost.backendOwnerAcquired, false, 'owner loss does not trigger premature registration');
let acquired = ownerChange('', ':1.42');
assert.strictEqual(acquired.backendOwnerAcquired, true, 'new service owner triggers registration');
assert.strictEqual(ownerChange(':1.20', ':1.21').backendOwnerAcquired, true,
  'replacement by a new unique owner triggers re-registration');
assert.strictEqual(ownerChange(':1.20', '').backendOwnerAcquired, false,
  'loss cannot be mistaken for acquisition');
assert.strictEqual(ownerChange(':1.20', '').backendOwnerLost, true);
let unrelated = api.initialState();
unrelated = api.consumeLine(unrelated,
  'signal time=1 sender=org.freedesktop.DBus path=/org/freedesktop/DBus; interface=org.freedesktop.DBus; member=NameOwnerChanged',
  'quickshell_widgets').state;
let result;
for (const value of ['org.freedesktop.Notifications', '', ':1.50'])
  result = api.consumeLine(unrelated, `   string "${value}"`, 'quickshell_widgets'), unrelated = result.state;
assert.strictEqual(result.backendOwnerChanged, false, 'unrelated service owner changes are ignored');
const manager = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');
assert(manager.includes("member='NameOwnerChanged'"), 'monitor subscribes to service owner changes');
assert(manager.includes('result.backendOwnerChanged') && manager.includes('result.backendOwnerAcquired'),
  'manager gates all owner changes and separately handles acquisition');
assert(manager.includes('queueKdeGlobalBindingsSync()'), 'service acquisition is coalesced with pending sync');
console.log('KGlobalAccel owner-change detection and re-registration gating: PASS');
NODE
