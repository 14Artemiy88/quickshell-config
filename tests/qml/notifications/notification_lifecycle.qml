import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationLifecycle.js" as Lifecycle
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: notifications; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }
    FileView { id: persistence; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }

    function ids(records) { return records.map(function(record) { return String(record.id) }) }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("new suppressed notifications receive an independent deadline", function() {
            var notification = { id: 11, summary: "First" }
            var records = Lifecycle.upsertSuppressedRecord([], notification, 1000, 5000, false)
            Test.same(records.length, 1, "one suppression record is created")
            Test.same(records[0].id, "11", "D-Bus ID is normalized")
            Test.same(records[0].receivedAt, 1000, "initial suppression time is stored")
            Test.same(records[0].expiresAt, 6000, "initial deadline uses the configured timeout")
            Test.same(records[0].notification, notification, "record retains the live notification object")
        })

        Test.runCase("ordinary DND reconciliation preserves an existing deadline", function() {
            var first = { id: 21, summary: "Before reload" }
            var second = { id: 21, summary: "Re-adopted object" }
            var initial = Lifecycle.upsertSuppressedRecord([], first, 2000, 9000, false)
            var refreshed = Lifecycle.upsertSuppressedRecord(initial, second, 4500, 12000, false)
            Test.same(refreshed.length, 1, "reconciliation does not duplicate the ID")
            Test.same(refreshed[0].receivedAt, 2000, "original receive time is preserved")
            Test.same(refreshed[0].expiresAt, 11000, "unrelated policy changes do not restart expiry")
            Test.same(refreshed[0].notification, second, "the record points at the current notification instance")
        })

        Test.runCase("reconciliation collapses duplicate IDs without moving the FIFO slot", function() {
            var first = { id: "a", receivedAt: 1, expiresAt: 10 }
            var duplicate = { id: "a", receivedAt: 2, expiresAt: 20 }
            var middle = { id: "b", receivedAt: 3, expiresAt: 30 }
            var last = { id: "c", receivedAt: 4, expiresAt: 40 }
            var next = Lifecycle.upsertSuppressedRecord([first, middle, duplicate, last], { id: "a" }, 50, 100, false)
            Test.deepSame(ids(next), ["a", "b", "c"], "duplicate entries collapse at the first matching position")
            Test.same(next[0].receivedAt, 1, "first record owns the preserved deadline")
            Test.same(next[0].expiresAt, 10, "later duplicate cannot extend the deadline")
            Test.same(next[1], middle, "unrelated records retain identity and order")
            Test.same(next[2], last, "later records retain order")
        })

        Test.runCase("Notify replacesId refreshes only the matching notification deadline", function() {
            var a = { id: 31 }
            var b = { id: 32 }
            var initial = Lifecycle.upsertSuppressedRecord([], a, 100, 5000, false)
            initial = Lifecycle.upsertSuppressedRecord(initial, b, 200, 6000, false)
            var replacement = { id: 31, summary: "Updated" }
            var next = Lifecycle.upsertSuppressedRecord(initial, replacement, 900, 1500, true)
            Test.deepSame(ids(next), ["31", "32"], "replacement does not move its queue position")
            Test.same(next[0].receivedAt, 900, "replacement starts a fresh receive deadline")
            Test.same(next[0].expiresAt, 2400, "replacement uses its updated timeout")
            Test.same(next[1].receivedAt, 200, "other notifications keep their original receive time")
            Test.same(next[1].expiresAt, 6200, "other notifications keep their original deadline")
        })

        Test.runCase("persistent notifications remain without an expiry deadline", function() {
            var records = Lifecycle.upsertSuppressedRecord([], { id: 41 }, 500, 0, false)
            Test.same(records[0].expiresAt, 0, "zero timeout remains non-expiring")
            var next = Lifecycle.upsertSuppressedRecord(records, { id: 41 }, 900, 0, false)
            Test.same(next[0].expiresAt, 0, "reconciliation preserves a persistent record")
        })

        Test.runCase("invalid identifiers and malformed deadlines are safe", function() {
            Test.same(Lifecycle.upsertSuppressedRecord([], { id: null }, 1, 10, false).length, 0, "missing IDs are ignored")
            Test.same(Lifecycle.upsertSuppressedRecord([], { id: 51 }, NaN, Infinity, false)[0].receivedAt, 0, "invalid receive time falls back safely")
            Test.same(Lifecycle.upsertSuppressedRecord([], { id: 52 }, 100, -1, false)[0].expiresAt, 0, "negative timeout is treated as persistent")
        })

        Test.runCase("DND restart contract is configuration-backed, while notification content stays runtime-only", function() {
            Test.same(notifications.text().indexOf("Config.notificationsDoNotDisturb") >= 0, true, "active DND state controls suppression")
            Test.same(notifications.text().indexOf("keepOnReload: true") >= 0, true, "tracked objects are retained only across Quickshell reloads")
            Test.same(persistence.text().indexOf("notificationsDoNotDisturb: config.notificationsDoNotDisturb") >= 0, true, "DND preference is saved")
            Test.same(persistence.text().indexOf("notificationHistory") < 0, true, "notification content history is not serialized")
        })

        Test.runCase("deferred refresh is accepted only in the same enabled module generation", function() {
            Test.same(Lifecycle.canProcessDeferredRefresh(4, 4, true), true, "current enabled generation may refresh")
            Test.same(Lifecycle.canProcessDeferredRefresh(4, 4, false), false, "disabled module rejects deferred refresh")
            Test.same(Lifecycle.canProcessDeferredRefresh(4, 5, true), false, "re-enabled module rejects callbacks from the prior generation")
            Test.same(Lifecycle.canProcessDeferredRefresh(5, 5, true), true, "new generation accepts newly scheduled work")
        })

        Test.runCase("rapid Notifications off/on does not resurrect stale replacesId refreshes", function() {
            var scheduledGeneration = 10
            var currentGeneration = scheduledGeneration
            var enabled = true
            currentGeneration += 1
            enabled = false
            currentGeneration += 1
            enabled = true
            Test.same(Lifecycle.canProcessDeferredRefresh(scheduledGeneration, currentGeneration, enabled), false, "old callback is rejected after a full off/on cycle")
            Test.same(Lifecycle.canProcessDeferredRefresh(currentGeneration, currentGeneration, enabled), true, "new callback in the active generation is accepted")
        })

        Test.runCase("stale callbacks cannot clear pending markers from the new module generation", function() {
            var pending = { "61": 12, "62": 12 }
            var afterOldCallback = Lifecycle.clearPendingRefreshForGeneration(pending, "61", 11)
            Test.deepSame(afterOldCallback, pending, "old generation leaves the newer pending marker untouched")
            var afterCurrentCallback = Lifecycle.clearPendingRefreshForGeneration(afterOldCallback, "61", 12)
            Test.deepSame(afterCurrentCallback, { "62": 12 }, "current generation clears only its own notification marker")
            Test.same(Lifecycle.clearPendingRefreshForGeneration(afterCurrentCallback, "62", NaN)["62"], 12, "invalid generations cannot clear pending work")
        })

        Test.finish("notification-lifecycle", 10)
    }
}
