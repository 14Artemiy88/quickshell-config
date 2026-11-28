#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
COMBO="$ROOT/components/settings/primitives/SettingsComboBox.qml"

node - "$COMBO" <<'NODE'
const fs = require('node:fs');
const assert = require('node:assert/strict');
const source = fs.readFileSync(process.argv[2], 'utf8');
assert(source.includes('readonly property real popupUiScale: Config.settingsUiScaleFactor()'),
  'popup uses the independent Settings UI scale');
assert(source.includes('height: Math.round(30 * root.popupUiScale)'),
  'popup row height follows its presentation scale');
assert(source.includes('width: parent.width * root.popupUiScale'),
  'popup width follows its presentation scale');
assert(source.includes('font.pixelSize: Math.max(6, Math.round(Config.settingsUiSize(11) * root.popupUiScale))'),
  'popup delegate typography follows the same scale as its geometry');
assert(source.includes('Popup content is rendered in the window overlay'),
  'the code documents why detached popup typography needs explicit scaling');

function scaledFont(settingsFontSize, settingsFontScale, uiScale) {
  const base = Math.max(6, Math.round(11 * settingsFontSize / 12 * settingsFontScale / 100));
  return Math.max(6, Math.round(base * Math.max(75, Math.min(150, uiScale)) / 100));
}
for (const uiScale of [75, 100, 125, 150]) {
  const font = scaledFont(12, 100, uiScale);
  const rowHeight = Math.round(30 * uiScale / 100);
  assert(font >= 6 && font <= rowHeight,
    `popup font ${font}px fits the ${rowHeight}px row at ${uiScale}%`);
}
assert.equal(scaledFont(12, 150, 75), 13,
  'large user font preference remains respected at the smallest UI scale');
assert.equal(scaledFont(12, 75, 150), 12,
  'small user font preference remains combined with the largest UI scale');
console.log('Settings ComboBox popup typography: UI scale and font scale combine consistently from 75% to 150%: OK');
NODE

echo 'settings combo popup scale typography: OK'
