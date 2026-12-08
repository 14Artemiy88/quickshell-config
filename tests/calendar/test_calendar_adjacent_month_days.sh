#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
CALENDAR="$ROOT/components/CalendarWidget.qml"
PRESENTATION="$ROOT/js/calendar/CalendarDatePresentation.js"
SETTINGS="$ROOT/components/settings/sections/SettingsCalendarSection.qml"
CHECK="$ROOT/CHECK.sh"

for path in "$CONFIG" "$DEFAULTS" "$PERSIST" "$APPLY" "$RESETS" "$CALENDAR" "$SETTINGS" "$CHECK"; do
    test -f "$path"
done

grep -Fq 'property string calendarAdjacentDaysColor: SettingsDefaults.value("calendarAdjacentDaysColor")' "$CONFIG"
grep -Fq 'calendarAdjacentDaysColor: "#777777"' "$DEFAULTS"
grep -Fq 'calendarAdjacentDaysColor: config.calendarAdjacentDaysColor' "$PERSIST"
grep -Fq 'if (o.calendarAdjacentDaysColor !== undefined)' "$APPLY"
grep -Fq 'Config.calendarAdjacentDaysColor = /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(adjacentDaysColor) ? adjacentDaysColor : "#777777"' "$APPLY"
grep -Fq '"calendarAdjacentDaysColor"' "$RESETS"
grep -Fq 'function gridCellCount()' "$CALENDAR"
grep -Fq 'Math.ceil((root.firstDay() + root.daysInMonth()) / 7) * 7' "$CALENDAR"
grep -Fq 'function calendarGridDayNumber(day)' "$CALENDAR"
grep -Fq 'text: root.calendarGridDayNumber(parent.day)' "$CALENDAR"
grep -Fq 'return new Date(root.year, root.month, day).getDate()' "$CALENDAR"
grep -Fq 'return CalendarDatePresentation.calendarDayColor(Config, root, key, day)' "$CALENDAR"
grep -Fq 'if (day < 1 || day > calendar.daysInMonth()) return config.calendarAdjacentDaysColor' "$PRESENTATION"
grep -Fq 'label: "Цвет дней соседних месяцев"' "$SETTINGS"
grep -Fq 'targetProperty: "calendarAdjacentDaysColor"' "$SETTINGS"
grep -Fq 'test_calendar_adjacent_month_days.sh' "$CHECK"

source "$ROOT/tests/lib/assertions.sh"
calendar_first_day() { date -d "$1-$(( $2 + 1 ))-01" +%u | awk '{print $1 - 1}'; }
calendar_days_in_month() { date -d "$1-$(( $2 + 1 ))-01 +1 month -1 day" +%-d; }
calendar_grid_count() { local first days; first="$(calendar_first_day "$1" "$2")"; days="$(calendar_days_in_month "$1" "$2")"; echo $(( ((first + days + 6) / 7) * 7 )); }
calendar_cell_day() { local first; first="$(calendar_first_day "$1" "$2")"; date -d "$1-$(( $2 + 1 ))-01 $(( $3 - first )) days" +%-d; }
# May 2021 starts Saturday: leading cells show April 26–30 and the final row ends June 6.
[[ "$(calendar_grid_count 2021 4)" -eq 42 ]]
[[ "$(for i in 0 1 2 3 4; do calendar_cell_day 2021 4 "$i"; done | paste -sd, -)" == '26,27,28,29,30' ]]
[[ "$(calendar_cell_day 2021 4 5)" -eq 1 ]]
[[ "$(for i in 36 37 38 39 40 41; do calendar_cell_day 2021 4 "$i"; done | paste -sd, -)" == '1,2,3,4,5,6' ]]
# February 2021 begins Monday and has exactly four complete weeks.
[[ "$(calendar_grid_count 2021 1)" -eq 28 ]]
[[ "$(for i in $(seq 0 27); do calendar_cell_day 2021 1 "$i"; done | paste -sd, -)" == "$(seq -s, 1 28)" ]]
# December 2024 starts Sunday and crosses the year boundary in trailing cells.
[[ "$(calendar_grid_count 2024 11)" -eq 42 ]]
[[ "$(for i in 37 38 39 40 41; do calendar_cell_day 2024 11 "$i"; done | paste -sd, -)" == '1,2,3,4,5' ]]
# A five-week month stops at Sunday rather than exposing unnecessary next-month dates.
[[ "$(calendar_grid_count 2024 5)" -eq 35 ]]
[[ "$(calendar_cell_day 2024 5 34)" -eq 30 ]]
for token in 'color: dayMouse.containsMouse' 'Config.accent' 'dateKeyForDay(day)' 'onClicked: function(mouse)' 'root.shiftMonth(-1)' 'root.shiftMonth(1)'; do qsw_assert_contains "$CALENDAR" "$token" "Calendar interaction: $token"; done
qsw_assert_contains "$PERSIST" 'calendarAdjacentDaysColor: config.calendarAdjacentDaysColor' 'Adjacent-day color is persisted'
reset_count="$(grep -Fo '"calendarAdjacentDaysColor"' "$RESETS" | wc -l)"
(( reset_count >= 2 )) || { echo 'Adjacent-day color must be included in at least two reset scopes' >&2; exit 1; }
qsw_assert_contains "$SETTINGS" 'settings.save()' 'Calendar settings save changes'

echo 'Calendar adjacent-month dates/color test: OK'
