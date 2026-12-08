#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
CALENDAR="$ROOT/components/CalendarWidget.qml"
PRESENTATION="$ROOT/js/calendar/CalendarDatePresentation.js"
SETTINGS="$ROOT/components/settings/sections/SettingsCalendarSection.qml"
CHECK="$ROOT/CHECK.sh"

for path in "$CONFIG" "$DEFAULTS" "$APPLY" "$PERSIST" "$RESETS" "$CALENDAR" "$SETTINGS"; do
    test -f "$path"
done

grep -Fq 'property bool calendarPastDaysColorEnabled: SettingsDefaults.value("calendarPastDaysColorEnabled")' "$CONFIG"
grep -Fq 'property string calendarPastDaysColor: SettingsDefaults.value("calendarPastDaysColor")' "$CONFIG"
grep -Fq 'calendarPastDaysColorEnabled: false' "$DEFAULTS"
grep -Fq 'calendarPastDaysColor: "#888888"' "$DEFAULTS"
grep -Fq 'calendarPastDaysColorEnabled: config.calendarPastDaysColorEnabled' "$PERSIST"
grep -Fq 'calendarPastDaysColor: config.calendarPastDaysColor' "$PERSIST"
grep -Fq 'Config.calendarPastDaysColorEnabled = !!o.calendarPastDaysColorEnabled' "$APPLY"
grep -Fq 'Config.calendarPastDaysColor = /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/.test(pastDaysColor) ? pastDaysColor : "#888888"' "$APPLY"
grep -Fq '"calendarPastDaysColorEnabled", "calendarPastDaysColor"' "$RESETS"
grep -Fq 'root.isPastDateKey(key)' "$CALENDAR"
grep -Fq 'value < root.currentDateKey()' "$CALENDAR"
grep -Fq 'function calendarDayTextColor(key, day, hovered)' "$CALENDAR"
grep -Fq 'return CalendarDatePresentation.calendarDayTextColor(Config, root, key, day, hovered)' "$CALENDAR"
grep -Fq 'if (config.calendarPastDaysColorEnabled && calendar.isPastDateKey(key))' "$PRESENTATION"
grep -Fq 'return config.calendarPastDaysColor' "$PRESENTATION"
grep -Fq 'root.noteMarkerColor(parent.dateKey, Config.calendarNoteFrameColor)' "$CALENDAR"
grep -Fq 'root.noteMarkerColor(dateKey, Config.accent)' "$CALENDAR"
grep -Fq 'Выделять прошедшие дни и их заметки другим цветом' "$SETTINGS"
grep -Fq 'targetProperty: "calendarPastDaysColor"' "$SETTINGS"
grep -Fq 'root.openNoteEditor(parent.dateKey)' "$CALENDAR"
grep -Fq 'root.openNoteViewer(parent.dateKey)' "$CALENDAR"
grep -Fq 'test_calendar_past_days_color.sh' "$CHECK"

source "$ROOT/tests/lib/assertions.sh"
calendar="$CALENDAR"; settings="$SETTINGS"
qsw_assert_contains "$calendar" 'function currentDateKey()' 'current date key helper'
qsw_assert_contains "$calendar" 'const today = root.date' 'current date comes from reactive Clock binding'
qsw_assert_contains "$calendar" 'String(today.getMonth() + 1).padStart(2, "0")' 'month formatting'
qsw_assert_contains "$calendar" 'String(today.getDate()).padStart(2, "0")' 'day formatting'
qsw_assert_not_contains "$calendar" 'const today = new Date()' 'current-day helper does not read an untracked wall clock'
qsw_assert_contains "$PRESENTATION" 'if (String(key || "") === calendar.currentDateKey()) return config.accent' 'today accent color'
qsw_assert_contains "$PRESENTATION" 'if (config.calendarPastDaysColorEnabled && calendar.isPastDateKey(key))' 'past-day color enable gate'
qsw_assert_contains "$CALENDAR" 'return CalendarDatePresentation.calendarDayColor(Config, root, key, day)' 'calendar color policy delegation'
qsw_assert_contains "$calendar" 'color: noteMarker.noteIconColor' 'marker icon color binding'
qsw_assert_contains "$calendar" 'property color markerColor: root.noteMarkerColor(dateKey, Config.accent)' 'marker color source'
qsw_assert_contains "$settings" 'onCalendarPastDaysColorEnabledChanged()' 'past-day setting change'
qsw_assert_contains "$settings" 'settings.save()' 'settings persistence'
echo 'Calendar past-day and note-marker color configuration: OK'
