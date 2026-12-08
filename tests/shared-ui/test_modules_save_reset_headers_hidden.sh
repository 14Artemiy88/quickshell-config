#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/settings/sections/SettingsModulesSection.qml"
qsw_assert_not_contains "$source_file" 'text: "Сохр."' 'Save caption removed'
qsw_assert_not_contains "$source_file" 'text: "Сброс"' 'Reset caption removed'
qsw_assert_contains "$source_file" 'SettingsSaveButton {' 'Save action remains'
qsw_assert_contains "$source_file" 'SettingsResetButton {' 'Reset action remains'
qsw_assert_contains "$source_file" 'actionAvailable: host && host.profileController.canSaveScope' 'Save availability binding'
qsw_assert_contains "$source_file" 'actionAvailable: host.profileController.canResetScope' 'Reset availability binding'
qsw_assert_contains "$source_file" 'tooltip: "Сбросить параметры строки модуля"' 'Reset tooltip describes the local Modules-row scope'
echo 'Modules section keeps Save/Reset header controls hidden where required: OK'
