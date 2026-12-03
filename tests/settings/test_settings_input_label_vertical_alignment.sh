#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SECTIONS="$ROOT/components/settings/sections"
NUMBER="$ROOT/components/settings/primitives/SettingsNumberField.qml"
COLOR="$ROOT/components/settings/primitives/SettingsColorField.qml"
FONT="$ROOT/components/settings/primitives/SettingsFontField.qml"
ROW="$ROOT/components/settings/primitives/SettingsRow.qml"
mapfile -d '' qml_files < <(find "$SECTIONS" -type f -name '*.qml' -print0 | sort -z)
row_default=0
grep -Fq 'property real labelHeight: 30' "$ROW" && row_default=1
awk -v row_primitive_default="$row_default" -f "$ROOT/tests/lib/settings_label_alignment.awk" "${qml_files[@]}"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_marked_block_contains "$NUMBER" 'SettingsLabel {' 'height: root.height' 'SettingsNumberField label matches control height'
qsw_assert_marked_block_contains "$COLOR" 'SettingsLabel {' 'height: root.fieldHeight' 'SettingsColorField label matches field height'
qsw_assert_marked_block_contains "$FONT" 'SettingsLabel {' 'height: root.fieldHeight' 'SettingsFontField label matches field height'
