import Quickshell
import Quickshell.Io
import QtQml
import "../lib/TestAssertions.js" as Test
import "../../../js/timer/TimerRemainingNotification.js" as TimerRemainingNotification

ShellRoot {
    FileView {
        id: widgetSource
        path: Qt.resolvedUrl("../../../components/TimerWidget.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("hundreds of notifier snapshots coalesce to the latest complete state", function() {
            var pending = []
            var coalesced = 0
            for (var i = 1; i <= 1000; ++i) {
                var command = ["timer-notification", "update",
                    JSON.stringify([{ file: "/runtime/timer/" + i, remaining_seconds: 1000 - i }]),
                    "background", "", "clockwise", "shrink", "left-to-right", "0", String(i), "session"]
                var result = TimerRemainingNotification.enqueueLatestDispatch(pending, command)
                Test.same(result.accepted, true, "a complete notifier command is accepted")
                if (result.coalesced) coalesced += 1
                pending = result.pending
            }
            Test.same(coalesced, 999, "all intermediate pending snapshots are replaced")
            Test.same(pending.length, 11, "only one complete command remains queued")
            Test.same(JSON.parse(pending[2])[0].file, "/runtime/timer/1000",
                      "the newest full timer snapshot wins")
            Test.same(pending[9], "1000", "the final sequence is retained")
        })
        Test.runCase("taking a pending command is one-shot and does not share its array", function() {
            var original = ["script", "update", "[]", "background"]
            var taken = TimerRemainingNotification.takeLatestDispatch(original)
            Test.same(taken.hasCommand, true, "a queued command is available")
            Test.same(taken.command.length, original.length, "the entire argument vector is preserved")
            Test.same(taken.pending.length, 0, "the pending slot is emptied")
            taken.command[1] = "mutated"
            Test.same(original[1], "update", "the worker receives a defensive copy")
            Test.same(TimerRemainingNotification.takeLatestDispatch([]).hasCommand, false,
                      "an empty pending slot cannot launch another process")
        })
        Test.runCase("a close supersedes older updates and a later update supersedes close", function() {
            var first = TimerRemainingNotification.enqueueLatestDispatch([], ["script", "update", "snapshot-a"])
            var close = TimerRemainingNotification.enqueueLatestDispatch(first.pending, ["script", "close", "2", "session"])
            Test.same(close.coalesced, true, "close replaces an update waiting behind the active worker")
            Test.same(close.pending[1], "close", "the newest close is retained")
            var resumed = TimerRemainingNotification.enqueueLatestDispatch(close.pending, ["script", "update", "snapshot-b"])
            Test.same(resumed.coalesced, true, "a later authoritative update replaces a pending close")
            Test.same(resumed.pending[1], "update", "the newest action is retained")
            Test.same(resumed.pending[2], "snapshot-b", "the resumed full snapshot is not truncated")
        })
        Test.runCase("invalid requests cannot erase a valid pending command", function() {
            var queued = TimerRemainingNotification.enqueueLatestDispatch([], ["script", "update", "[]"])
            var rejected = TimerRemainingNotification.enqueueLatestDispatch(queued.pending, null)
            Test.same(rejected.accepted, false, "a missing command is rejected")
            Test.same(rejected.pending[1], "update", "the previous valid request remains pending")
            Test.same(rejected.pending[2], "[]", "an explicit empty snapshot remains distinguishable")
        })
        Test.runCase("TimerWidget uses one managed notifier process and a latest-only pending slot", function() {
            var widget = widgetSource.text()
            Test.includesText(widget, 'Process {\n        id: remainingNotificationProcess',
                              "one managed Process owns notifier execution")
            Test.includesText(widget, 'if (remainingNotificationProcess.running || !root.remainingNotificationDispatchPending) return',
                              "a second notifier process cannot start while one is active")
            Test.includesText(widget, 'root.queueRemainingNotificationCommand([',
                              "all timer snapshot deliveries pass through the coalescing queue")
            Test.includesText(widget, 'onRunningChanged:',
                              "the latest pending snapshot is drained when the process exits")
            var syncFunction = widget.substring(widget.indexOf('function syncRemainingTimeNotification(items)'),
                                                widget.indexOf('function syncTimerModel(items)'))
            Test.same(syncFunction.indexOf('Quickshell.execDetached'), -1,
                      "per-tick updates no longer spawn unbounded detached notifier processes")
            Test.includesText(widget, 'Component.onDestruction: Quickshell.execDetached([Quickshell.shellDir + "/scripts/timer-notification", "close"',
                              "the final close remains detached during widget destruction")
        })
        Test.finish("timer-notification-dispatch-queue", 5)
    }
}
