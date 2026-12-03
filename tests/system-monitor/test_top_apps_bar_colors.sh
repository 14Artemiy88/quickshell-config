#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
META="$ROOT/js/settings/SettingsMetadata.js"
COLORS="$ROOT/components/settings/sections/SettingsColorsSection.qml"
TOP_SETTINGS="$ROOT/components/settings/sections/SettingsCpuRamSection.qml"
TOP="$ROOT/components/TopApps.qml"
THEMES="$ROOT/js/settings/SettingsThemes.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"

for key in topAppsCpuBarColor topAppsRamBarColor topAppsCpuBarTrackColor topAppsRamBarTrackColor; do
    qsw_assert_contains "$CONFIG" "property color $key:" "$key Config property"
    qsw_assert_contains "$DEFAULTS" "$key:" "$key default"
    qsw_assert_contains "$META" "$key" "$key color metadata"
    qsw_assert_contains "$TOP_SETTINGS" "$key" "$key Top Apps setting"
    qsw_assert_contains "$TOP" "$key" "$key Top Apps usage"
done
qsw_assert_contains "$TOP_SETTINGS" 'Цвета полос нагрузки' 'Top Apps bar color section heading'
qsw_assert_contains "$TOP_SETTINGS" 'label: "CPU: цвет полосы"' 'CPU bar color field'
qsw_assert_contains "$TOP_SETTINGS" 'label: "RAM: цвет полосы"' 'RAM bar color field'
qsw_assert_before "$TOP_SETTINGS" 'text: "Показывать полосы нагрузки"' 'heading: "Цвета полос нагрузки"' 'bar color group follows visibility option'
qsw_assert_before "$TOP_SETTINGS" 'heading: "Цвета полос нагрузки"' 'text: "Показывать строку «Система/прочее»"' 'bar color group precedes next option group'
qsw_assert_section_contains "$TOP_SETTINGS" 'heading: "Цвета полос нагрузки"' 'text: "Показывать строку «Система/прочее»"' 'Отдельные цвета для заполнения полос CPU и RAM.' 'bar color group explanation'
qsw_assert_section_contains "$TOP_SETTINGS" 'heading: "Цвета полос нагрузки"' 'text: "Показывать строку «Система/прочее»"' 'CPU: цвет полосы' 'CPU color field belongs to group'
qsw_assert_section_contains "$TOP_SETTINGS" 'heading: "Цвета полос нагрузки"' 'text: "Показывать строку «Система/прочее»"' 'RAM: цвет полосы' 'RAM color field belongs to group'
qsw_assert_section_contains "$TOP_SETTINGS" 'id: topAppsBarColorsMorph' 'id: topAppsBarColorsGroup' 'Config.topAppsShowBars && host.currentPageId === "cpuRam" && host.currentPageSubTabIndex === 2' 'color morph follows Show bars and correct page'
qsw_assert_section_contains "$TOP_SETTINGS" 'id: topAppsBarColorsMorph' 'id: topAppsBarColorsGroup' 'progress: Config.topAppsShowBars ? 1 : 0' 'color morph visibility follows Show bars'
if grep -Fq 'label: "CPU: цвет полосы"' "$COLORS" || grep -Fq 'label: "RAM: цвет полосы"' "$COLORS"; then
    echo 'Top Apps colors should not remain in the Colors tab' >&2
    exit 1
fi
qsw_assert_contains "$PERSIST" 'colors[owner.colorNames[j]] = String(config[owner.colorNames[j]])' 'color persistence includes configured color names'
qsw_assert_contains "$SCHEMA" 'if (fallbackKey === "topAppsCpuBarColor" && savedPalette.accent !== undefined)' 'legacy CPU color fallback'
qsw_assert_contains "$SCHEMA" 'else if (fallbackKey === "topAppsRamBarColor" && savedPalette.ram !== undefined)' 'legacy RAM color fallback'
qsw_assert_contains "$SCHEMA" 'else if ((fallbackKey === "topAppsCpuBarTrackColor" || fallbackKey === "topAppsRamBarTrackColor")' 'legacy track color fallback'
for key in topAppsCpuBarColor topAppsRamBarColor topAppsCpuBarTrackColor topAppsRamBarTrackColor; do
    qsw_assert_count "$THEMES" "$key" 11 "$key appears in all built-in themes"
done

echo 'Top Apps bar colors are independently configurable, persisted and included in built-in themes: OK'
