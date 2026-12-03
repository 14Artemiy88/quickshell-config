#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"
WIDGET="$ROOT/components/settings/SettingsNavigation.qml"
source "$ROOT/tests/lib/assertions.sh"
start='heading: "Поиск"'; end='SettingsGroup {'
for token in \
    'changeKeys: ({ keys: ["settingsSearchVisible", "settingsSearchHighlightColor", "settingsSearchHighlightBorderWidth", "settingsSearchMatchCountFontSize"] })' \
    'text: "Показывать поиск в боковой панели"' \
    'label: "Цвет рамки совпадений поиска"' \
    'label: "Толщина рамки совпадений"' \
    'label: "Размер шрифта счётчиков"' \
    'targetProperty: "settingsSearchMatchCountFontSize"' \
    'height: Config.settingsSearchVisible ? implicitHeight : 0' \
    'opacity: Config.settingsSearchVisible ? 1 : 0' \
    'enabled: Config.settingsSearchVisible' \
    'Behavior on height' 'Behavior on opacity' \
    'Config.animationDuration(180, "size")' \
    'Config.animationDuration(140, "appearance")'; do
    qsw_assert_section_contains "$WINDOW" "$start" "$end" "$token" 'search options stay in one independent framed group'
done
qsw_assert_section_before "$WINDOW" "$start" "$end" 'text: "Показывать поиск в боковой панели"' 'height: Config.settingsSearchVisible ? implicitHeight : 0' 'search toggle remains visible above conditional options'
qsw_assert_prefix_not_contains "$WINDOW" "$start" 'settingsSearchHighlightColor' 'search color is not left in the general frame'
qsw_assert_prefix_not_contains "$WINDOW" "$start" 'settingsSearchHighlightBorderWidth' 'search border width is not left in the general frame'
for token in \
    'id: settingsSearchContainer' \
    'height: Config.settingsSearchVisible ? 30 : 0' \
    'opacity: Config.settingsSearchVisible ? 1 : 0' \
    'Behavior on height' 'Behavior on opacity' \
    'spacing: Config.settingsSearchVisible ? 8 : 0'; do
    qsw_assert_section_contains "$WIDGET" 'id: root' 'id: mainSettingsTabs' "$token" 'sidebar search container collapses and fades with shared animation settings'
done
qsw_assert_contains "$WINDOW" 'host.clearSettingsSearchQuery()' 'hiding search clears stale query'
qsw_assert_contains "$WINDOW" 'settingsSearchVisible' 'search settings remain in Settings Window'
echo 'settings search options group and animations: OK'
