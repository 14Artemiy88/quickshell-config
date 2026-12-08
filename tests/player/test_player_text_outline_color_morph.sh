#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/settings/sections/SettingsPlayerSection.qml"
EDITOR="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
qsw_assert_contains "$EDITOR" 'property string outlineEnabledLabel: "Обводка"' 'outline toggle belongs to the shared text editor'
qsw_assert_contains "$EDITOR" 'checked: root.currentOutlineValue("enabled") === true' 'shared outline toggle reads its role-specific state'
qsw_assert_contains "$EDITOR" 'onToggled: root.setOutlineValue("enabled", checked)' 'shared outline toggle writes through the common map'
qsw_assert_contains "$EDITOR" 'progress: root.hasOutlineSettings && root.currentOutlineValue("enabled") === true ? 1 : 0' 'outline controls retain animated visibility'
qsw_assert_contains "$EDITOR" 'label: root.outlineColorLabel' 'outline color control stays beside the text row'
qsw_assert_contains "$EDITOR" 'label: root.outlineWidthLabel' 'outline thickness control stays beside the text row'
qsw_assert_not_contains "$QML" 'text: "Обводка текста"' 'Player no longer owns a separate outline toggle'
qsw_assert_not_contains "$QML" 'outlineSettingsEnabled:' 'Player no longer wires the shared outline state manually'
qsw_assert_not_contains "$EDITOR" 'outlineColorProperty' 'outline color does not require consumer-specific Config keys'
qsw_assert_not_contains "$EDITOR" 'outlineWidthProperty' 'outline width does not require consumer-specific Config keys'
echo 'Player text outline editor morph: PASS'
