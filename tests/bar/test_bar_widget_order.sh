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

qsw_assert_contains "$OPTIONS" 'widgetOrder: ["applications", "separator-1", "systemTray", "separator-2", "keyboard", "updates", "gmail", "custom"]' 'new Bar profiles model separators as independent ordered items'
qsw_assert_contains "$OPTIONS" 'function normalizeWidgetOrder(value, source)' 'saved order is validated against supported Bar widgets'
qsw_assert_contains "$OPTIONS" 'result.widgetOrder = normalizeWidgetOrder(source.widgetOrder, source)' 'profile reads always restore a complete widget order'
qsw_assert_contains "$OPTIONS" 'var legacyDefaultOrder = ["applications", "systemTray", "keyboard", "updates", "gmail"]' 'legacy pre-separator default is recognized for sparse-profile migration'
qsw_assert_contains "$OPTIONS" 'var legacyOrderMatches = Array.isArray(value) && value.length === legacyDefaultOrder.length' 'legacy sparse order is matched by its exact stored sequence'
qsw_assert_contains "$OPTIONS" '|| legacyOrderMatches' 'legacy order is treated as default without accepting partially customized values' 
qsw_assert_contains "$MODEL" 'function barWidgetLayout(order, widths, progress)' 'one model computes positions and visibility-aware gaps for every Bar widget'
qsw_assert_contains "$MODEL" 'function applicationSlotsForBarWidgetOrder(screenWidth, statusWidths, order, progress, applicationIconSize)' 'app overflow respects the available width after all ordered status widgets'
qsw_assert_contains "$MODEL" 'barWidgetLayout(order, widths, progress)' 'horizontal app capacity calls the shared layout without undeclared separator state'
qsw_assert_contains "$MODEL" 'barWidgetLayout(order, heights, progress)' 'vertical app capacity calls the shared layout without undeclared separator state'
qsw_assert_contains "$MODEL" 'dividerPositions: dividerPositions' 'layout returns positions for each standalone separator'
qsw_assert_contains "$MODEL" 'dividerPositions[current] = cursor + 7 * itemProgress[current]' 'separator center is offset by half of its fifteen-pixel layout slot'
qsw_assert_contains "$BAR" 'root.widgetLayout.dividerPositions[modelData]' 'separator rendering uses the centered position instead of the slot origin'
qsw_assert_contains "$MODEL" 'function isSeparator(id)' 'layout recognizes standalone separator entries in the ordered list'
qsw_assert_contains "$BAR" 'BarModel.barWidgetLayout(widgetOrder,' 'Bar uses the same ordered model for actual widget positions'
qsw_assert_contains "$BAR" 'root.widgetX("applications")' 'running applications can move to any order position'
qsw_assert_contains "$BAR" 'root.widgetX("keyboard")' 'keyboard layout can move to any order position'
qsw_assert_contains "$BAR" 'root.widgetX("updates")' 'updates can move to any order position'
qsw_assert_contains "$BAR" 'root.widgetX("gmail")' 'Gmail can move to any order position while keeping its own input region'
qsw_assert_contains "$BAR" 'root.widgetX("systemTray")' 'system tray can move to any order position'
qsw_assert_contains "$BAR" 'root.widgetX("custom")' 'custom widget group can move to any order position'
qsw_assert_contains "$BAR" 'Region { item: root.layoutEditMode ? capsule : (root.applicationListTargetVisible ? appsVisibilitySlot : null) }' 'the app strip remains independently clickable after widget reordering'
qsw_assert_contains "$SECTION" 'heading: "Порядок виджетов"' 'the Bar settings page exposes widget ordering'
qsw_assert_contains "$SECTION" 'SettingsSortOrder {' 'widget order uses the existing drag-reorder primitive'
qsw_assert_contains "$SECTION" 'settings.setBarSetting("widgetOrder", nextOrderIds.slice(0), true)' 'widget order edits persist immediately and stay in the independent Bar Save/Reset scope'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 74 ]] || {
    echo 'Bar QML suite must contain seventy-four cases' >&2
    exit 1
}
grep -Fq 'Test.finish("bar-running-apps", 74)' "$SUITE" || {
    echo 'Bar QML suite result count is not finalized' >&2
    exit 1
}
qsw_assert_delimiter_balance "$BAR" 'Bar widget-order QML delimiters'
qsw_assert_delimiter_balance "$SECTION" 'Bar order settings QML delimiters'

printf 'Bar widget order: profile normalization, drag UI, geometry, overflow, and app/Gmail input regions: OK\n'

qsw_assert_contains "$OPTIONS" 'var legacySeparators = [' 'all legacy per-block separator settings have a migration mapping'
qsw_assert_contains "$OPTIONS" 'separatorCustom' 'legacy custom-widget separators are migrated too'
qsw_assert_contains "$SECTION" 'text: "Добавить разделитель"' 'Bar settings can add standalone separator entities'
qsw_assert_contains "$SECTION" 'removeHandler: function(separatorId)' 'individual separators can be removed from the order'
qsw_assert_contains "$SECTION" 'next.push("separator-" + number)' 'new separators receive stable unique IDs'
qsw_assert_contains "$SECTION" 'String(id).indexOf("separator-") === 0' 'all saved separator entities appear in the reorder list'
