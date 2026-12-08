# Timer and Notifications: KDE Plasma acceptance checklist

## Stage closeout

The Timer/Notifications integration now covers monotonic countdown timing, daemon supervision, exactly-once completion, Popup/System/Both routing, persistent per-timer remaining-time notifications, Background indicators, notification-server owner changes, History/DND retention, stale-session rejection, and bounded latest-only dispatch.

The final targeted validation pass ran all 51 Timer scripts, all 47 Notifications scripts, and all 46 infrastructure scripts successfully (144 scripts returned exit code 0). Twenty-nine of those scripts reported QML runtime subcases as **SKIP** because this environment has no `quickshell`/`qs`; those runtime cases are not counted as executed. The repository inventory contains 656 shell tests registered exactly once in `CHECK.sh` and 102 QML suites across 15 feature groups. The full project `CHECK.sh` remains reserved for the v2000 milestone.

This checklist complements the automated Timer/Notifications suites. Run it on a live KDE Plasma session with Quickshell 0.3.1, the Timer module enabled, and the desktop notification service available.

## Before testing

- [ ] Use a disposable profile or record the current Timer and Notifications settings so they can be restored.
- [ ] Ensure the Timer module is enabled.
- [ ] For system-notification cases, enable the Notifications module and allow notifications for **Quickshell Widgets** in KDE.
- [ ] Open Settings and use Settings Search to locate **Способ оповещения**, **Показывать оставшееся время в системном уведомлении**, and **Вид индикатора**. These controls are in the Timer settings under the notification-related section.
- [ ] Start with no active timers and no stale Timer notifications in the KDE notification history.

## Completion delivery: Popup / System / Both

- [ ] Select **Всплывающее окно (Popup)**. Start two short timers with distinct comments and colours. Confirm each completion appears in the in-shell popup, in FIFO order, and only once.
- [ ] Select **Системное уведомление (System)**. Complete a new timer. Confirm one KDE notification appears and no Timer Finished popup is opened.
- [ ] Select **Оба варианта (Both)**. Complete two timers close together. Confirm each completion produces one system notification and one queued popup; dismiss the first popup and verify the second appears next.
- [ ] Start a timer, change the delivery mode while it is running, then let it finish. Confirm the mode in effect at completion is used. Change the setting again while a popup is already queued; confirm the queued popup is not rerouted or discarded.
- [ ] Complete a timer that is outside the five visible Timer rows (create at least six timers and arrange for the sixth to finish first). Confirm its completion is still delivered once.

## Remaining-time notification and Background indicator

- [ ] Enable **Показывать оставшееся время в системном уведомлении**. Start a multi-minute timer. Confirm one persistent KDE notification appears and its remaining-time indicator updates without creating a new notification every tick.
- [ ] Switch **Вид индикатора** through **Полоса (Bar)**, **Рамка (Border)**, and **Фон (Background)**. Confirm the selected representation changes on the existing notification.
- [ ] For **Рамка (Border)**, test both clockwise and counter-clockwise directions.
- [ ] For **Фон (Background)**, test **Уменьшение (Shrink)** in all four directions, then test **Затухание (Fade)**. Confirm the remaining-time representation moves monotonically toward completion.
- [ ] Enable compact notification mode and confirm the layout becomes compact without removing the progress indicator or changing the notification identity.
- [ ] Run two timers with clearly different durations. Confirm each has its own notification and independent progress; updating, pausing, completing, or deleting one must not alter the other.

## Pause, resume, completion, and deletion

- [ ] Pause a timer while its Background notification is visible. Confirm the displayed state indicates pause and the progress stops changing.
- [ ] Leave it paused for at least one minute, resume it, and confirm the remaining duration is preserved rather than consuming the paused interval.
- [ ] Let a timer finish. Confirm its remaining-time notification closes, its completion is delivered once, and later daemon snapshots do not replay the completion.
- [ ] Delete one of two active timers. Confirm only its notification and DND snapshot disappear; the other timer continues updating normally.
- [ ] Restart the Timer daemon while one timer is active and another is paused. Confirm both states recover: the active timer continues from its deadline and the paused timer retains its frozen remaining time.

## DND and History

- [ ] Enable DND, then complete a timer in **System** or **Both** mode. Confirm it is suppressed according to the configured DND policy and appears in the DND/History surfaces as expected.
- [ ] Mark a timer notification as read, leave its remaining-time indicator updating, and confirm repeated progress updates do not mark it unread again or change its original received time.
- [ ] Disable and re-enable DND while a timer is still running. Confirm the same timer retains its original receipt time and does not move to the end of the DND list on every progress update.
- [ ] Delete a timer while DND is active. Disable DND and confirm the deleted timer does not reappear in active notifications, DND history, or Background cards.
- [ ] Confirm the History and DND retention limits remain bounded and that pruning an old timer does not remove another timer's entry.

## Recovery and clock behavior

- [ ] With at least two active timers, restart Quickshell. Confirm the Timer daemon is supervised, active/paused states recover, and each active remaining-time notification is recreated once.
- [ ] Restart the KDE notification service using the normal service/session workflow for the installed Plasma version. Confirm old notification IDs are not reused against the replacement server and active timers receive fresh notifications without duplicates.
- [ ] Temporarily disconnect the session bus in a disposable test session, then restore it. Confirm the watchdog does not restart Quickshell for a brief interruption, but recovers after a persistent loss of NotificationServer ownership.
- [ ] In a controlled test session, move wall-clock time forward and backward while a timer is active. Confirm its remaining duration is unaffected by wall-clock jumps.
- [ ] Run a timer through system suspend and resume. Confirm suspend time is included in the countdown. Repeat with the timer paused; its frozen remaining time must not change.

## Final cleanup and acceptance

- [ ] Restore the original Timer delivery mode, remaining-time notification toggle, indicator style, direction, Background mode, direction, and compact-mode preference.
- [ ] Remove all test timers and confirm their notifications are closed.
- [ ] Confirm no repeated Timer Finished popup, stale Background notification, duplicate KDE notification, or stale DND entry remains.
- [ ] Check the Quickshell journal for QML binding warnings or missing signal-handler warnings during these scenarios.

## Known limits of automated validation

The repository's Bash/JS and QML-suite registration checks cover the daemon, notifier, session ownership, snapshot sequencing, delivery routing, History/DND helpers, and retention rules. A live Quickshell QML runtime and a real KDE NotificationServer are required for the checks above. In an environment without `quickshell`/`qs`, QML runtime cases are reported as **SKIP**, not PASS. The mock D-Bus notifier tests do not replace the live KDE acceptance pass.
