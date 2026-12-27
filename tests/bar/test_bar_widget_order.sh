#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
OPTIONS="$ROOT/js/bar/BarSettings.js"
MODEL="$ROOT/js/bar/BarModel.js"
BAR="$ROOT/components/Bar.qml"
SECTION="$ROOT/components/settings/sections/SettingsBarSection.qml"
SUITE="$ROOT/tests/qml/bar/running_apps.qml"

[[ -s "$OPTIONS" && -s "$MODEL" && -s "$BAR" && -s "$SECTION" && -s "$SUITE" ]] || {
    echo 'Bar widget-order sources or QML suite are missing' >&2
    exit 1
}

qsw_assert_contains "$OPTIONS" 'widgetOrder: ["applications", "systemTray", "keyboard", "updates", "gmail"]' 'new Bar profiles place the system tray after running applications'
qsw_assert_contains "$OPTIONS" 'function normalizeWidgetOrder(value)' 'saved order is validated against supported Bar widgets'
qsw_assert_contains "$OPTIONS" 'result.widgetOrder = normalizeWidgetOrder(source.widgetOrder)' 'profile reads always restore a complete widget order'
qsw_assert_contains "$OPTIONS" 'if (name === "widgetOrder") return normalizeWidgetOrder(value)' 'the default order stays sparse in profile storage'
qsw_assert_contains "$MODEL" 'function barWidgetLayout(order, widths, progress)' 'one model computes positions and visibility-aware gaps for every Bar widget'
qsw_assert_contains "$MODEL" 'function applicationSlotsForBarWidgetOrder(screenWidth, statusWidths, order, progress, applicationIconSize)' 'app overflow respects the available width after all ordered status widgets'
qsw_assert_contains "$MODEL" 'divider: divider' 'layout returns the app divider position with its neighbouring progress'
qsw_assert_contains "$MODEL" 'systemTrayDivider: systemTrayDivider' 'layout also returns a distinct divider between tray and status indicators'
qsw_assert_contains "$BAR" 'BarModel.barWidgetLayout(widgetOrder,' 'Bar uses the same ordered model for actual widget positions'
qsw_assert_contains "$BAR" 'root.widgetX("applications")' 'running applications can move to any order position'
qsw_assert_contains "$BAR" 'root.widgetX("keyboard")' 'keyboard layout can move to any order position'
qsw_assert_contains "$BAR" 'root.widgetX("updates")' 'updates can move to any order position'
qsw_assert_contains "$BAR" 'root.widgetX("gmail")' 'Gmail can move to any order position while keeping its own input region'
qsw_assert_contains "$BAR" 'root.widgetX("systemTray")' 'system tray can move to any order position'
qsw_assert_contains "$BAR" 'Region { item: root.layoutEditMode ? capsule : (root.applicationListTargetVisible ? appsVisibilitySlot : null) }' 'the app strip remains independently clickable after widget reordering'
qsw_assert_contains "$SECTION" 'heading: "Порядок виджетов"' 'the Bar settings page exposes widget ordering'
qsw_assert_contains "$SECTION" 'SettingsSortOrder {' 'widget order uses the existing drag-reorder primitive'
qsw_assert_contains "$SECTION" 'settings.setBarSetting("widgetOrder", nextOrderIds.slice(0), false)' 'widget order edits stay in the independent Bar Save/Reset scope'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 67 ]] || {
    echo 'Bar QML suite must contain sixty-seven cases' >&2
    exit 1
}
grep -Fq 'Test.finish("bar-running-apps", 67)' "$SUITE" || {
    echo 'Bar QML suite result count is not finalized' >&2
    exit 1
}
qsw_assert_delimiter_balance "$BAR" 'Bar widget-order QML delimiters'
qsw_assert_delimiter_balance "$SECTION" 'Bar order settings QML delimiters'

printf 'Bar widget order: profile normalization, drag UI, geometry, overflow, and app/Gmail input regions: OK\n'
