#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsCpuRamSection.qml"
PRIMITIVE="$ROOT/components/settings/primitives/SettingsGroup.qml"
for heading in 'Заголовки' 'Положение и размер полос' 'Цвета полос нагрузки' 'Строка «Система/прочее»' 'Список приложений'; do
    marker="heading: \"$heading\""
    qsw_assert_count "$SECTION" "$marker" 1 "one Top Apps legend: $heading"
    object_type='SettingsGroup {'
    if [[ "$heading" == 'Заголовки' || "$heading" == 'Список приложений' ]]; then object_type='SettingsTextGroup {'; fi
    qsw_assert_ancestor_object_contains "$SECTION" "$object_type" "$marker" 'showFrame: true' "Top Apps group is framed: $heading"
    qsw_assert_ancestor_object_not_contains "$SECTION" "$object_type" "$marker" "text: \"$heading\"" "no duplicate Top Apps title: $heading"
    qsw_assert_ancestor_object_contains "$SECTION" "$object_type" "$marker" 'visible: host' "Top Apps frame remains visible by tab: $heading"
done
for heading in 'Положение и размер полос' 'Цвета полос нагрузки'; do
    qsw_assert_ancestor_object_contains "$SECTION" 'SettingsGroup {' "heading: \"$heading\"" 'showFrame: true' "separate visible Top Apps frame: $heading"
done
qsw_assert_ancestor_object_contains "$SECTION" 'MorphGeometry {' 'id: topAppsBarColorsMorph' 'Config.topAppsShowBars' 'color frame follows bars setting'
qsw_assert_ancestor_object_contains "$SECTION" 'MorphGeometry {' 'id: topAppsBarColorsMorph' 'normalizedProgress > 0.001' 'color frame remains through exit morph'
qsw_assert_contains "$PRIMITIVE" 'property string heading: ""' 'SettingsGroup exposes explicit heading'
qsw_assert_contains "$PRIMITIVE" 'readonly property string renderedHeading:' 'SettingsGroup computes rendered heading'
qsw_assert_contains "$PRIMITIVE" 'text: root.renderedHeading' 'SettingsGroup renders explicit heading'
qsw_assert_contains "$PRIMITIVE" 'if (root.heading.trim().length > 0)' 'explicit headings bypass child-order inference'
qsw_assert_contains "$PRIMITIVE" 'root.heading.trim().length > 0' 'explicit heading visibility is independent of child checkbox'
qsw_assert_delimiter_balance "$SECTION" 'Top Apps settings QML delimiter balance'
qsw_assert_delimiter_balance "$PRIMITIVE" 'SettingsGroup QML delimiter balance'
printf 'Top Apps explicit frame legends: OK\n'
