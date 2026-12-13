#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsTimerScheduleSection.qml"
HOST="$ROOT/components/settings/sections/SettingsTimersSection.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
WIDGET="$ROOT/components/TimerWidget.qml"
DAEMON="$ROOT/scripts/timer.d/daemon.sh"
CHECK="$ROOT/CHECK.sh"
for file in "$SECTION" "$HOST" "$REGISTRY" "$SCOPES" "$WIDGET" "$DAEMON"; do
    [[ -s "$file" ]] || { printf 'Timer schedule UI: missing %s\n' "$file" >&2; exit 1; }
done
qsw_assert_contains "$REGISTRY" '"Опции таймера", "Расписание"' 'Timer page exposes the dedicated schedule subtab'
qsw_assert_contains "$HOST" 'currentPageSubTabIndex === 6' 'schedule editor is isolated to the schedule subtab'
qsw_assert_contains "$SECTION" 'add-once' 'UI creates one-time scheduled timers'
qsw_assert_contains "$SECTION" 'add-weekly' 'UI creates recurring weekday timers'
mode_heading_line=$(grep -nF 'heading: ""' "$SECTION" | head -n 1 | cut -d: -f1)
mode_frame_line=$(sed -n "$((mode_heading_line - 1))p" "$SECTION")
[[ "$mode_frame_line" == *'showFrame: false'* ]] || { echo 'Timer schedule UI: trigger mode group should not draw an extra frame' >&2; exit 1; }
qsw_assert_contains "$SECTION" 'SettingsRow {' 'trigger choice follows the shared settings row layout'
qsw_assert_contains "$SECTION" 'SettingsComboBox {' 'trigger choices use the shared SettingsComboBox primitive'
qsw_assert_contains "$SECTION" 'model: ["Однократно", "По дням недели"]' 'trigger choices expose both schedule modes'
qsw_assert_contains "$SECTION" 'onItemChosen: function(index)' 'trigger mode selection updates the schedule form'
qsw_assert_not_contains "$SECTION" 'delegate: SettingsSubTab' 'trigger selection no longer uses page subtabs'
qsw_assert_contains "$SECTION" 'validationFailed: root.dateValidationFailed' 'invalid date gets a field-specific red outline'
qsw_assert_contains "$SECTION" 'validationFailed: root.hourValidationFailed' 'invalid hours get a field-specific red outline'
qsw_assert_contains "$SECTION" 'validationFailed: root.minuteValidationFailed' 'invalid minutes get a field-specific red outline'
qsw_assert_contains "$SECTION" 'function validHours()' 'hour validation checks the 24-hour range'
qsw_assert_contains "$SECTION" 'function validMinutes()' 'minute validation checks the 60-minute range' 
qsw_assert_contains "$SECTION" 'validationFailed: root.durationValidationFailed' 'invalid duration gets a field-specific red outline'
qsw_assert_contains "$SECTION" 'forceFrameBorder: root.weekdaysValidationFailed' 'empty weekday selection gets a field-specific red outline'
qsw_assert_contains "$SECTION" 'delegate: SettingsCheckBox' 'weekday selection uses the shared checkbox primitive'
qsw_assert_contains "$SECTION" 'labelElide: false' 'weekday labels are not elided'
qsw_assert_contains "$SECTION" 'model: ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]' 'all weekday captions are present'
qsw_assert_not_contains "$SECTION" 'delegate: CheckBox {' 'weekday selection does not use the native checkbox directly'
qsw_assert_contains "$SECTION" 'validationFailed: root.messageValidationFailed' 'invalid optional comment gets a field-specific red outline'
qsw_assert_contains "$SECTION" 'function validDate()' 'date validation checks the calendar date and future local time'
qsw_assert_contains "$SECTION" 'function validTime()' 'time validation checks the 24-hour clock format'
qsw_assert_contains "$SECTION" 'function validDuration()' 'duration validation checks the supported countdown range'
qsw_assert_contains "$SECTION" 'Исправь поля, выделенные красным.' 'validation feedback identifies only highlighted fields'
qsw_assert_contains "$SECTION" 'Необязательно, например Обед' 'timer message is explicitly optional'
qsw_assert_contains "$SECTION" 'Без комментария' 'events without comments keep a readable list title'
qsw_assert_contains "$SECTION" '"delete"' 'UI can remove scheduled events'
qsw_assert_contains "$SECTION" '"toggle"' 'UI can pause and resume scheduled events'
qsw_assert_contains "$SECTION" 'placeholderText: "ГГГГ-ММ-ДД"' 'one-time event uses an explicit calendar date'
qsw_assert_contains "$SECTION" 'function calendarCellDate(index)' 'one-time date can be selected from the calendar grid'
qsw_assert_contains "$SECTION" 'function moveCalendarMonth(delta)' 'calendar popup includes month navigation controls'
qsw_assert_contains "$SECTION" 'datePopup.open()' 'calendar opens from the date picker button'
qsw_assert_contains "$SECTION" 'import QtQuick.Window' 'calendar popup can access its owning PanelWindow'
qsw_assert_contains "$SECTION" 'parent: root.Window.window && root.Window.window.contentItem' 'calendar popup uses the owning window content item instead of a Controls overlay'
qsw_assert_contains "$SECTION" 'datePickerButton.mapToItem(host, 0, 0)' 'calendar popup horizontal position is mapped to its live parent'
qsw_assert_contains "$SECTION" 'datePickerButton.mapToItem(host, 0, datePickerButton.height)' 'calendar popup vertical position is mapped to its live parent'
qsw_assert_not_contains "$SECTION" 'Overlay.overlay' 'calendar popup does not dereference a missing Controls overlay in PanelWindow'
qsw_assert_contains "$SECTION" 'onClicked: root.selectCalendarDate(index)' 'calendar selection updates the date field'
qsw_assert_contains "$SECTION" 'function beginEdit(event)' 'saved schedule entries can be loaded into the editor'
qsw_assert_contains "$SECTION" '"edit-once"' 'one-time schedule entries can be edited'
qsw_assert_contains "$SECTION" '"edit-weekly"' 'weekly schedule entries can be edited'
qsw_assert_contains "$SECTION" 'text: "Изм."' 'saved schedule entries expose an edit action'
qsw_assert_contains "$SECTION" 'text: "Отмена"' 'edit mode can be cancelled'
qsw_assert_contains "$SECTION" 'id: hourField' 'scheduled time exposes a dedicated hours text field'
qsw_assert_contains "$SECTION" 'id: minuteField' 'scheduled time exposes a dedicated minutes text field'
qsw_assert_contains "$SECTION" 'text: ":"' 'scheduled time fields are separated by a colon'
qsw_assert_contains "$SECTION" 'AlarmTime.adjustClockParts(' 'schedule time wheel uses the shared alarm clock arithmetic'
qsw_assert_contains "$SECTION" 'onWheel: wheel => root.adjustScheduleClock("hours", wheel)' 'hour field supports wheel adjustment'
qsw_assert_contains "$SECTION" 'onWheel: wheel => root.adjustScheduleClock("minutes", wheel)' 'minute field supports wheel adjustment'
qsw_assert_contains "$SECTION" 'root.setScheduleHourToCurrent()' 'hour middle-click copies current hour like the alarm widget'
qsw_assert_contains "$SECTION" 'root.resetScheduleMinutes()' 'minute middle-click resets minutes to zero like the alarm widget'
qsw_assert_contains "$SECTION" 'maximumLength: 2' 'time segments accept only two digits'
qsw_assert_not_contains "$SECTION" 'id: timeField' 'combined HH:MM text field is removed'
qsw_assert_contains "$SECTION" 'function clockText()' 'schedule stores the hour and minute fields as a single wall-clock string'
qsw_assert_contains "$SECTION" 'text: "Длительность"' 'both event types use an ordinary countdown duration'
qsw_assert_not_contains "$SECTION" 'text: "локальное время"' 'time helper caption is omitted'
qsw_assert_not_contains "$SECTION" 'text: "1–10080 минут"' 'duration helper caption is omitted'
qsw_assert_contains "$SECTION" 'text: "Текст таймера"' 'both event types use the standard timer message'
qsw_assert_contains "$WIDGET" 'TimerDaemonLifecycle.shouldKeepDaemonRunning(Settings.loaded)' 'timer runtime remains available independently of widget visibility'
qsw_assert_contains "$DAEMON" 'timer_schedule_tick' 'daemon executes persistent scheduled events'
qsw_assert_contains "$DAEMON" 'now - last_schedule_tick >= 5' 'schedule polling is throttled independently of the one-second timer snapshot'
registered="$(grep -Fxc 'run_test "$ROOT/tests/timer/test_timer_schedule_settings_ui.sh"' "$CHECK" || true)"
[[ "$registered" == 1 ]] || { echo 'Timer schedule UI test must be registered exactly once' >&2; exit 1; }
qsw_assert_delimiter_balance "$SECTION" 'Timer schedule settings component delimiters'
qsw_assert_delimiter_balance "$HOST" 'Timer settings host delimiters'
qsw_assert_delimiter_balance "$SCOPES" 'Timer subtab scope helper delimiters'
bash -n "$ROOT/scripts/timer" "$ROOT/scripts/timer-schedule" "$ROOT/scripts/timer.d/schedule.sh" "$ROOT/scripts/timer.d/actions.sh" "$DAEMON"
printf 'Timer schedule settings UI and daemon integration contract: OK\n'
qsw_assert_contains "$SECTION" 'Следующий запуск:' 'saved schedule entries expose their next execution time'
qsw_assert_contains "$SECTION" 'Config.timerRandomColorMode' 'scheduled countdowns use the configured Timer color range'
