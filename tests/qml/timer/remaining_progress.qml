import Quickshell
import Quickshell.Io
import QtQml
import "../lib/TestAssertions.js" as Test
import "../../../js/timer/TimerRemainingNotification.js" as TimerRemainingNotification

ShellRoot {
    FileView {
        id: timerWidgetSource
        path: Qt.resolvedUrl("../../../components/TimerWidget.qml")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: timerSettingsSource
        path: Qt.resolvedUrl("../../../components/settings/sections/SettingsTimersSection.qml")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: notificationsSource
        path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: timerNotificationScriptSource
        path: Qt.resolvedUrl("../../../scripts/timer-notification")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("TimerWidget sends remaining-time data to one system notification", function() {
            var widget = timerWidgetSource.text()
            Test.includesText(widget, 'function syncRemainingTimeNotification(items)', "TimerWidget has a dedicated system-notification synchronizer")
            Test.includesText(widget, 'JSON.stringify(request.items)', "the validated complete active timer snapshot is sent to the notifier")
            Test.includesText(widget, '"update",', "the notifier is refreshed from each daemon snapshot")
            Test.same(widget.indexOf("Primitives.ProgressTrack"), -1, "timer rows no longer render the remaining-time strip")
            Test.same(widget.indexOf("timerShowRemainingProgress"), -1, "the obsolete row-strip setting is gone")
        })
        Test.runCase("system notification supports three independent remaining-time visualizations", function() {
            var settings = timerSettingsSource.text()
            var notifications = notificationsSource.text()
            Test.includesText(settings, 'model: ["Полоса", "Рамка", "Фон"]', "Timer settings expose all three styles")
            Test.includesText(notifications, 'timerRemainingStyle === "bar"', "notification card can draw a bar")
            Test.includesText(notifications, 'timerRemainingStyle === "border"', "notification card can draw a frame")
            Test.includesText(notifications, 'timerRemainingStyle === "background"', "notification card can draw a background")
            Test.includesText(notifications, 'card.timerRemainingFraction', "all styles follow remaining time")
        })
        Test.runCase("detached timer notification updates reject stale snapshots and stale closes", function() {
            var widget = timerWidgetSource.text()
            Test.includesText(widget, 'property string remainingNotificationSession:',
                              "a new TimerWidget lifetime has an independent session token")
            Test.includesText(widget, 'property double remainingNotificationSequence: Date.now() * 1000',
                              "a new TimerWidget lifetime starts with a fresh notification sequence")
            Test.includesText(widget, 'function nextRemainingNotificationSequence()',
                              "TimerWidget generates strictly increasing snapshot IDs")
            Test.includesText(widget, 'root.nextRemainingNotificationSequence()',
                              "both updates and teardown closes carry the sequence")
            Test.includesText(widget, 'sequence,\n            root.remainingNotificationSession',
                              "each detached update forwards both sequence and session")
        })
        Test.runCase("per-timer Background indicators follow progress and close only with their timer", function() {
            var notifications = notificationsSource.text()
            var notifier = timerNotificationScriptSource.text()
            Test.includesText(notifications, 'readonly property real timerRemainingFraction: progressValue >= 0',
                              "each notification card derives its own remaining fraction from its own progress hint")
            Test.includesText(notifications, 'visible: card.timerRemainingNotification && card.timerRemainingStyle === "background"',
                              "Background fill is scoped to timer notification cards")
            Test.includesText(notifications, 'width: fadeMode || !horizontalDirection ? parent.width : parent.width * card.timerRemainingFraction',
                              "horizontal Shrink fill tracks that timer's latest remaining fraction")
            Test.includesText(notifications, 'height: fadeMode || horizontalDirection ? parent.height : parent.height * card.timerRemainingFraction',
                              "vertical Shrink fill tracks that timer's latest remaining fraction")
            Test.includesText(notifications, 'opacity: fadeMode ? 0.46 * card.timerRemainingFraction : 1',
                              "Fade updates opacity while Shrink remains opaque")
            Test.includesText(notifications, 'card.notification !== null && !card.removalPending',
                              "indicator disappears with its own notification card")
            Test.includesText(notifications, 'NotificationDnd.visibleNotifications(',
                              "DND hides a timer card without deleting its tracked notification")
            Test.includesText(notifier, '"--expire-time=0"',
                              "the desktop notification remains alive for the timer lifetime")
            Test.includesText(notifier, 'for state_file in "$state_prefix"*.id',
                              "each timer has an independent notification state file")
            Test.includesText(notifier, 'close_state_file "$state_file"',
                              "completion or deletion closes only that timer's notification")
        })
        Test.runCase("settings reload defers timer notification cleanup until settings are authoritative", function() {
            var duringReload = TimerRemainingNotification.resolveSyncRequest(false, true, true, [], [])
            Test.same(duringReload.action, "defer", "a temporary Settings.loaded=false state does not close active notifications")
            var reloadedEnabled = TimerRemainingNotification.resolveSyncRequest(true, true, true, null,
                [{ file: "/runtime/timer/resumed", remaining_seconds: 25 }])
            Test.same(reloadedEnabled.action, "update", "an enabled timer resumes from the confirmed fallback snapshot")
            Test.same(reloadedEnabled.items.length, 1, "the active timer snapshot is retained across settings reload")
            var explicitEmpty = TimerRemainingNotification.resolveSyncRequest(true, true, true, [], [{ file: "stale" }])
            Test.same(explicitEmpty.action, "update", "a valid authoritative empty snapshot remains distinguishable from an unavailable snapshot")
            Test.same(explicitEmpty.items.length, 0, "an explicit empty daemon snapshot is forwarded as empty")
            var disabled = TimerRemainingNotification.resolveSyncRequest(true, false, true, null, null)
            Test.same(disabled.action, "close", "a loaded disabled Timer state closes outstanding notifications")
            var notificationsDisabled = TimerRemainingNotification.resolveSyncRequest(true, true, false, null, null)
            Test.same(notificationsDisabled.action, "close", "a loaded disabled remaining-time setting closes notifications")
            var incomplete = TimerRemainingNotification.resolveSyncRequest(true, true, true, null, null)
            Test.same(incomplete.action, "defer", "missing snapshots do not masquerade as an authoritative empty list")
        })
        Test.runCase("complete multi-timer snapshots recover after widget and server restarts", function() {
            var snapshot = [
                { file: "/runtime/timers/alpha", duration_minutes: 2, remaining_seconds: 90, paused: 0, ding: 0 },
                { file: "/runtime/timers/bravo", duration_minutes: 4, remaining_seconds: 120, paused: 1, ding: 0 },
                { file: "/runtime/timers/charlie", duration_minutes: 1, remaining_seconds: 6, paused: 0, ding: 0 }
            ]
            var initial = TimerRemainingNotification.resolveSyncRequest(true, true, true, snapshot, null)
            Test.same(initial.action, "update", "an authoritative active snapshot is sent to the notifier")
            Test.same(initial.items.length, 3, "all active timers are recovered, not only visible widget rows")
            Test.same(initial.items[0].file, "/runtime/timers/alpha", "the first timer keeps its identity")
            Test.same(initial.items[1].file, "/runtime/timers/bravo", "the paused timer keeps its identity")
            Test.same(initial.items[2].file, "/runtime/timers/charlie", "the third timer keeps its identity")
            var settingsReload = TimerRemainingNotification.resolveSyncRequest(false, true, true, null, snapshot)
            Test.same(settingsReload.action, "defer", "a settings reload does not close notifications during recovery")
            var daemonRecovered = TimerRemainingNotification.resolveSyncRequest(true, true, true, null, snapshot)
            Test.same(daemonRecovered.action, "update", "the last confirmed timer snapshot is reused after daemon recovery")
            Test.same(daemonRecovered.items.length, 3, "all timer notifications are restored after recovery")
            Test.same(daemonRecovered.items[1].paused, 1, "pause state survives the recovery handoff")
        })
        Test.runCase("per-timer notification IDs are recreated safely after NotificationServer restart", function() {
            var widget = timerWidgetSource.text()
            var notifier = timerNotificationScriptSource.text()
            Test.includesText(widget, 'JSON.stringify(request.items)', "TimerWidget sends the complete validated active timer collection")
            Test.includesText(notifier, 'GetNameOwner s org.freedesktop.Notifications', "the notifier detects a replacement server owner")
            Test.includesText(notifier, 'discard_notification_ids', "IDs from the previous NotificationServer are discarded locally")
            Test.includesText(notifier, 'state_file="${state_prefix}${key_hash}.id"', "each timer retains a separate notification ID")
            Test.includesText(notifier, 'for state_file in "$state_prefix"*.id', "all remaining timer notifications are reconciled independently")
            Test.includesText(notifier, 'previous_owner" != "$current_owner"', "a new server owner cannot inherit old numeric IDs")
        })
        Test.finish("timer-remaining-progress", 7)
    }
}
