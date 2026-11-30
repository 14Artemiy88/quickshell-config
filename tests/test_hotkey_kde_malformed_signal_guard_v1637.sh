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
vm.runInNewContext(parserSource + '\nthis.api = { initialState, consumeLine, isMonitorReadySignal };', context);
const api = context.api;
const component = 'quickshell_widgets';
const validComponentHeader = member =>
  `signal time=1 sender=:1.5 path=/component/${component}; interface=org.kde.kglobalaccel.Component; member=${member}`;
const validOwnerHeader =
  'signal time=2 sender=org.freedesktop.DBus path=/org/freedesktop/DBus; interface=org.freedesktop.DBus; member=NameOwnerChanged';
const readyHeader =
  'signal time=3 sender=org.freedesktop.DBus -> destination=:1.0 serial=2 path=/org/freedesktop/DBus; interface=org.freedesktop.DBus; member=NameAcquired';

assert.strictEqual(api.isMonitorReadySignal(readyHeader), true, 'exact bus readiness header is accepted');
for (const malformed of [
  readyHeader.replace('sender=org.freedesktop.DBus', 'sender=:1.9'),
  readyHeader.replace('path=/org/freedesktop/DBus', 'path=/org/freedesktop/DBusEvil'),
  readyHeader.replace('interface=org.freedesktop.DBus', 'interface=org.freedesktop.DBus.Evil'),
  readyHeader.replace('member=NameAcquired', 'member=NameAcquiredEvil')
]) assert.strictEqual(api.isMonitorReadySignal(malformed), false, 'look-alike readiness headers are rejected');

function dispatch(header, bodyLines) {
  let state = api.initialState();
  let result = api.consumeLine(state, header, component);
  state = result.state;
  for (const line of bodyLines) {
    result = api.consumeLine(state, line, component);
    state = result.state;
  }
  return { state, result };
}

for (const malformed of [
  validComponentHeader('pressed').replace('sender=:1.5', 'sender=org.kde.kglobalaccel'),
  validComponentHeader('pressed').replace('sender=:1.5', 'sender=:bad'),
  validComponentHeader('pressed').replace(`/component/${component}`, `/component/${component}_other`),
  validComponentHeader('pressed').replace('org.kde.kglobalaccel.Component', 'org.kde.kglobalaccel.Other'),
  validComponentHeader('pressed').replace('member=pressed', 'member=pressedExtra')
]) {
  const { state, result } = dispatch(malformed, ['string "open_dashboard"']);
  assert.strictEqual(result.actionId, '', 'malformed or foreign component headers cannot dispatch actions');
  assert.strictEqual(state.mode, '', 'ignored headers do not leave a partial parser mode');
}

let partial = api.consumeLine(api.initialState(), validComponentHeader('pressed'), component).state;
partial = api.consumeLine(partial,
  validComponentHeader('globalShortcutPressed').replace('path=/component/' + component, 'path=/component/foreign'),
  component).state;
const staleBody = api.consumeLine(partial, 'string "open_dashboard"', component);
assert.strictEqual(staleBody.actionId, '', 'a new foreign header invalidates an incomplete previous message');

const malformedBody = dispatch(validComponentHeader('globalShortcutPressed'), [
  'uint32 7', 'string "quickshell_widgets"', 'string "open_dashboard"'
]);
assert.strictEqual(malformedBody.result.actionId, '', 'non-string body fields invalidate partial messages');

for (const ownerHeader of [
  validOwnerHeader.replace('sender=org.freedesktop.DBus', 'sender=:1.5'),
  validOwnerHeader.replace('path=/org/freedesktop/DBus', 'path=/org/freedesktop/DBusEvil'),
  validOwnerHeader.replace('interface=org.freedesktop.DBus', 'interface=org.freedesktop.DBus.Other'),
  validOwnerHeader.replace('member=NameOwnerChanged', 'member=NameOwnerChangedExtra')
]) {
  const { result } = dispatch(ownerHeader, [
    'string "org.kde.kglobalaccel"', 'string ":1.20"', 'string ""'
  ]);
  assert.notStrictEqual(result.backendOwnerChanged, true, 'untrusted owner-change headers are ignored');
}

const invalidOwner = dispatch(validOwnerHeader, [
  'string "org.kde.kglobalaccel"', 'string ":not-a-unique-name"', 'string ""'
]);
assert.strictEqual(invalidOwner.result.backendOwnerChanged, false, 'malformed unique owner names are rejected');
const unrelatedOwner = dispatch(validOwnerHeader, [
  'string "org.freedesktop.Notifications"', 'string ""', 'string ":1.20"'
]);
assert.strictEqual(unrelatedOwner.result.backendOwnerChanged, false, 'unrelated D-Bus service changes are ignored');
const validOwner = dispatch(validOwnerHeader, [
  'string "org.kde.kglobalaccel"', 'string ":1.20"', 'string ":1.21"'
]);
assert.strictEqual(validOwner.result.backendOwnerAcquired, true, 'valid direct owner replacement remains supported');

const invalidModernAction = dispatch(validComponentHeader('pressed'), ['string "bad action id"']);
assert.strictEqual(invalidModernAction.result.actionId, '', 'invalid action identifiers are not dispatched');
const validModernAction = dispatch(validComponentHeader('pressed'), ['string "open_dashboard"']);
assert.strictEqual(validModernAction.result.actionId, 'open_dashboard', 'valid modern action signal is dispatched');

const manager = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');
assert(manager.includes('KdeSignalParser.consumeLine(kdeSignalState, line, "quickshell_widgets")'),
  'manager continues to use the hardened parser for all monitor output');
assert(manager.includes("type='signal',path='/component/quickshell_widgets',interface='org.kde.kglobalaccel.Component'"),
  'monitor match rule stays scoped to the expected component object and interface');
console.log('KDE D-Bus malformed, foreign and incomplete signal guards: PASS');
NODE
