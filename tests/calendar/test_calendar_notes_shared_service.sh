#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QMldir="$ROOT/qmldir"; SERVICE="$ROOT/services/CalendarNotes.qml"; CALENDAR="$ROOT/components/CalendarWidget.qml"
qsw_assert_count "$QMldir" 'singleton CalendarNotes 1.0 services/CalendarNotes.qml' 1 'CalendarNotes singleton registration'
for fragment in 'pragma Singleton' 'property var entries: ({})' 'property bool loaded: false' 'property string loadError: ""' 'root.loadError = "calendar_notes returned empty output"' 'stderr: StdioCollector {' 'root.loadError = message.slice(0, 512)' 'calendar_notes exited with status ' 'command: [Quickshell.shellDir + "/scripts/calendar_notes", "get"]' 'Quickshell.execDetached([' 'function dateKeyForOffset(dayOffset)' 'readonly property string todayKey: dateKeyForOffset(0)' 'readonly property string tomorrowKey: dateKeyForOffset(1)' 'readonly property string todayNote:' 'readonly property string tomorrowNote:' 'entries[tomorrowKey]' 'interval: 60000' 'onTriggered: root.refreshNow()' 'function refreshNow()' 'CalendarDateClock.shouldRefreshDate(root.now, current)' 'target: Qt.application' 'function onStateChanged() { root.refreshNow() }' 'function reload()' 'property bool reloadPending: false' 'running: false' 'root.reloadPending = true' 'if (root.reloadPending)' 'root.reload()' 'function setNote(key, text)' 'root.entries = next'; do qsw_assert_contains "$SERVICE" "$fragment"; done
qsw_assert_section_contains "$SERVICE" 'function dateKeyForOffset(dayOffset)' 'readonly property string todayKey' 'new Date(now.getFullYear(), now.getMonth(), now.getDate() + Number(dayOffset || 0))' 'date-key offsets use local Date arithmetic'
qsw_assert_contains "$SERVICE" 'interval: 60000'
qsw_assert_contains "$SERVICE" 'onTriggered: root.refreshNow()'
qsw_assert_contains "$SERVICE" 'function onStateChanged() { root.refreshNow() }'
qsw_assert_not_contains "$SERVICE" 'onTriggered: root.now = new Date()' 'clock polling uses the filtered refresh path'
qsw_assert_not_contains "$SERVICE" 'root.setFromJson("{}")' 'failed note reads must not be converted into an empty calendar'
qsw_assert_contains "$SERVICE" 'if (!root.loaded && !root.loadError)' 'read errors remain diagnosable without marking the service loaded'
qsw_assert_contains "$SERVICE" 'Component.onCompleted: {' 'initial note loading uses the common reload method'
qsw_assert_contains "$SERVICE" 'root.reload()' 'initial and subsequent note loads share the same process path'
qsw_assert_contains "$CALENDAR" 'property date date: CalendarNotes.now'
qsw_assert_contains "$CALENDAR" 'readonly property var calendarNotes: CalendarNotes.entries'
qsw_assert_contains "$CALENDAR" 'readonly property bool notesLoaded: CalendarNotes.loaded'
qsw_assert_contains "$CALENDAR" 'CalendarNotes.setNote(key, text)'
qsw_assert_not_contains "$CALENDAR" 'id: calendarNotesRead'
qsw_assert_not_contains "$CALENDAR" 'function setCalendarNotesFromJson'
qsw_assert_count "$CALENDAR" 'scripts/calendar_notes' 0 'CalendarWidget delegates storage to CalendarNotes singleton'
printf 'Calendar notes shared service: OK\n'
