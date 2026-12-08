#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
GROUP="$ROOT/components/settings/groups/SettingsTextGroup.qml"
STYLE="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
CALENDAR="$ROOT/components/settings/sections/SettingsCalendarSection.qml"

[[ -f "$GROUP" ]] || { echo 'SettingsTextGroup is missing' >&2; exit 1; }
qsw_assert_contains "$GROUP" 'SettingsGroup {' 'text settings use the shared framed settings group'
qsw_assert_contains "$GROUP" 'showFrame: true' 'text settings have a consistent visual frame'
qsw_assert_contains "$GROUP" 'contentSpacing: 3' 'consecutive text rows form a compact table'
for property in fontFamilyProperty fontSizeProperty colorProperty offsetXProperty offsetYProperty; do
    qsw_assert_contains "$STYLE" "property string $property: \"\"" "shared text editor supports $property"
done
qsw_assert_contains "$STYLE" 'property string sectionLabel: ""' 'text roles have a consistent subheading'
qsw_assert_contains "$STYLE" 'SettingsFontField {' 'font family uses the shared font control'
qsw_assert_contains "$STYLE" 'SettingsNumberField {' 'size and placement use the shared numeric control'
qsw_assert_contains "$STYLE" 'SettingsColorField {' 'text color uses the shared color control'
qsw_assert_contains "$STYLE" 'showColumnHeaders: false' 'column headers are opt-in so consecutive rows do not duplicate them'

qsw_assert_contains "$CALENDAR" 'SettingsTextGroup {' 'calendar text settings use the shared group'
for property in calendarTitleFont calendarWeekdayFont calendarDayFont; do
    qsw_assert_contains "$CALENDAR" "fontFamilyProperty: \"$property\"" "$property is bound through shared text style"
done
for property in calendarTitleFontSize calendarWeekdayFontSize calendarDayFontSize; do
    qsw_assert_contains "$CALENDAR" "fontSizeProperty: \"$property\"" "$property is bound through shared text style"
done
for property in calendarTitleY calendarWeekdayY calendarDayY; do
    qsw_assert_contains "$CALENDAR" "offsetYProperty: \"$property\"" "$property is bound through shared text style"
done
for property in calendarTitleColor calendarWeekdayColor calendarDayColor; do
    qsw_assert_contains "$CALENDAR" "colorProperty: \"$property\"" "$property is bound through shared text style"
done
for property in calendarTitleX calendarWeekdayX calendarDayX; do
    qsw_assert_contains "$CALENDAR" "offsetXProperty: \"$property\"" "$property is bound through shared text style"
done
qsw_assert_not_contains "$CALENDAR" 'showColorColumn: false' 'calendar uses the common color column'
qsw_assert_not_contains "$CALENDAR" 'showOffsetXColumn: false' 'calendar uses the common X column'
qsw_assert_contains "$STYLE" 'color: Config.textMuted' 'table headers match existing muted column-label color'
qsw_assert_contains "$STYLE" 'font.pixelSize: Config.settingsUiSize(10)' 'table headers match existing label size'
qsw_assert_contains "$STYLE" 'horizontalAlignment: Text.AlignHCenter' 'table headers align with the field columns'

qsw_assert_count "$CALENDAR" 'SettingsTextStyleEditor {' 3 'calendar text roles use three shared style editors'
qsw_assert_contains "$CALENDAR" 'showColumnHeaders: true' 'calendar table renders one shared header row'
qsw_assert_count "$CALENDAR" 'showColumnHeaders: true' 1 'column labels are not repeated for consecutive text editors'
qsw_assert_not_contains "$CALENDAR" 'offsetYLabel: "Положение Y"' 'vertical offset uses the compact Y label'
qsw_assert_not_contains "$CALENDAR" 'targetProperty: "calendarTitleFont"' 'calendar section no longer duplicates font editor wiring'
echo 'Settings text group architecture: PASS'
