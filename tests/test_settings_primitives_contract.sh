#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const dir = path.join(root, 'components/settings/primitives');
const files = fs.readdirSync(dir).filter(name => name.endsWith('.qml')).sort();
assert.strictEqual(files.length, 22, 'the audited shared Settings primitive inventory remains complete');
const read = name => fs.readFileSync(path.join(dir, name + '.qml'), 'utf8');
const row = read('SettingsRow');
assert.ok(row.includes('default property alias controlData'), 'SettingsRow exposes a shared control slot');
assert.ok(row.includes('SettingsLabel {'), 'SettingsRow delegates labels to SettingsLabel');
assert.ok(row.includes('settingsSearchRowLabel'), 'SettingsRow exposes label context to searchable children');
const group = read('SettingsGroup');
assert.ok(group.includes('property real borderWidth: Config.frameBorderWidth'), 'SettingsGroup follows global frame thickness by default');
assert.ok(group.includes('SettingsSearchHighlight {'), 'SettingsGroup uses the shared search highlight');
const description = read('SettingsDescription');
assert.ok(description.includes('Config.settingsShowDescriptions'), 'descriptions obey the global preference');
const save = read('SettingsSaveButton');
const reset = read('SettingsResetButton');
for (const [name, source] of [['Save', save], ['Reset', reset]]) {
  assert.ok(source.includes('SettingsButton {'), `${name} wrapper delegates to SettingsButton`);
  assert.ok(source.includes('actionAvailable'), `${name} wrapper exposes scoped availability`);
  assert.ok(source.includes('onClicked: root.clicked()'), `${name} wrapper forwards the click signal`);
}
assert.ok(read('SettingsTextField').includes('SettingsInputField {'), 'SettingsTextField specializes the shared input primitive');
for (const name of ['SettingsCheckBox', 'SettingsComboBox', 'SettingsNumberField', 'SettingsColorField', 'SettingsFontField']) {
  const source = read(name);
  assert.ok(source.includes('settingsSearchId'), `${name} retains stable search identity support`);
}
for (const name of ['SettingsAnimationGroup', 'SettingsAnimationCurveControl', 'SettingsNavigationFolder', 'SettingsSubTab', 'SettingsTabBase', 'SettingsScrollBar']) {
  assert.ok(fs.existsSync(path.join(dir, name + '.qml')), `${name} remains an explicit domain primitive`);
}
assert.ok(!fs.existsSync(path.join(root, 'docs')), 'development-only audit documents are not part of the project archive');
console.log('Settings shared primitive contracts: PASS');
NODE
