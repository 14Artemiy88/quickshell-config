#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SECTIONS="$ROOT/components/settings/sections"
source "$ROOT/tests/lib/assertions.sh"
for file in SettingsGeneralSection.qml SettingsInterfaceSection.qml SettingsTimersSection.qml SettingsPlayerSection.qml SettingsPlayerAnimationSection.qml SettingsWeatherSection.qml SettingsCalendarSection.qml SettingsCavaSection.qml SettingsCpuRamSection.qml SettingsNetworkSection.qml SettingsVolumeSection.qml SettingsWindowSection.qml SettingsLauncherSection.qml SettingsColorsSection.qml; do
    path="$SECTIONS/$file"; [[ -f "$path" ]] || { echo "Missing $path" >&2; exit 1; }
    qsw_assert_contains "$path" 'SettingsGroup {'; qsw_assert_contains "$path" 'showFrame: true'
done
for file in SettingsMopidySection.qml SettingsMopidyTimeSection.qml SettingsMopidyIconsSection.qml SettingsMopidyStatusSection.qml SettingsMopidyAnimationSection.qml; do
    path="$SECTIONS/mopidy/$file"; [[ -f "$path" ]] || { echo "Missing $path" >&2; exit 1; }
    qsw_assert_contains "$path" 'SettingsGroup {'; qsw_assert_contains "$path" 'showFrame: true'
done
PLAYER_PAGE="$ROOT/components/settings/pages/SettingsPlayerPage.qml"
qsw_assert_ancestor_object_contains "$PLAYER_PAGE" 'SettingsGroup {' 'label: "Плеер (мс)"' 'visible: root.host && root.host.currentPageId === "player" && root.host.currentPageSubTabIndex === 0'
MOPIDY="$SECTIONS/mopidy/SettingsMopidyIconsSection.qml"; CPU="$SECTIONS/SettingsCpuRamSection.qml"
for title in 'Порядок верхней панели' 'Иконки'; do qsw_assert_count "$MOPIDY" "$title" 1; qsw_assert_ancestor_object_contains "$MOPIDY" 'SettingsGroup {' "text: \"$title\"" 'showFrame: true'; done
qsw_assert_count "$MOPIDY" 'showFrame: true' 3
qsw_assert_count "$CPU" 'Top Apps — отображение' 1
qsw_assert_count "$CPU" 'heading: "Список приложений"' 1
qsw_assert_ancestor_object_contains "$CPU" 'SettingsGroup {' 'text: "Top Apps — отображение"' 'showFrame: false'
qsw_assert_ancestor_object_contains "$CPU" 'SettingsGroup {' 'heading: "Список приложений"' 'showFrame: true'
for toggle_revealed_guard in \
 'Показывать заголовки CPU и памяти|Заголовки|Config.topAppsShowHeaders' \
 'Показывать полосы нагрузки|Положение и размер полос|Config.topAppsShowBars' \
 'Показывать строку «Система/прочее»|Строка «Система/прочее»|Config.topAppsShowSystemRemainder'; do
    toggle="${toggle_revealed_guard%%|*}"; rest="${toggle_revealed_guard#*|}"; revealed="${rest%%|*}"; guard="${rest#*|}"
    qsw_assert_count "$CPU" "$toggle" 1
    qsw_assert_ancestor_object_contains "$CPU" 'SettingsGroup {' "$toggle" 'showFrame: true'
    qsw_assert_ancestor_object_contains "$CPU" 'SettingsGroup {' "$toggle" "$revealed"
    qsw_assert_ancestor_object_contains "$CPU" 'SettingsGroup {' "$toggle" "$guard"
    qsw_assert_ancestor_object_contains "$CPU" 'SettingsGroup {' "$toggle" 'host.currentPageId === "cpuRam"'
    qsw_assert_ancestor_object_not_contains "$CPU" 'SettingsGroup {' "$toggle" "visible: host && host.currentPageId === \"cpuRam\" && host.currentPageSubTabIndex === 2 && $guard"
done
qsw_assert_section_count "$CPU" 'currentPageSubTabIndex === 2' 'currentPageSubTabIndex === 3' 'showFrame: true' 5
qsw_assert_count "$CPU" 'heading: "Цвета полос нагрузки"' 1
qsw_assert_ancestor_object_contains "$CPU" 'SettingsGroup {' 'heading: "Цвета полос нагрузки"' 'showFrame: true'
qsw_assert_ancestor_object_contains "$CPU" 'MorphGeometry {' 'id: topAppsBarColorsMorph' 'visible: host &&'
for title in topAppsCpuHeaderTitleField topAppsRamHeaderTitleField 'Положение и размер полос' 'Цвета полос нагрузки' 'Строка «Система/прочее»'; do qsw_assert_ancestor_object_contains "$CPU" 'SettingsGroup {' "$title" 'showFrame: true'; done
echo 'Settings frame layout consistency: OK'
