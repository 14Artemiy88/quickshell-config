#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CALENDAR="$ROOT/components/CalendarWidget.qml"
SERVICE="$ROOT/services/TimerSchedule.qml"
HELPER="$ROOT/js/calendar/CalendarTimerEvents.js"
SETTINGS="$ROOT/components/settings/sections/SettingsTimerScheduleSection.qml"
QMLDIR="$ROOT/qmldir"
CHECK="$ROOT/CHECK.sh"

for file in "$CALENDAR" "$SERVICE" "$HELPER" "$SETTINGS" "$QMLDIR"; do
    [[ -s "$file" ]] || { printf 'Calendar timer integration: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_count "$QMLDIR" 'singleton TimerSchedule 1.0 services/TimerSchedule.qml' 1 'shared TimerSchedule singleton registration'
for token in 'pragma Singleton' 'property var events: []' 'property bool actionPending: false' 'signal scheduleChanged()' 'signal actionFinished(string operation, bool success, string eventId, string message)' 'function refresh()' 'function addOnce(' '"add-once"' 'function editOnce(' '"edit-once"' 'function toggle(' 'function remove(' '"delete"' 'function eventsForDate(dateKey)' 'event.kind === "once"' 'event.date || ""' 'command: [Quickshell.shellDir + "/scripts/timer-schedule", "list"]' 'root.scheduleChanged()' 'previousSnapshot !== nextSnapshot' 'interval: 30000'; do
    qsw_assert_contains "$SERVICE" "$token" "shared timer service contract: $token"
done
for token in 'import "../js/calendar/CalendarTimerEvents.js" as CalendarTimerEvents' 'readonly property var scheduleEvents: TimerSchedule.events' 'function timerEventsForDate(key)' 'function hasTimerForDate(key)' 'function hasCalendarEventForDate(key)' 'CalendarTimerEvents.onceEventsForDate(root.scheduleEvents, key)' 'root.resetCalendarTimerForm()' 'TimerSchedule.addOnce(args[0], args[1], args[2], args[3], args[4], args[5], args[6])' 'CalendarTimerEvents.isFutureLocalDateTime(root.noteDialogDate, clock, Date.now())' 'TimerSchedule.editOnce(root.timerEditingEventId' 'TimerSchedule.toggle(' 'TimerSchedule.remove(' 'root.noteDialogDate' 'id: timerDurationField' 'id: timerHourField' 'id: timerMinuteField' 'id: timerDurationField' 'String(root.timerCommentDraft || "").trim()' 'visible: parent.hasEvent' 'root.openNoteViewer(parent.dateKey)' 'if (!root.hasCalendarEventForDate(key)) return' 'ScrollBar.vertical: ScrollBar {'; do
    qsw_assert_contains "$CALENDAR" "$token" "Calendar timer integration: $token"
done
qsw_assert_contains "$CALENDAR" 'id: timerCommentField' 'the timer owns an optional comment field separate from the date note'
qsw_assert_contains "$CALENDAR" 'id: calendarTimerSection' 'timer list and editor share one cohesive section'
qsw_assert_contains "$CALENDAR" 'id: calendarAddTimerButton' 'Add timer stays in the timer section heading'
qsw_assert_contains "$CALENDAR" 'id: calendarTimerRowActions' 'existing timer actions share a compact icon row'
qsw_assert_contains "$CALENDAR" 'id: calendarTimerSaveButton' 'timer form has one compact save action'
qsw_assert_contains "$CALENDAR" 'iconText: "✓"' 'timer save action is an icon-only check button'
qsw_assert_contains "$CALENDAR" 'toolTipText: root.timerEditingEventId.length > 0' 'timer check action distinguishes add and save in its tooltip'
qsw_assert_contains "$CALENDAR" 'width: parent.width - calendarTimerSaveButton.width - parent.spacing' 'timer comment field shares a row with the check action'
qsw_assert_contains "$CALENDAR" 'width: parent.width - noteSaveButton.width - calendarMarkButton.width - noteDeleteButton.width - 9' 'note save, mark-day and delete actions share the note heading row'
qsw_assert_contains "$CALENDAR" 'height: timerEventContent.implicitHeight + 5' 'timer entries use compact unboxed rows'
qsw_assert_contains "$CALENDAR" 'required property int index' 'Repeater delegate explicitly captures the model index used by the final-row divider'
qsw_assert_contains "$CALENDAR" 'visible: index < root.timerEventsForDate(root.noteDialogDate).length - 1' 'row divider visibility uses the declared delegate index without a ReferenceError'
qsw_assert_contains "$CALENDAR" 'var message = String(root.timerCommentDraft || "")' 'timer validation uses only the timer comment'
qsw_assert_contains "$CALENDAR" 'String(root.timerCommentDraft || "").trim()' 'the timer comment is passed to the shared schedule record'
qsw_assert_contains "$CALENDAR" 'root.timerCommentDraft = String(event.message || "")' 'editing a timer restores its own comment without overwriting the date note'
qsw_assert_not_contains "$CALENDAR" 'CalendarNotes.setNote(root.noteDialogDate, String(root.noteDraft || "").trim())' 'timer create/edit never overwrites the independent calendar note'
qsw_assert_contains "$CALENDAR" 'text: "Заметка"' 'calendar note has its own compact section heading'
qsw_assert_contains "$CALENDAR" 'placeholderText: "Заметка на выбранную дату…"' 'calendar note remains an independent field'
qsw_assert_contains "$CALENDAR" 'function removeCalendarTimerForm()' 'the form has a dedicated delete/discard action'
qsw_assert_contains "$CALENDAR" 'root.runCalendarTimerAction("delete", { id: root.timerEditingEventId })' 'deleting an existing timer keeps the date note intact'
qsw_assert_contains "$CALENDAR" 'onClicked: root.removeCalendarTimerForm()' 'the timer row delete icon uses the shared action handler'
qsw_assert_not_contains "$CALENDAR" 'text: "Отмена"' 'the old cancel button is replaced by the inline delete action'
qsw_assert_contains "$CALENDAR" 'property bool timerFormVisible: false' 'a new calendar editor starts without an active timer form'
qsw_assert_contains "$CALENDAR" 'function openCalendarTimerForm()' 'the timer form is opened only by explicit user action'
qsw_assert_contains "$CALENDAR" 'onClicked: root.openCalendarTimerForm()' 'Add timer reveals its settings'
qsw_assert_contains "$CALENDAR" 'visible: root.noteOverlayMode === "edit" && !root.timerFormVisible' 'collapsed state offers only the Add timer button'
qsw_assert_contains "$CALENDAR" 'text: "на"' 'time and duration are composed in a single row'
qsw_assert_contains "$CALENDAR" 'text: "мин"' 'duration unit is displayed inline'
qsw_assert_contains "$CALENDAR" 'id: timerDurationField
                                    width: 38
                                    height: 28' 'duration input matches the hour and minute field dimensions'
for token in 'acceptedButtons: Qt.MiddleButton' 'root.setTimerHourToCurrent()' 'root.resetTimerMinutes()' 'root.adjustTimerClock("hours", wheel)' 'root.adjustTimerClock("minutes", wheel)' '(wheelEvent.modifiers & Qt.ShiftModifier) !== 0' 'AlarmTime.adjustClockParts(' 'AlarmTime.setClockHourToCurrent('; do
    qsw_assert_contains "$CALENDAR" "$token" "Calendar time control matches Timer settings: $token"
done
for token in 'function adjustTimerDuration(wheelEvent)' 'AlarmTime.adjustDuration(' 'root.adjustTimerDuration(wheel)' 'root.resetTimerDuration()' 'function resetTimerDuration()'; do
    qsw_assert_contains "$CALENDAR" "$token" "Calendar duration control matches Timer settings: $token"
done
qsw_assert_not_contains "$CALENDAR" 'add-weekly' 'Calendar always creates one-time schedules'
qsw_assert_not_contains "$CALENDAR" 'placeholderText: "ГГГГ-ММ-ДД"' 'Calendar derives the date from the clicked day instead of asking for a date'
qsw_assert_not_contains "$CALENDAR" 'model: ["Однократно", "По дням недели"]' 'Calendar does not expose a recurrence selector'
qsw_assert_contains "$SETTINGS" 'property bool reloadPending: false' 'Settings schedule reads coalesce refresh requests while a list command is active'
qsw_assert_contains "$SETTINGS" 'if (root.reloadPending)' 'Settings schedule performs a queued refresh after the active list command exits'
qsw_assert_contains "$SETTINGS" 'TimerSchedule.refresh()' 'Settings changes refresh the shared Calendar schedule snapshot'
qsw_assert_contains "$SETTINGS" 'function onScheduleChanged()' 'Settings list reacts to Calendar schedule changes'
qsw_assert_contains "$HELPER" 'function onceEventsForDate(events, dateKey)' 'Calendar schedule projection helper exists'
qsw_assert_contains "$HELPER" 'function hasOnceEventsForDate(events, dateKey)' 'existing date-marker logic can see scheduled timers'
qsw_assert_contains "$HELPER" 'function canEditOnceEvent(event, nowEpochSeconds)' 'past/completed timers are protected from invalid edit attempts'
qsw_assert_contains "$HELPER" 'function isFutureLocalDateTime(dateKey, clock, nowMilliseconds)' 'Calendar rejects invalid local wall-clock times before calling the scheduler'
qsw_assert_delimiter_balance "$CALENDAR" 'CalendarWidget QML delimiters'
qsw_assert_delimiter_balance "$SERVICE" 'TimerSchedule singleton delimiters'
qsw_assert_delimiter_balance "$SETTINGS" 'Timer schedule settings delimiters'
qsw_assert_contains "$CHECK" 'test_calendar_timer_schedule_integration.sh' 'Calendar timer integration test is registered'
printf 'Calendar and Timer one-time schedule integration: OK\n'
