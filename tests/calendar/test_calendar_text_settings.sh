#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
CALENDAR="$ROOT/components/CalendarWidget.qml"
PRESENTATION="$ROOT/js/calendar/CalendarDatePresentation.js"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"

for key in calendarTitleColor calendarWeekdayColor calendarDayColor; do
    qsw_assert_contains "$CONFIG" "property string $key: SettingsDefaults.value(\"$key\")" "$key reads theme-following centralized default"
    qsw_assert_contains "$DEFAULTS" "$key: \"\"" "$key is part of the default profile schema"
    qsw_assert_contains "$PERSISTENCE" "$key: config.$key" "$key is persisted in profiles"
    qsw_assert_contains "$APPLY" "\"$key\"" "$key is accepted by profile import"
    qsw_assert_contains "$RESETS" "$key" "$key participates in section reset"
    qsw_assert_contains "$SCOPES" "$key" "$key belongs to the calendar settings scope"
done
for key in calendarTitleX calendarWeekdayX calendarDayX; do
    qsw_assert_contains "$CONFIG" "property int $key: SettingsDefaults.value(\"$key\")" "$key reads its neutral centralized default"
    qsw_assert_contains "$DEFAULTS" "$key: 0" "$key is part of the default profile schema"
    qsw_assert_contains "$PERSISTENCE" "$key: config.$key" "$key is persisted in profiles"
    qsw_assert_contains "$APPLY" "[\"$key\", -20, 20]" "$key is range-validated on profile import"
    qsw_assert_contains "$RESETS" "$key" "$key participates in section reset"
    qsw_assert_contains "$SCOPES" "$key" "$key belongs to the calendar settings scope"
done
qsw_assert_contains "$CALENDAR" 'transform: Translate { x: root.effectiveCalendarTitleX }' 'title has live X positioning'
qsw_assert_contains "$CALENDAR" 'transform: Translate { x: root.effectiveCalendarWeekdayX }' 'weekday labels have live X positioning'
qsw_assert_contains "$CALENDAR" 'x: root.effectiveCalendarDayX' 'day numbers have live X positioning'
qsw_assert_contains "$PRESENTATION" 'return config.calendarDayColor || config.text' 'ordinary day color is configurable while semantic colors stay in priority'
qsw_assert_contains "$PRESENTATION" 'return config.accent' 'today color retains accent priority'
echo 'Calendar text color and X settings: PASS'
