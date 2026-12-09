#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
registry="$ROOT/js/settings/SettingsPageRegistry.js"; widget="$ROOT/components/settings/SettingsWidget.qml"
nav="$ROOT/components/settings/SettingsNavigation.qml"; host="$ROOT/components/settings/SettingsPageHost.qml"
section="$ROOT/components/settings/sections/SettingsLauncherSection.qml"; launcher="$ROOT/components/launcher/Launcher.qml"
config="$ROOT/Config.qml"; defaults="$ROOT/js/settings/SettingsDefaults.js"; persist="$ROOT/js/settings/SettingsPersistence.js"
apply_visual="$ROOT/js/settings/SettingsApplySystemVisual.js"; resets="$ROOT/js/settings/SettingsResets.js"
qsw_assert_contains "$registry" '{ id: "launcher", label: "Лаунчер", symbol: "⌕", description:'
for page_id in launcher launcherSearch launcherTabs launcherProjects launcherActions launcherAnimation launcherApplications; do
    qsw_assert_contains "$registry" "id: \"$page_id\"" "Launcher page $page_id is registered"
    qsw_assert_contains "$registry" "groupId: \"launcher\"" "Launcher page $page_id belongs to the folder"
    qsw_assert_contains "$section" "\"$page_id\"" "Launcher section routes $page_id"
done
qsw_assert_contains "$widget" 'if (!SettingsPageRegistry.navigationGroupForId(key)) return'
qsw_assert_contains "$widget" 'launcher: false'
qsw_assert_contains "$config" 'settingsNavigationCollapsedGroups'
qsw_assert_contains "$defaults" 'launcher: false'
qsw_assert_contains "$nav" 'settingsNavigationGroupCollapsed(modelData.id)'
qsw_assert_contains "$nav" 'modelData.items.length > 1'
qsw_assert_contains "$host" 'root.host.currentPageSubTabs.length > 0'
qsw_assert_contains "$host" 'SettingsSubTab'
for definition in \
    '{ id: "launcher", saveScope: "launcher", subTabs: ["Общее", "Навигация", "Оформление", "Поиск"] }' \
    '{ id: "launcherSearch", saveScope: "launcher", subTabs: ["Приложения", "Действия", "Схемы", "Обои"] }' \
    '{ id: "launcherActions", saveScope: "launcher", subTabs: ["Переходы", "Инструменты", "Пользовательские"] }'; do
    qsw_assert_contains "$registry" "$definition" 'Launcher page contains meaningful subtabs'
done
for id in launcherTabs launcherProjects launcherAnimation launcherApplications; do qsw_assert_contains "$registry" "id: \"$id\", saveScope: \"launcher\", subTabs: []"; done
for token in \
    'Config.launcherShowNavigationHints' 'heading: "Панель подсказок"' 'label: "Отображать панель подсказок"' \
    'id: launcherNavigationHintsControlsClip' 'height: Config.launcherShowNavigationHints ? launcherNavigationHintsControls.implicitHeight : 0' \
    'opacity: Config.launcherShowNavigationHints ? 1 : 0' 'Behavior on height' 'Behavior on opacity' \
    'minimum: 0' 'maximum: 48' 'heading: "Оформление текста подсказок"' 'offsetXProperty: "launcherNavigationHintsTextX"' 'offsetYProperty: "launcherNavigationHintsTextY"' 'offsetMinimum: -48' 'offsetMaximum: 48'; do
    qsw_assert_contains "$section" "$token"
done
qsw_assert_contains "$launcher" 'Layout.preferredHeight: Config.launcherNavigationHintsHeight'
qsw_assert_contains "$launcher" 'Layout.minimumHeight: 0'
qsw_assert_not_contains "$launcher" 'Layout.maximumHeight: Config.launcherNavigationHintsHeight'
qsw_assert_contains "$launcher" 'transform: Translate { x: Config.launcherNavigationHintsTextX; y: Config.launcherNavigationHintsTextY }'
for pair in 'launcherNavigationHintsHeight:24' 'launcherNavigationHintsTextX:0' 'launcherNavigationHintsTextY:0'; do
    key="${pair%%:*}"; value="${pair#*:}"
    qsw_assert_contains "$config" "property int $key: SettingsDefaults.value(\"$key\")" 'Config reads Launcher hint settings from shared defaults'
    qsw_assert_contains "$defaults" "$key: $value"
    qsw_assert_contains "$persist" "$key: config.$key"
    qsw_assert_contains "$apply_visual" "\"$key\""
    qsw_assert_contains "$resets" "\"$key\""
done
printf 'Launcher settings folder, nested subtabs, and animated hint settings visibility: OK\n'
