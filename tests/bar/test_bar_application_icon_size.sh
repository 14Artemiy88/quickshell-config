#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
OPTIONS="$ROOT/js/bar/BarSettings.js"
MODEL="$ROOT/js/bar/BarModel.js"
BAR="$ROOT/components/Bar.qml"
SECTION="$ROOT/components/settings/sections/SettingsBarSection.qml"
SUITE="$ROOT/tests/qml/bar/running_apps.qml"

qsw_assert_contains "$OPTIONS" 'applicationIconSize: 21' 'legacy profiles retain the established 21px app icon size'
qsw_assert_contains "$OPTIONS" 'applicationIconSize: [12, 26]' 'app icon size is bounded to a compact usable range'
qsw_assert_contains "$MODEL" 'function applicationSlotsForBarWidgetOrder(screenWidth, statusWidths, order, progress, applicationIconSize)' 'horizontal app capacity accounts for configured icon size'
qsw_assert_contains "$MODEL" 'var itemWidth = Math.max(27, iconSize + 6)' 'horizontal app tile width grows only when icons exceed the legacy slot'
qsw_assert_contains "$MODEL" 'function applicationSlotsForVerticalBarWidgetOrder(maximumLength, statusHeights, order, progress, applicationIconSize)' 'vertical app capacity accounts for configured icon size'
qsw_assert_contains "$MODEL" 'var itemHeight = Math.max(28, iconSize + 7)' 'vertical app tile height grows only when icons exceed the legacy slot'
qsw_assert_contains "$BAR" 'readonly property int applicationIconSize: barOptions.applicationIconSize' 'Bar reads the selected icon size from the active profile'
qsw_assert_contains "$BAR" 'readonly property int applicationTileWidth: Math.max(27, applicationIconSize + 6)' 'Bar allocates sufficient horizontal tile space'
qsw_assert_contains "$BAR" 'readonly property int applicationTileHeight: Math.max(28, applicationIconSize + 7)' 'Bar allocates sufficient vertical tile space'
qsw_assert_count "$BAR" 'width: root.applicationIconSize' 2 'both Plasma QIcon and image fallback render at the configured size'
qsw_assert_contains "$BAR" 'root.applicationTileWidth' 'application list geometry follows the selected icon size'
qsw_assert_contains "$SECTION" 'label: "Размер иконок"' 'Applications subtab exposes the app icon size setting'
qsw_assert_contains "$SECTION" 'settingsSearchId: "bar-application-icon-size"' 'app icon size is searchable'
qsw_assert_contains "$SECTION" 'settingsSearchSubTabIndex: 1' 'app icon size search stays scoped to the Applications subtab'
qsw_assert_contains "$SECTION" 'targetProperty: "applicationIconSize"' 'app icon size uses the profile-backed settings proxy'
qsw_assert_contains "$SECTION" 'applicationIconSize' 'app icon size participates in the Applications dirty scope'
qsw_assert_contains "$SUITE" 'application icon size is profile-backed, bounded, and changes app capacity' 'QML suite covers normalization and horizontal/vertical slot capacity'
qsw_assert_delimiter_balance "$BAR" 'Bar icon-size QML delimiters'
qsw_assert_delimiter_balance "$SECTION" 'Bar icon-size settings QML delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Bar icon-size QML test delimiters'
printf 'Bar app icon size: profile normalization, settings UI, tile geometry, and capacity: OK\n'
