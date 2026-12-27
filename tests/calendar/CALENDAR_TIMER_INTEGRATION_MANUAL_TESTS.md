# Calendar and Timer schedule integration — manual KDE Plasma checks

Run these checks in the installed Quickshell shell. The automated tests cover
record projection, schedule command wiring, and state mapping; a live check is
still required for the Calendar overlay, Timer settings page, and countdown UI.

## Create from Calendar

1. Open Calendar and right-click a future date.
2. Confirm the editor initially shows only the date-note description and no
   timer fields. The calendar note is independent from timer comments.
3. Confirm the editor is organized into a “Заметка” section and a “Таймеры”
   section. Note save/delete icons sit beside the note heading rather than in a
   separate button row. The timer heading contains the “+ Добавить” action.
4. Click “+ Добавить”. Confirm the compact form row reads as
   “В [чч]:[мм] на [30] мин”, with a trash icon at its right edge. Below it,
   a single-line optional timer-comment field appears with an icon-only check
   action immediately to its right. There is no separate save-action row. There must be no
   date picker or one-time/weekly selector. The clicked date is used automatically.
5. Add a one-time timer with a future time and duration. Confirm
   the existing Timer countdown starts at the scheduled time and behaves as it
   does for a timer created in Settings.
6. Reopen that date. The existing Calendar event marker must be visible, and
   the date viewer must show the date note separately from timer comments. Each
   timer shows its own time, comment, duration, and current state. Add a second
   timer on the same date and confirm both are listed in clock order under the
   same single date marker.
7. Open Settings → Timers → Расписание. Confirm both events appear there as
   ordinary one-time entries with the same messages, times, durations, and IDs
   represented by the shared schedule store.

## Create and manage from Settings

1. Add a one-time timer in Settings for a future date. Navigate Calendar to that
   date; it must gain the existing event marker and show the same timer
   description in the date viewer.
2. Edit the event in Settings and confirm Calendar reflects the changed time,
   duration, and timer comment without restarting Quickshell. The calendar note
   must remain unchanged.
3. Pause/resume the event in either Calendar or Settings. Confirm the enabled
   state and status label update in both places.
4. Edit an existing timer from Calendar and use the trash icon beside the time
   row. Confirm only that timer is deleted; the date note and other timers remain.
5. Delete the event from Calendar, then confirm it disappears from Settings;
   repeat by deleting from Settings and confirm Calendar loses the timer entry.
6. Complete or pause a timer and confirm its date marker remains, using the
   existing event marker style. Ordinary notes and manually marked dates remain
   independent of timer state.

## Edge cases

1. Try to add a timer to a past date or to a time already passed today. The
   Calendar form must reject it without creating a schedule record.
2. Add a timer without a comment. The entry must remain readable as
   “Без комментария”.
3. Add a timer while a calendar note already exists. Confirm the timer comment
   is independent, editing/deleting the timer never changes the note, and saving
   or deleting the note never changes the timer comment.
4. Open “Добавить таймер”, enter values, then click the trash icon before saving.
   The draft must disappear without creating or deleting any schedule record.
   Repeat while editing an existing timer; the same icon must delete that timer.
5. Confirm weekly schedules continue to be managed by the existing Timer
   settings UI and are not converted into one-time Calendar entries.
6. Scroll the compact Calendar overlay with multiple events; fields and action
   buttons must remain reachable without clipping.

## Calendar editor controls

1. Confirm “Отметить день” is a compact icon-only control in the “Заметка”
   heading row, immediately beside the save icon; it does not consume a separate
   row or occupy the title row. Its tooltip changes
   between marking and unmarking the selected date.
2. In Settings → Calendar → Markers, change the icon glyph, size, color and X/Y
   offsets; confirm the date-mark button updates immediately and survives profile
   Save/Reset.
3. Hover the hour field and scroll: the hour changes. Hold Shift while scrolling
   to use the accelerated step. Middle-click the hour field to set the current
   hour while preserving minutes.
4. Hover the minute field and scroll: minutes change with wraparound. Hold Shift
   to accelerate. Middle-click minutes to reset them to `00`.
5. Hover duration and scroll: it changes by one minute, or ten with Shift.
   Middle-click duration to restore the Timer settings default.
6. In the timer editor, confirm the check action has a visible resting frame (when button borders are enabled) and that hovering it changes the frame to the active accent without introducing a filled background.
7. Open a date with multiple timers, then a date with one timer. Confirm no `index is not defined` warning is emitted and only rows before the final event show a divider.
