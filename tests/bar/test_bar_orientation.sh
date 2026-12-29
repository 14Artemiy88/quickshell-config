#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
OPTIONS="$ROOT/js/bar/BarSettings.js"
MODEL="$ROOT/js/bar/BarModel.js"
BAR="$ROOT/components/Bar.qml"
SLOT="$ROOT/components/primitives/BarVisibilitySlot.qml"
SECTION="$ROOT/components/settings/sections/SettingsBarSection.qml"
MODULES="$ROOT/components/settings/sections/SettingsModulesSection.qml"
SUITE="$ROOT/tests/qml/bar/running_apps.qml"

for file in "$OPTIONS" "$MODEL" "$BAR" "$SLOT" "$SECTION" "$MODULES" "$SUITE"; do
    [[ -s "$file" ]] || { echo "Bar orientation source is missing: $file" >&2; exit 1; }
done

qsw_assert_contains "$OPTIONS" 'orientation: "horizontal"' 'legacy profiles keep the horizontal layout by default'
qsw_assert_contains "$OPTIONS" 'result.orientation = String(source.orientation || "horizontal").trim().toLowerCase() === "vertical"' 'only the supported vertical value is normalized into the profile'
qsw_assert_contains "$MODEL" 'function applicationSlotsForVerticalBarWidgetOrder(maximumLength, statusHeights, order, progress, applicationIconSize)' 'vertical application capacity uses the remaining primary-axis length'
qsw_assert_contains "$MODEL" 'function barWidgetCrossSize(widths, progress)' 'vertical capsule width follows the widest visible child'
qsw_assert_contains "$MODEL" 'function barWidgetConfiguredCrossSize(configuredThickness, automaticThickness, maximumThickness)' 'explicit vertical thickness is exact while zero selects content sizing'
qsw_assert_contains "$BAR" 'readonly property bool verticalOrientation: barOptions.orientation === "vertical"' 'Bar derives its orientation from the active Bar profile'
qsw_assert_contains "$BAR" 'BarModel.applicationSlotsForVerticalBarWidgetOrder' 'vertical apps reserve status heights before the list is populated'
qsw_assert_contains "$BAR" 'BarModel.barWidgetCrossSize' 'vertical capsule cross-axis size follows its content'
qsw_assert_contains "$BAR" 'BarModel.barWidgetConfiguredCrossSize(configuredCapsuleHeight, capsulePreferredWidth, maximumCapsuleWidth)' 'vertical capsule uses the explicit configured thickness instead of treating it as a minimum'
qsw_assert_contains "$BAR" 'vertical: root.verticalOrientation' 'visibility slots animate their primary axis in vertical mode'
qsw_assert_contains "$BAR" 'columns: root.verticalOrientation ? 1 : Math.max(1, root.displayApplications.length)' 'running applications become a single vertical icon column'
qsw_assert_contains "$BAR" 'root.verticalOrientation ? root.widgetY("gmail")' 'Gmail follows the selected top-to-bottom order while retaining its input region'
qsw_assert_contains "$BAR" 'height: root.verticalOrientation ? (dividerProgress > 0.001 ? 1 : 0) : 18' 'per-widget dividers become horizontal in vertical mode'
qsw_assert_contains "$BAR" 'model: root.widgetLayout.visibleOrder.filter' 'each enabled divider follows its widget in the saved order'
qsw_assert_contains "$SLOT" 'property bool vertical: false' 'the shared Bar slot supports both axis orientations'
qsw_assert_contains "$SECTION" 'model: ["Горизонтальная", "Вертикальная"]' 'the Bar settings page exposes both orientations'
qsw_assert_contains "$SECTION" 'settings.setBarSetting("orientation", "vertical", true)' 'orientation changes persist immediately and remain in the Bar page Save/Reset scope'
qsw_assert_contains "$SECTION" 'Порядок сверху вниз' 'the widget order description follows the chosen orientation'
qsw_assert_contains "$MODULES" 'Максимальная длина вертикальной капсулы' 'Modules geometry explains the vertical main-axis limit'
qsw_assert_contains "$MODULES" 'Точная ширина (толщина) вертикальной капсулы Bar; 0 — автоматически по содержимому' 'vertical cross-axis geometry explains exact explicit thickness and zero-as-auto'
qsw_assert_contains "$SECTION" 'Width — её точную толщину; 0 включает автоматическую толщину' 'the vertical orientation description clarifies fixed and automatic cross-axis sizing'
qsw_assert_contains "$MODULES" 'var screenLength = screen ? Number(barIsVertical() ? screen.height : screen.width)' 'Bar length limits use the correct screen axis'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 74 ]] || { echo 'Bar QML suite must contain seventy-four cases' >&2; exit 1; }
grep -Fq 'Test.finish("bar-running-apps", 74)' "$SUITE" || { echo 'Bar QML suite result count is not finalized' >&2; exit 1; }
qsw_assert_delimiter_balance "$BAR" 'orientation-aware Bar QML delimiters'
qsw_assert_delimiter_balance "$SECTION" 'orientation settings QML delimiters'
qsw_assert_delimiter_balance "$MODULES" 'orientation-aware geometry QML delimiters'
qsw_assert_delimiter_balance "$SLOT" 'orientation-aware visibility slot QML delimiters'

printf 'Bar orientation: profile normalization, axis layout, vertical apps, geometry and settings: OK\n'
