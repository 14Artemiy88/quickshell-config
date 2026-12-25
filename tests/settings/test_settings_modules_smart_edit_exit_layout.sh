#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
source "$ROOT/tests/lib/assertions.sh"
qml="$ROOT/components/settings/sections/SettingsModulesSection.qml"
for token in 'visible: true' 'disabledTextColor: Config.accent' 'disabledBorderColor: Config.baseColor'; do
    qsw_assert_section_contains "$qml" 'id: layoutEditButton' 'onClicked: host.layoutEditRequested()' "$token" 'Smart Editing button'
done
qsw_assert_contains "$qml" 'Скрывает окно настроек и позволяет перетаскивать видимые модули, включая Dashboard, Launcher, Bar и Окно питания, мышью.' 'Smart Editing description'
qsw_assert_contains "$qml" 'Esc — завершить редактирование и вернуться сюда.' 'Smart Editing escape description'
qsw_assert_contains "$ROOT/shell.qml" 'Bar { layoutEditMode: shell.layoutEditMode; layoutEditor: moduleLayoutEditorWindow }' 'Bar is connected to the common Smart Editing controller'
qsw_assert_contains "$ROOT/components/Bar.qml" 'Settings.beginGeometryDrag("bar")' 'Bar joins the shared Smart Editing drag workflow'
