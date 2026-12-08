import Quickshell
import Quickshell.Io
import QtQml
import "../lib/TestAssertions.js" as Test
import "../../../js/timer/TimerFinishedNotification.js" as Finished
import "../../../js/timer/TimerRemainingNotification.js" as Remaining
import "../../../js/notifications/NotificationHistory.js" as History
import "../../../js/notifications/NotificationDnd.js" as Dnd
import "../../../js/notifications/NotificationLifecycle.js" as Lifecycle

ShellRoot {
    FileView { id: timerWidget; path: Qt.resolvedUrl("../../../components/TimerWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }
    FileView { id: notifications; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("two hundred simultaneous completions remain exactly-once and FIFO", function() {
            var timers = []
            for (var i = 0; i < 200; ++i) {
                timers.push({ file: "/runtime/integrated/timer-" + i, comment: "Timer " + i,
                              timer: "00:30", color: "#abcdef", ding: 0 })
            }
            var initial = Finished.updateDingState({}, timers)
            Test.same(initial.finished.length, 0, "initial active snapshot does not finish timers")
            var completed = timers.map(function(item) {
                var copy = Object.assign({}, item)
                copy.ding = 1
                return copy
            })
            var transition = Finished.updateDingState(initial.state, completed)
            Test.same(transition.finished.length, 200, "all simultaneous transitions are captured")

            var queue = []
            var systemCount = 0
            for (var j = 0; j < transition.finished.length; ++j) {
                var mode = ["popup", "system", "both"][j % 3]
                var delivery = Finished.resolveCompletionDelivery(mode)
                if (delivery.system) systemCount++
                if (delivery.popup) queue = Finished.enqueuePopup(queue, Object.assign({}, transition.finished[j], {
                    deliveryMode: delivery.mode
                }))
            }
            Test.same(systemCount, 133, "System/Both routes are counted once per completion")
            Test.same(queue.length, 133, "Popup/Both routes create one FIFO entry each")
            var replay = Finished.updateDingState(transition.state, completed)
            Test.same(replay.finished.length, 0, "replayed daemon snapshot cannot repeat ding")
            var first = Finished.dequeuePopup(queue)
            Test.same(first.entry.file, "/runtime/integrated/timer-0", "first popup keeps the first completed timer")
            Test.same(first.entry.deliveryMode, "popup", "queued popup preserves the completion-time delivery mode")
            Test.same(first.queue.length, 132, "dismissing one popup exposes the remaining FIFO queue")
        })

        Test.runCase("Background progress keeps independent History and DND state across a long run", function() {
            var history = []
            var dndHistory = []
            var records = []
            var suppressed = ({})
            var ids = []
            for (var i = 0; i < 200; ++i) {
                var id = "timer-notify-" + i
                ids.push(id)
                var receivedAt = 100 + i
                var unread = i % 2 === 0
                var entry = { id: id, appName: "Quickshell Widgets", summary: "Timer " + i,
                              body: "00:30", receivedAt: receivedAt, unread: unread }
                history = History.upsertEntry(history, entry, 200)
                dndHistory = Dnd.upsertTimerRemainingSnapshot(dndHistory, entry, 200)
                records = Lifecycle.upsertSuppressedRecord(records, { id: id }, 1000 + i, 0, false)
                suppressed[id] = true
            }

            for (var tick = 1; tick <= 100; ++tick) {
                var updates = []
                for (var index = 0; index < ids.length; ++index) {
                    var snapshot = History.preserveReplacementState(history, [], {
                        id: ids[index], appName: "Quickshell Widgets", summary: "Timer " + index,
                        body: "tick " + tick, receivedAt: 100000 + tick, unread: true
                    })
                    updates.push(snapshot)
                    var dndSnapshot = Dnd.snapshot({ id: ids[index], appName: "Quickshell Widgets",
                        summary: "Timer " + index, body: "tick " + tick }, 200000 + tick)
                    dndHistory = Dnd.upsertTimerRemainingSnapshot(dndHistory, dndSnapshot, 200)
                    records = Lifecycle.upsertSuppressedRecord(records, { id: ids[index] }, 300000 + tick, 0, false)
                }
                history = History.upsertEntries(history, updates, 200)
            }

            Test.same(history.length, 200, "History remains bounded at two hundred events")
            Test.same(dndHistory.length, 200, "DND memory remains bounded at two hundred snapshots")
            Test.same(records.length, 200, "suppression deadlines remain one per notification ID")
            Test.same(history[0].receivedAt, 100, "first timer preserves original History receipt time")
            Test.same(history[0].unread, true, "first timer keeps its original unread state")
            Test.same(history[199].receivedAt, 299, "last timer preserves its independent receipt time")
            Test.same(history[199].unread, false, "last timer keeps its independent read state")
            Test.same(dndHistory[0].receivedAt, 100, "DND refresh does not reorder first timer")
            Test.same(records[0].expiresAt, 0, "Background notifications remain persistent under DND")

            var tracked = ids.slice(50).map(function(id) { return { id: id } })
            suppressed = Dnd.pruneSuppressedIds(suppressed, tracked)
            records = Dnd.pruneRecords(records, tracked)
            dndHistory = Dnd.pruneRecords(dndHistory, tracked)
            Test.same(Object.keys(suppressed).length, 150, "removed timer suppression IDs are pruned")
            Test.same(records.length, 150, "removed timer expiry records are pruned")
            Test.same(dndHistory.length, 150, "removed timer DND snapshots are pruned")
            Test.same(history.length, 200, "DND cleanup does not alter persistent History")
            Test.same(Object.prototype.hasOwnProperty.call(suppressed, ids[199]), true,
                      "the last timer remains independently tracked")
        })

        Test.runCase("latest-only dispatch bounds Background work during server recovery", function() {
            var pending = []
            for (var i = 1; i <= 1000; ++i) {
                var command = ["timer-notification", "update",
                    JSON.stringify([{ file: "/runtime/timer/" + i, remaining_seconds: 1000 - i }]),
                    "background", "", "clockwise", "shrink", "left-to-right", "0", String(i), "integrated"]
                var result = Remaining.enqueueLatestDispatch(pending, command)
                Test.same(result.accepted, true, "complete Background snapshot is accepted")
                pending = result.pending
            }
            Test.same(pending.length, 11, "only one latest full snapshot remains pending")
            Test.same(JSON.parse(pending[2])[0].file, "/runtime/timer/1000", "newest snapshot wins")
            Test.same(pending[9], "1000", "newest sequence remains paired with its snapshot")
            var rejected = Remaining.enqueueLatestDispatch(pending, null)
            Test.same(rejected.accepted, false, "invalid callback cannot erase pending work")
            Test.same(rejected.pending[9], "1000", "invalid callback preserves the newest accepted snapshot")
        })

        Test.runCase("production widgets share completion, Background, History and DND lifecycle wiring", function() {
            Test.includesText(timerWidget.text(), "TimerFinishedNotification.updateDingState(root.dingState, items)",
                              "TimerWidget processes completion transitions from the full snapshot")
            Test.includesText(timerWidget.text(), "id: remainingNotificationProcess",
                              "TimerWidget owns one managed Background notifier process")
            Test.includesText(shellSource.text(), "TimerFinishedNotification.enqueuePopup(shell.timerFinishedPopupQueue, entry)",
                              "shell routes completed Popup events into the FIFO queue")
            Test.includesText(notifications.text(), "NotificationHistory.preserveReplacementState(",
                              "Notifications preserves read state and receipt time for Background updates")
            Test.includesText(notifications.text(), "NotificationDnd.upsertTimerRemainingSnapshot(",
                              "Notifications updates DND state in place")
            Test.includesText(notifications.text(), "root.dndMemoryHistory = NotificationDnd.pruneRecords(root.dndMemoryHistory, tracked)",
                              "Notifications prunes removed timer state from DND memory")
        })

        Test.finish("timer-notifications-integrated-recovery", 4)
    }
}
