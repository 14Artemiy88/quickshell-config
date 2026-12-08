import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/timer/TimerFinishedNotification.js" as FinishedNotification
import "../../../js/notifications/NotificationDnd.js" as NotificationDnd
import "../../../js/notifications/NotificationHistory.js" as NotificationHistory
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView {
        id: timerWidgetSource
        path: Qt.resolvedUrl("../../../components/TimerWidget.qml")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: shellSource
        path: Qt.resolvedUrl("../../../shell.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("completion transitions include timers outside the five visible rows", function() {
            var timers = []
            for (var i = 0; i < 7; ++i)
                timers.push({ file: "timer-" + (i + 1), ding: 0, comment: "Timer " + (i + 1) })

            var initial = FinishedNotification.updateDingState({}, timers)
            Test.same(initial.finished.length, 0, "initial active snapshot emits no completion event")
            Test.same(Object.keys(initial.state).length, 7, "all seven timers are tracked, not only visible rows")

            timers[6] = { file: "timer-7", ding: 1, comment: "Hidden timer" }
            var completed = FinishedNotification.updateDingState(initial.state, timers)
            Test.same(completed.finished.length, 1, "a timer beyond row five still emits completion")
            Test.same(completed.finished[0].file, "timer-7", "the hidden timer identity is preserved")
            Test.same(completed.state["timer-7"], true, "the hidden timer completion is latched")
        })

        Test.runCase("completion is emitted once and a deliberate timer restart rearms it", function() {
            var state = FinishedNotification.updateDingState({}, [{ file: "timer-a", ding: 0 }]).state
            var finished = FinishedNotification.updateDingState(state, [{ file: "timer-a", ding: 1 }])
            Test.same(finished.finished.length, 1, "false-to-true emits once")
            var repeated = FinishedNotification.updateDingState(finished.state, [{ file: "timer-a", ding: 1 }])
            Test.same(repeated.finished.length, 0, "repeated ding snapshots do not duplicate the notification")
            var restarted = FinishedNotification.updateDingState(repeated.state, [{ file: "timer-a", ding: 0 }])
            Test.same(restarted.finished.length, 0, "refreshing the timer rearms without notifying")
            var finishedAgain = FinishedNotification.updateDingState(restarted.state, [{ file: "timer-a", ding: 1 }])
            Test.same(finishedAgain.finished.length, 1, "the restarted timer can notify when it finishes again")
        })

        Test.runCase("already-finished timers on initial startup do not replay old notifications", function() {
            var first = FinishedNotification.updateDingState({}, [{ file: "old-timer", ding: 1 }])
            Test.same(first.finished.length, 0, "a timer already finished on first sight is not replayed")
            var second = FinishedNotification.updateDingState(first.state, [{ file: "old-timer", ding: 1 }])
            Test.same(second.finished.length, 0, "subsequent snapshots remain quiet")
        })

        Test.runCase("incomplete ding metadata preserves known state and can recover", function() {
            var unknown = FinishedNotification.updateDingState({}, [{ file: "timer-unknown", ding: null }])
            Test.same(unknown.state["timer-unknown"], null, "first incomplete snapshot records unknown state")
            var laterFinished = FinishedNotification.updateDingState(unknown.state, [{ file: "timer-unknown", ding: 1 }])
            Test.same(laterFinished.finished.length, 1, "completion after an unknown snapshot is not lost")

            var confirmed = FinishedNotification.updateDingState({}, [{ file: "timer-known", ding: 1 }])
            var malformed = FinishedNotification.updateDingState(confirmed.state, [{ file: "timer-known", ding: "invalid" }])
            Test.same(malformed.state["timer-known"], true, "malformed metadata does not clear a confirmed completion")
            var recovered = FinishedNotification.updateDingState(malformed.state, [{ file: "timer-known", ding: 1 }])
            Test.same(recovered.finished.length, 0, "recovery of the same completion does not duplicate it")
        })

        Test.runCase("removed timer files are pruned from completion tracking", function() {
            var active = FinishedNotification.updateDingState({}, [
                { file: "timer-a", ding: 0 }, { file: "timer-b", ding: 1 }
            ])
            var pruned = FinishedNotification.updateDingState(active.state, [{ file: "timer-a", ding: 0 }])
            Test.same(Object.prototype.hasOwnProperty.call(pruned.state, "timer-b"), false,
                      "removed timer state is discarded using the complete daemon snapshot")
        })

        Test.runCase("notification mode routing and payload fallback are deterministic", function() {
            Test.same(FinishedNotification.normalizeMode(undefined), "popup", "default route retains the old popup")
            Test.same(FinishedNotification.normalizeMode("system"), "system", "system-only mode is retained")
            Test.same(FinishedNotification.normalizeMode("both"), "both", "combined mode is retained")
            Test.same(FinishedNotification.normalizeMode("unknown"), "popup", "invalid mode safely falls back to popup")
            Test.same(FinishedNotification.shouldSendSystem("popup"), false, "popup-only mode does not send a D-Bus notification")
            Test.same(FinishedNotification.shouldShowPopup("system"), false, "system-only mode does not show the popup")
            Test.same(FinishedNotification.shouldSendSystem("both"), true, "combined mode sends a system notification")
            Test.same(FinishedNotification.shouldShowPopup("both"), true, "combined mode also shows the popup")
            Test.same(FinishedNotification.notificationBody("  Meeting  ", "00:00"), "Meeting", "comment is trimmed for the system body")
            Test.same(FinishedNotification.notificationBody("", "00:00"), "00:00", "timer text is the fallback body")
            Test.same(FinishedNotification.notificationBody("", ""), "Время вышло", "empty details use a safe fallback")
            Test.deepSame(FinishedNotification.systemNotificationCommand("Done"), [
                "notify-send", "--app-name=Quickshell Widgets", "--urgency=normal", "--expire-time=8000",
                "Таймер завершён", "Done"
            ], "system command keeps stable app, title and expiry options")
        })

        Test.runCase("notification mode changes apply to future completions without rerouting dispatched events", function() {
            var popupDelivery = FinishedNotification.resolveCompletionDelivery("popup")
            Test.same(popupDelivery.mode, "popup", "the popup mode is captured when the first timer finishes")
            Test.same(popupDelivery.system, false, "popup mode does not send a system notification")
            Test.same(popupDelivery.popup, true, "popup mode queues a popup")

            var queue = FinishedNotification.enqueuePopup([], FinishedNotification.createPopupEntry(
                "timer-a", "Already finished", "#abcdef", "00:00", popupDelivery.mode))
            Test.same(queue.length, 1, "the first completion is already dispatched to the popup queue")
            Test.same(queue[0].deliveryMode, "popup", "the queued event stores its original delivery mode")

            var systemDelivery = FinishedNotification.resolveCompletionDelivery("system")
            Test.same(systemDelivery.mode, "system", "a later completion samples the new system mode")
            Test.same(systemDelivery.system, true, "the later completion sends a system notification")
            Test.same(systemDelivery.popup, false, "the later completion does not enqueue a popup")
            Test.same(queue[0].deliveryMode, "popup", "changing the setting does not reroute an already queued popup")

            var bothDelivery = FinishedNotification.resolveCompletionDelivery("both")
            Test.same(bothDelivery.system, true, "both mode sends a system notification for future completions")
            Test.same(bothDelivery.popup, true, "both mode queues a popup for future completions")
            Test.same(queue.length, 1, "re-enabling popup delivery does not duplicate an earlier completion")

            var dequeued = FinishedNotification.dequeuePopup(queue)
            Test.same(dequeued.entry.deliveryMode, "popup", "the queued popup keeps the route selected at completion time")
            Test.same(dequeued.queue.length, 0, "dismissing the queued event removes only that event")
            Test.same(FinishedNotification.resolveCompletionDelivery("invalid").mode, "popup",
                      "invalid settings preserve the established popup fallback")
        })

        Test.runCase("simultaneous timer completions are emitted independently and exactly once", function() {
            var active = FinishedNotification.updateDingState({}, [
                { file: "timer-a", ding: 0 }, { file: "timer-b", ding: 0 }, { file: "timer-c", ding: 0 }
            ])
            var completed = FinishedNotification.updateDingState(active.state, [
                { file: "timer-a", ding: 1, comment: "Tea" },
                { file: "timer-b", ding: 1, comment: "Meeting" },
                { file: "timer-c", ding: 1, comment: "Laundry" }
            ])
            Test.same(completed.finished.length, 3, "all simultaneous completions produce their own event")
            Test.same(completed.finished[0].file, "timer-a", "first completion keeps its identity")
            Test.same(completed.finished[1].file, "timer-b", "second completion keeps its identity")
            Test.same(completed.finished[2].file, "timer-c", "third completion keeps its identity")
            var repeated = FinishedNotification.updateDingState(completed.state, [
                { file: "timer-a", ding: 1 }, { file: "timer-b", ding: 1 }, { file: "timer-c", ding: 1 }
            ])
            Test.same(repeated.finished.length, 0, "next daemon snapshot does not re-emit any completion")
        })

        Test.runCase("popup completions are queued in FIFO order until each is dismissed", function() {
            var queue = []
            var first = FinishedNotification.createPopupEntry("timer-a", "Tea", "#ff0000", "00:00")
            var second = FinishedNotification.createPopupEntry("timer-b", "Meeting", "#00ff00", "00:00")
            var third = FinishedNotification.createPopupEntry("timer-c", "Laundry", "#0000ff", "00:00")
            queue = FinishedNotification.enqueuePopup(queue, first)
            queue = FinishedNotification.enqueuePopup(queue, second)
            queue = FinishedNotification.enqueuePopup(queue, third)
            Test.same(queue.length, 3, "all queued popups remain pending")
            var next = FinishedNotification.dequeuePopup(queue)
            Test.same(next.entry.file, "timer-a", "first popup is presented first")
            Test.same(next.queue.length, 2, "only the presented popup is removed")
            next = FinishedNotification.dequeuePopup(next.queue)
            Test.same(next.entry.file, "timer-b", "second popup follows")
            next = FinishedNotification.dequeuePopup(next.queue)
            Test.same(next.entry.file, "timer-c", "third popup follows")
            next = FinishedNotification.dequeuePopup(next.queue)
            Test.same(next.entry, null, "empty queue reports no next popup")
            Test.same(next.queue.length, 0, "empty queue remains empty")
            Test.same(FinishedNotification.enqueuePopup([], null).length, 0, "invalid entries are ignored")
        })

        Test.runCase("DND suppression and history retain separate IDs for simultaneous timer notifications", function() {
            var notices = [
                { id: 901, appName: "Quickshell Widgets", summary: "Таймер завершён", body: "Tea" },
                { id: 902, appName: "Quickshell Widgets", summary: "Таймер завершён", body: "Meeting" }
            ]
            Test.same(NotificationDnd.shouldSuppress(notices[0], true, "", "", []), true,
                      "DND evaluates the first timer notification independently")
            Test.same(NotificationDnd.shouldSuppress(notices[1], true, "", "", []), true,
                      "DND evaluates the second timer notification independently")
            var suppressed = { "901": true }
            Test.same(NotificationDnd.isSuppressed(notices[0], suppressed), true, "first DND ID is retained")
            Test.same(NotificationDnd.isSuppressed(notices[1], suppressed), false, "first suppression does not hide the second ID")
            var history = NotificationHistory.upsertEntries([], [
                NotificationDnd.snapshot(notices[0], 1000),
                NotificationDnd.snapshot(notices[1], 1001)
            ], 30)
            Test.same(history.length, 2, "both timer completions enter independent history entries")
            Test.same(String(history[0].id), "901", "first history entry retains its notification ID")
            Test.same(String(history[1].id), "902", "second history entry retains its notification ID")
            Test.same(history[0].appName, history[1].appName, "same sender is grouped without merging the entries")
        })

        Test.runCase("shell presents queued popup completions and sends one system request per completion event", function() {
            var shell = shellSource.text()
            Test.check(shell.indexOf('shell.enqueueTimerFinishedPopup(file, comment, color, timerText, delivery.mode)') >= 0,
                       "every popup completion enters the FIFO queue")
            Test.check(shell.indexOf('function dismissTimerFinishedPopup()') >= 0,
                       "popup dismissal advances the queue")
            Test.same((shell.match(/shell\.dismissTimerFinishedPopup\(\)/g) || []).length, 2,
                      "keyboard and mouse dismissal both advance the queue")
            Test.check(shell.indexOf('Quickshell.execDetached(TimerFinishedNotification.systemNotificationCommand(notificationBody))') >= 0,
                       "each finished event sends its own system notification request")
            Test.check(shell.indexOf('TimerFinishedNotification.enqueuePopup(shell.timerFinishedPopupQueue, entry)') >= 0,
                       "the existing popup is not overwritten when another timer finishes")
        })

        Test.runCase("TimerWidget tracks all timers before limiting its visual rows", function() {
            var widget = timerWidgetSource.text()
            var shell = shellSource.text()
            Test.check(widget.indexOf('import "../js/timer/TimerFinishedNotification.js" as TimerFinishedNotification') >= 0,
                       "TimerWidget imports the completion-state helper")
            var update = widget.indexOf('TimerFinishedNotification.updateDingState(root.dingState, items)')
            var visible = widget.indexOf('const visible = (items || []).slice(0, 5)')
            Test.check(update >= 0 && visible > update, "full snapshot completion tracking runs before the five-row UI slice")
            Test.check(widget.indexOf('root.timerFinished(item.file') >= 0, "every newly completed timer emits the existing signal")
            Test.check(shell.indexOf('TimerFinishedNotification.systemNotificationCommand(notificationBody)') >= 0,
                       "shell dispatches the helper-built system notification")
            Test.check(shell.indexOf('TimerFinishedNotification.resolveCompletionDelivery(Config.timerFinishedNotificationMode)') >= 0,
                       "shell samples the configured route when each timer actually finishes")
        })

        Test.finish("timer-finished-notification-delivery", 12)
    }
}
