import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationHistory.js" as History
import "../../../js/notifications/NotificationDnd.js" as Dnd
import "../../../js/notifications/NotificationLifecycle.js" as Lifecycle
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: notifications; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("long-running timer replacements preserve one history entry and its original state", function() {
            var history = [
                { id: "timer-alpha", appName: "Quickshell Widgets", summary: "Alpha", body: "Осталось 10 минут", receivedAt: 100, unread: false },
                { id: "mail-1", appName: "KMail", summary: "Письмо", receivedAt: 200, unread: true },
                { id: "timer-bravo", appName: "Quickshell Widgets", summary: "Bravo", body: "Осталось 8 минут", receivedAt: 300, unread: true },
                { id: "chat-1", appName: "Telegram", summary: "Сообщение", receivedAt: 400, unread: false }
            ]

            for (var tick = 1; tick <= 10000; ++tick) {
                var alpha = History.preserveReplacementState(history, [], {
                    id: "timer-alpha", appName: "Quickshell Widgets", summary: "Alpha",
                    body: "Осталось " + (10000 - tick) + " секунд", receivedAt: 100000 + tick, unread: true
                })
                var bravo = History.preserveReplacementState(history, [], {
                    id: "timer-bravo", appName: "Quickshell Widgets", summary: "Bravo",
                    body: "Осталось " + (20000 - tick) + " секунд", receivedAt: 200000 + tick, unread: true
                })
                history = History.upsertEntries(history, [alpha, bravo], 200)
            }

            Test.same(history.length, 4, "timer progress does not grow the history model")
            Test.same(history.filter(function(entry) { return entry.id === "timer-alpha" }).length, 1,
                      "Alpha keeps exactly one history entry")
            Test.same(history.filter(function(entry) { return entry.id === "timer-bravo" }).length, 1,
                      "Bravo keeps exactly one history entry")
            var alphaEntry = history.filter(function(entry) { return entry.id === "timer-alpha" })[0]
            var bravoEntry = history.filter(function(entry) { return entry.id === "timer-bravo" })[0]
            Test.same(alphaEntry.receivedAt, 100, "Alpha retains its original receipt time")
            Test.same(bravoEntry.receivedAt, 300, "Bravo retains its original receipt time")
            Test.same(alphaEntry.unread, false, "Alpha stays read after every progress tick")
            Test.same(bravoEntry.unread, true, "Bravo keeps its original unread state")
            Test.same(alphaEntry.body, "Осталось 0 секунд", "Alpha displays the most recent progress snapshot")
            Test.same(bravoEntry.body, "Осталось 10000 секунд", "Bravo displays the most recent progress snapshot")
            Test.deepSame(History.groupedEntries(history).filter(function(entry) {
                return entry.appGroup === "Quickshell Widgets"
            }).map(function(entry) { return entry.id }), ["timer-bravo", "timer-alpha"],
                "history grouping remains ordered by original receipt time")
        })

        Test.runCase("DND timer refreshes preserve FIFO slots and persistent deadlines", function() {
            var dndHistory = [
                { id: "message-before", summary: "Before", receivedAt: 50 },
                { id: "timer-alpha", summary: "Alpha 10:00", receivedAt: 100 },
                { id: "message-middle", summary: "Middle", receivedAt: 150 },
                { id: "timer-bravo", summary: "Bravo 08:00", receivedAt: 200 },
                { id: "message-after", summary: "After", receivedAt: 250 }
            ]
            var notifications = [
                { id: "message-before", expireTimeout: 5000 },
                { id: "timer-alpha", expireTimeout: 0 },
                { id: "message-middle", expireTimeout: 7000 },
                { id: "timer-bravo", expireTimeout: 0 },
                { id: "message-after", expireTimeout: 9000 }
            ]
            var records = []
            for (var n = 0; n < notifications.length; ++n)
                records = Lifecycle.upsertSuppressedRecord(records, notifications[n], 1000 + n, notifications[n].expireTimeout, false)
            var initialOrder = dndHistory.map(function(entry) { return entry.id })
            var alphaStart = records.filter(function(record) { return record.id === "timer-alpha" })[0]
            var bravoStart = records.filter(function(record) { return record.id === "timer-bravo" })[0]

            for (var tick = 1; tick <= 10000; ++tick) {
                var alphaSnapshot = Dnd.snapshot({ id: "timer-alpha", summary: "Alpha " + tick }, 300000 + tick)
                var bravoSnapshot = Dnd.snapshot({ id: "timer-bravo", summary: "Bravo " + tick }, 400000 + tick)
                dndHistory = Dnd.upsertTimerRemainingSnapshot(dndHistory, alphaSnapshot, 200)
                dndHistory = Dnd.upsertTimerRemainingSnapshot(dndHistory, bravoSnapshot, 200)
                records = Lifecycle.upsertSuppressedRecord(records, notifications[1], 500000 + tick, 0, false)
                records = Lifecycle.upsertSuppressedRecord(records, notifications[3], 600000 + tick, 0, false)
            }

            Test.deepSame(dndHistory.map(function(entry) { return entry.id }), initialOrder,
                          "timer ticks do not reorder suppressed DND history")
            Test.same(dndHistory.filter(function(entry) { return entry.id === "timer-alpha" }).length, 1,
                      "Alpha keeps one DND snapshot")
            Test.same(dndHistory.filter(function(entry) { return entry.id === "timer-bravo" }).length, 1,
                      "Bravo keeps one DND snapshot")
            Test.same(dndHistory.filter(function(entry) { return entry.id === "timer-alpha" })[0].receivedAt, 100,
                      "Alpha keeps its original DND receipt time")
            Test.same(dndHistory.filter(function(entry) { return entry.id === "timer-bravo" })[0].receivedAt, 200,
                      "Bravo keeps its original DND receipt time")
            var alphaEnd = records.filter(function(record) { return record.id === "timer-alpha" })[0]
            var bravoEnd = records.filter(function(record) { return record.id === "timer-bravo" })[0]
            Test.same(alphaEnd.receivedAt, alphaStart.receivedAt, "Alpha suppression record keeps its FIFO timestamp")
            Test.same(bravoEnd.receivedAt, bravoStart.receivedAt, "Bravo suppression record keeps its FIFO timestamp")
            Test.same(alphaEnd.expiresAt, 0, "Alpha remains persistent under DND")
            Test.same(bravoEnd.expiresAt, 0, "Bravo remains persistent under DND")
            Test.same(records.length, 5, "DND reconciliation does not accumulate timer records")
        })

        Test.runCase("history and DND buffers stay bounded and prune only removed timer IDs", function() {
            var history = []
            var dndHistory = []
            for (var i = 0; i < 260; ++i) {
                var entry = { id: "notification-" + i, appName: "Test", summary: "Entry " + i, receivedAt: i + 1, unread: true }
                history = History.upsertEntries(history, [entry], 200)
                dndHistory = Dnd.upsertTimerRemainingSnapshot(dndHistory, entry, 200)
            }
            Test.same(history.length, 200, "history respects its configured hard upper bound")
            Test.same(dndHistory.length, 200, "DND memory history respects its hard upper bound")
            Test.same(history[0].id, "notification-60", "history evicts the oldest excess entries")
            Test.same(dndHistory[0].id, "notification-60", "DND history evicts the oldest excess entries")

            var tracked = [{ id: "timer-bravo" }]
            var suppressedIds = Dnd.pruneSuppressedIds({ "timer-alpha": true, "timer-bravo": true }, tracked)
            var suppressedRecords = Dnd.pruneRecords([
                { id: "timer-alpha", expiresAt: 0 },
                { id: "timer-bravo", expiresAt: 0 }
            ], tracked)
            Test.deepSame(suppressedIds, { "timer-bravo": true }, "removed Alpha suppression ID is pruned")
            Test.deepSame(suppressedRecords.map(function(record) { return record.id }), ["timer-bravo"],
                          "removed Alpha expiry record is pruned without affecting Bravo")
        })

        Test.runCase("DND toggles preserve timer receipt order and remove only no-longer-tracked snapshots", function() {
            var history = [
                { id: "timer-alpha", appName: "Quickshell Widgets", summary: "Alpha", receivedAt: 100, unread: false },
                { id: "timer-bravo", appName: "Quickshell Widgets", summary: "Bravo", receivedAt: 200, unread: true }
            ]
            var notifications = [
                { id: "timer-alpha", summary: "Alpha 10:00", expireTimeout: 0,
                  hints: { "x-qsw-timer-remaining": "1" } },
                { id: "timer-bravo", summary: "Bravo 08:00", expireTimeout: 0,
                  hints: { "x-qsw-timer-remaining": "1" } }
            ]
            var dndHistory = []
            var records = []
            var suppressedIds = ({})

            function suppress(index, now) {
                var notification = notifications[index]
                var snapshot = Dnd.snapshot(notification, now)
                snapshot.receivedAt = History.preservedReceiptTime(history, [], snapshot)
                dndHistory = Dnd.upsertTimerRemainingSnapshot(dndHistory, snapshot, 200)
                records = Lifecycle.upsertSuppressedRecord(records, notification, now, 0, false)
                suppressedIds[String(notification.id)] = true
            }

            suppress(0, 1000)
            suppress(1, 1100)
            Test.deepSame(dndHistory.map(function(entry) { return entry.id }), ["timer-alpha", "timer-bravo"],
                          "both timer notifications enter DND history independently")
            Test.same(dndHistory[0].receivedAt, 100, "Alpha keeps its original history receipt time")
            Test.same(dndHistory[1].receivedAt, 200, "Bravo keeps its original history receipt time")

            // DND off makes both tracked notifications visible and releases
            // their DND-only snapshots/expiry records without touching History.
            var visibleIds = ({ "timer-alpha": true, "timer-bravo": true })
            Object.keys(visibleIds).forEach(function(id) { delete suppressedIds[id] })
            records = records.filter(function(record) { return visibleIds[String(record.id)] !== true })
            dndHistory = dndHistory.filter(function(entry) { return visibleIds[String(entry.id)] !== true })
            Test.same(Object.keys(suppressedIds).length, 0, "DND off releases all visible suppression IDs")
            Test.same(records.length, 0, "DND off releases all visible expiry records")
            Test.same(dndHistory.length, 0, "DND off clears only the DND-only snapshots")
            Test.same(history[0].unread, false, "DND off does not change Alpha read state")
            Test.same(history[1].unread, true, "DND off does not change Bravo unread state")

            // A later DND enable suppresses the same still-tracked IDs again.
            // Their event timestamps come from persistent History, not from
            // the time at which DND was toggled back on.
            suppress(0, 5000)
            suppress(1, 5100)
            Test.same(dndHistory[0].receivedAt, 100, "re-suppressed Alpha keeps its first receipt time")
            Test.same(dndHistory[1].receivedAt, 200, "re-suppressed Bravo keeps its first receipt time")
            Test.same(dndHistory[0].receivedAt < dndHistory[1].receivedAt, true,
                      "DND FIFO order does not change after an off/on cycle")

            // Alpha finishes or is deleted while DND remains active. The
            // tracked model now contains only Bravo, so all DND buffers prune
            // Alpha without disturbing Bravo's independent notification.
            var tracked = [notifications[1]]
            suppressedIds = Dnd.pruneSuppressedIds(suppressedIds, tracked)
            records = Dnd.pruneRecords(records, tracked)
            dndHistory = Dnd.pruneRecords(dndHistory, tracked)
            Test.deepSame(Object.keys(suppressedIds), ["timer-bravo"], "removed Alpha suppression ID is pruned")
            Test.deepSame(records.map(function(record) { return record.id }), ["timer-bravo"],
                          "removed Alpha expiry record is pruned")
            Test.deepSame(dndHistory.map(function(entry) { return entry.id }), ["timer-bravo"],
                          "removed Alpha DND snapshot is pruned")

            // DND off after Alpha was removed must leave no stale Alpha record
            // and only release the still-tracked Bravo notification.
            visibleIds = ({ "timer-bravo": true })
            Object.keys(visibleIds).forEach(function(id) { delete suppressedIds[id] })
            records = records.filter(function(record) { return visibleIds[String(record.id)] !== true })
            dndHistory = dndHistory.filter(function(entry) { return visibleIds[String(entry.id)] !== true })
            Test.same(Object.keys(suppressedIds).length, 0, "DND off clears remaining suppression IDs")
            Test.same(records.length, 0, "DND off clears remaining expiry records")
            Test.same(dndHistory.length, 0, "DND off clears remaining timer snapshots")
        })

        Test.includesText(notifications.text(), "NotificationDnd.upsertTimerRemainingSnapshot(",
                          "Notifications uses stable-ID DND progress upserts")
        Test.includesText(notifications.text(), "NotificationHistory.preserveReplacementState(",
                          "Notifications retains timer history state on replacement")
        Test.includesText(notifications.text(), "NotificationHistory.preservedReceiptTime(",
                          "DND re-suppression keeps the original timer event time")
        Test.includesText(notifications.text(), "root.dndMemoryHistory = NotificationDnd.pruneRecords(root.dndMemoryHistory, tracked)",
                          "removed tracked notifications are pruned from DND memory history")
        Test.finish("notification-timer-retention", 4)
    }
}
