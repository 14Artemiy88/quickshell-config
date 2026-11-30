#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const section = fs.readFileSync(path.join(root, 'components/settings/sections/SettingsHotkeysSection.qml'), 'utf8');
const rows = fs.readFileSync(path.join(root, 'components/settings/sections/HotkeyActionRows.qml'), 'utf8');
assert.strictEqual((section.match(/showFrame: true/g) || []).length, 9, 'all hotkey action groups retain visual frames inside their subtabs');
assert.strictEqual((section.match(/settingsSearchSubTabIndex: [0-2]/g) || []).length, 9, 'all frames route search to their parent subtab');
const assignButton = rows.indexOf('onClicked: if (root.controller) root.controller.toggleRecording(modelData.id)');
const preservedSlot = rows.indexOf('// Preserve the established action/assign/clear/reset/chord columns.');
const clearButton = rows.indexOf('tooltip: "Очистить сочетание"');
const resetButton = rows.indexOf('tooltip: "Сбросить к сочетанию по умолчанию"');
const assignedKeys = rows.indexOf('text: root.controller ? root.controller.sequenceLabel(modelData.id)');
assert(assignButton >= 0 && preservedSlot >= 0 && clearButton >= 0 && resetButton >= 0 && assignedKeys >= 0,
    'shared row component contains assign, clear, reset and active chord controls');
assert(assignButton < preservedSlot && preservedSlot < clearButton && clearButton < resetButton && resetButton < assignedKeys,
    'the assigned chord remains right of all control buttons');
assert(/width: 78\s+height: 28/.test(rows), 'the spacer preserves the established clear/reset button columns');
assert(/labelElide: Text\.ElideRight[\s\S]*?label: modelData\.label/.test(rows), 'long action names are elided rather than overlapping controls');
assert(/width: 78[\s\S]*?elide: Text\.ElideRight/.test(rows), 'the active chord label remains bounded');
assert(section.includes('HotkeyActionRows {') && section.includes('controller: root'), 'each logical frame delegates rows through the shared component');
console.log('Hotkey frames in subtabs: stable row control positions, bounded labels and search routing: PASS');
NODE
