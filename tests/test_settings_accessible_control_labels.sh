#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HELPER="$ROOT/js/settings/SettingsAccessibility.js"
INPUT="$ROOT/components/settings/primitives/SettingsInputField.qml"
TEXT="$ROOT/components/settings/primitives/SettingsTextField.qml"
COMBO="$ROOT/components/settings/primitives/SettingsComboBox.qml"
CHECK="$ROOT/components/settings/primitives/SettingsCheckBox.qml"
NUMBER="$ROOT/components/settings/primitives/SettingsNumberField.qml"
COLOR="$ROOT/components/settings/primitives/SettingsColorField.qml"
FONT="$ROOT/components/settings/primitives/SettingsFontField.qml"

for file in "$HELPER" "$INPUT" "$TEXT" "$COMBO" "$CHECK" "$NUMBER" "$COLOR" "$FONT"; do
    test -s "$file"
done

# The helper must prefer explicit names and otherwise reuse the nearest shared SettingsRow label.
node - "$HELPER" <<'NODE'
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
const source = fs.readFileSync(process.argv[2], 'utf8').replace(/^\.pragma library\s*/, '');
const context = {};
vm.createContext(context);
vm.runInContext(source, context);
const row = { settingsSearchRowLabel: 'Размер времени', parent: null };
const wrapper = { parent: row };
const innerLayout = { parent: wrapper };
const field = { parent: innerLayout };
assert.strictEqual(context.ancestorRowLabel(field), 'Размер времени', 'nested field resolves nearest SettingsRow label');
assert.strictEqual(context.controlName(field, 'Явная подпись', 'Подсказка'), 'Явная подпись', 'explicit accessible label has priority');
assert.strictEqual(context.controlName(field, '', 'Подсказка'), 'Размер времени', 'row label takes priority over placeholder');
assert.strictEqual(context.controlName({ parent: null }, '', 'Плейсхолдер'), 'Плейсхолдер', 'placeholder is used only when no row label exists');
assert.strictEqual(context.controlName({ parent: null }, '', ''), '', 'helper does not invent a misleading generic name');
console.log('Settings accessibility label resolver: explicit, ancestor row, fallback and empty cases: OK');
NODE

# Every shared interactive settings primitive exposes its meaningful name to Qt Accessibility.
grep -Fq 'Accessible.name: root.resolvedAccessibleName' "$INPUT"
grep -Fq 'SettingsAccessibility.controlName(' "$INPUT"
grep -Fq 'Accessible.name: root.resolvedAccessibleName' "$COMBO"
grep -Fq 'Accessible.name: SettingsAccessibility.controlName(' "$CHECK"
grep -Fq 'accessibleLabel: root.label || root.settingsSearchLabel' "$NUMBER"
grep -Fq 'accessibleLabel: root.label || root.settingsSearchLabel' "$COLOR"
grep -Fq 'accessibleLabel: root.label || root.settingsSearchLabel' "$FONT"
grep -Fq 'accessibleLabel: root.settingsSearchLabel' "$TEXT"

# Row labels remain the single visible source of truth for nested form controls.
grep -Fq 'readonly property string settingsSearchRowLabel: root.label' "$ROOT/components/settings/primitives/SettingsRow.qml"

# Existing focus/keyboard behavior remains intact.
grep -Fq 'activeFocusOnTab: true' "$INPUT" || grep -Fq 'activeFocusOnTab: true' "$NUMBER"
grep -Fq 'Accessible.name: root.resolvedAccessibleName' "$COMBO"

echo 'settings accessible control labels: OK'
