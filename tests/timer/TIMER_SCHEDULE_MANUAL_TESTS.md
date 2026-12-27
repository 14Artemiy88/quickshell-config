# Timer schedule — manual KDE Plasma acceptance checks

Run these checks in the installed Quickshell shell on KDE Plasma. The automated
shell tests validate storage, scheduling, idempotency, and UI source contracts;
they do not replace a live Qt/Wayland check.

## Create and manage events

1. Open Settings → Timer → Расписание.
2. Confirm that the one-time / weekday selector is a SettingsComboBox on the
   ordinary “Тип события” row without an extra outer frame. Confirm that the
   weekday row uses SettingsCheckBox controls and all seven short day labels
   (Пн–Вс) are visible. The helper captions “локальное время” and “1–10080 минут”
   should not be present.
3. Confirm the launch time consists of separate hour and minute text fields with a
   colon between them. Left-click and type to edit either value.
4. Hover the hour field and scroll up/down: it should change by one hour. Hold Shift
   while scrolling to change by ten hours. Repeat over the minute field; minute
   changes carry into the hour and wrap at midnight.
5. Middle-click the hour field: it should copy the current local hour while keeping
   the selected minutes. Middle-click the minute field: it should reset minutes to 00.
6. Hover the duration field and scroll up/down: it should change by one minute.
   Hold Shift while scrolling to change by ten minutes. Values clamp to 1–10080
   minutes without wrapping. Middle-click the duration field: it should reset to 30.
7. Submit a one-time event with an invalid date, invalid time, and invalid duration.
   Confirm that only the offending field is outlined red and gets a local error hint.
8. Correct each value and confirm its red outline disappears immediately.
9. Leave the timer text empty, create a valid one-time event, and confirm that the
   timer is created without a comment. The comment field is optional.
10. Create another one-time event for a date a few minutes in the future. Set a time,
   duration of 2 minutes, and a recognizable message.
11. Open the calendar button beside the date field. Confirm that month navigation works,
    previous dates are disabled, the selected day is highlighted, and clicking a day
    writes the selected date in the date field.
    Confirm that the popup is positioned beside the date field and the Quickshell log
    contains no `Cannot read property 'width' of null` / `height` warnings.
12. Confirm that the event appears with its next execution time.
13. Edit the event, change its date/time/duration/text and save. Confirm that the
    existing entry is updated in place and is not duplicated.
14. Pause it, confirm it is disabled, then resume it.
15. Delete it and confirm it disappears from the list.
16. Set the Timer random-color mode to a fixed custom range, create another event,
    and confirm the resulting countdown uses that configured color range.
17. Create a weekly event with Monday–Friday selected, a time a few minutes in the
    future, a 2-minute duration, and a message. Confirm the selected days, time,
    duration, and next execution are displayed correctly.
18. Pause the weekly event, edit its selected weekdays and message, then save. Confirm
    its ID/list entry remains singular and it remains paused.
19. Remove all selected weekdays and submit. Confirm the day-selection group gets
    a red frame and the specific “select at least one weekday” hint.

## Runtime behavior

1. Hide the visual Timer module in Settings while leaving Quickshell running.
2. Wait for the scheduled event. Confirm that a regular countdown is created
   and that its configured message is shown in the normal Timer completion UI.
3. Show the Timer module again and confirm that the running countdown is visible.
4. Restart Quickshell before the next weekly occurrence. Confirm the schedule
   is still present and fires once at the next selected time.
5. Change the active appearance profile. Confirm scheduled events remain
   unchanged because they are stored separately from profiles.

## Late starts and system time

1. Create a one-time event for 09:30 with a duration of 30 minutes. If Quickshell
   observes it at 09:45, confirm that the normal Timer starts with 15 minutes
   remaining and still ends at 10:00. The timer's configured interval remains
   30 minutes, so its progress should reflect that 15 minutes have already elapsed.
2. Confirm that an event observed at 09:59:59 starts with one second remaining.
   If it is first observed at 10:00:00 or later, it is marked as missed and no
   countdown is created.
3. Repeat both checks with a weekly event. A late occurrence inside its own
   duration window starts with only the remaining time; an occurrence at or
   beyond its end is skipped and the next selected weekday remains scheduled.
4. The daemon scans schedules every five seconds. This means it discovers a
   due event on the next scan, but always computes the timer deadline from the
   original scheduled start plus duration; it never extends the end because of
   scan latency or a Quickshell restart.
5. Confirm that the schedule uses the local system time. Change the system time
   zone while future one-time and weekly entries exist; after the daemon polls,
   confirm their next run still resolves to the configured date/time in the new
   local zone.
6. Inspect daylight-saving transitions when practical. A one-time wall-clock
   time that does not exist during a spring-forward gap should be marked missed,
   not fired at a silently adjusted time. Weekly entries should skip a nonexistent
   occurrence and continue on the next selected weekday.

Note: scheduled events execute while Quickshell is running. No separate
systemd user service is installed by this feature.

## Calendar integration

Calendar and the Timer schedule editor must operate on the same one-time
schedule records. See `../calendar/CALENDAR_TIMER_INTEGRATION_MANUAL_TESTS.md`
for the paired Calendar/Settings creation, edit, pause/resume, delete, multiple
same-date events, and ordinary-note coexistence checks.
