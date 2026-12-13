import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationHistory.js" as History
import "../../../js/notifications/NotificationDnd.js" as Dnd
import "../../../js/notifications/NotificationAppCatalog.js" as Catalog
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: dashboard; path: Qt.resolvedUrl("../../../components/Dashboard.qml"); blockLoading: true; printErrors: false }
    FileView { id: notifications; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // test_notifications_history_app_filter.sh
        Test.runCase("history app choices and combined app/text filters remain stable", function() {
            var history = [
                { id: "mail-1", appName: "KMail", desktopEntry: "org.kde.kmail", summary: "Login failed", body: "Authentication token expired", receivedAt: 300 },
                { id: "chat-1", appName: "Telegram", desktopEntry: "org.telegram.desktop", summary: "Build finished", body: "Deployment completed", receivedAt: 250 },
                { id: "chat-2", appName: "Telegram", desktopEntry: "org.telegram.desktop", summary: "New message", body: "Hello", receivedAt: 240 },
                { id: "browser-1", appName: "Firefox", summary: "Release notes", body: "New browser features", receivedAt: 200 }
            ]
            var grouped = History.groupedEntries(history)
            Test.deepSame(History.applicationNames(history), ["KMail", "Telegram", "Firefox"], "application options follow newest-group order and stay unique")
            Test.deepSame(History.filterEntries(grouped, "", []).map(function(x) { return x.id }), grouped.map(function(x) { return x.id }), "empty query returns all grouped history")
            Test.deepSame(History.filterEntries(grouped, "", ["telegram"]).map(function(x) { return x.id }), ["chat-1", "chat-2"], "app filter is case-insensitive")
            Test.deepSame(History.filterEntries(grouped, "build", ["TELEGRAM"]).map(function(x) { return x.id }), ["chat-1"], "text and app filter combine with AND")
            Test.deepSame(History.filterEntries(grouped, "", ["KMail", "Firefox"]).map(function(x) { return x.id }), ["mail-1", "browser-1"], "multiple selected apps are included")
            Test.same(dashboard.text().indexOf("NotificationHistory.applicationNames(root.notificationHistoryModel)") >= 0, true, "Dashboard derives filter choices from history data")
        })

        // test_notifications_history_collapse.sh
        Test.runCase("history groups are collapsed by default and toggle immutably", function() {
            var initial = ["Mail", "Chat"]
            Test.same(History.isGroupExpanded(initial, "mail"), true, "expanded lookup ignores case")
            Test.same(History.isGroupExpanded(initial, "Calendar"), false, "new groups start collapsed")
            Test.deepSame(History.toggleExpandedGroup(initial, "MAIL"), ["Chat"], "toggle collapses an expanded group")
            Test.deepSame(initial, ["Mail", "Chat"], "toggle does not mutate source state")
            Test.deepSame(History.toggleExpandedGroup(initial, "Calendar"), ["Mail", "Chat", "Calendar"], "toggle expands an unlisted group")
            Test.deepSame(History.toggleExpandedGroup([], ""), [], "empty labels cannot create expanded entries")
            Test.deepSame(History.removeExpandedGroup(initial, "chat"), ["Mail"], "group deletion clears expansion state")
            Test.same(dashboard.text().indexOf("NotificationHistory.toggleExpandedGroup(") >= 0, true, "Dashboard delegates collapse state to shared helper")
        })

        // test_notifications_history_delete.sh
        Test.runCase("deleting one history record preserves all other records", function() {
            var history = [
                { id: "mail-1", appName: "Mail", receivedAt: 300, unread: true },
                { id: "chat-1", appName: "Chat", receivedAt: 250, unread: false },
                { id: "mail-2", appName: "Mail", receivedAt: 200, unread: false },
                { id: "mail-3", appName: "Mail", receivedAt: 100, unread: true }
            ]
            var after = History.removeEntryById(history, "mail-1")
            Test.deepSame(after.map(function(x) { return x.id }), ["chat-1", "mail-2", "mail-3"], "single deletion retains every other ID")
            Test.same(History.unreadCount(after), 1, "unread count is recalculated")
            Test.same(History.groupedEntries(after).filter(function(x) { return x.appGroup === "Mail"; }).length, 2, "app group reflects deletion")
            Test.same(history.length, 4, "original history is immutable")
            Test.same(History.removeEntryById(history, "missing").length, 4, "unknown ID is a no-op")
        })

        // test_notifications_history_group_delete.sh
        Test.runCase("deleting an app group removes all case-insensitive matches", function() {
            var history = [
                { id: "mail-1", appName: "Mail", receivedAt: 400, unread: true },
                { id: "chat-1", appName: "Chat", receivedAt: 350, unread: true },
                { id: "mail-2", appName: "mail", receivedAt: 300, unread: false },
                { id: "calendar-1", desktopEntry: "org.example.calendar", receivedAt: 200, unread: true },
                { id: "chat-2", appName: "Chat", receivedAt: 100, unread: false }
            ]
            var after = History.removeGroupByApp(history, "MAIL")
            Test.deepSame(after.map(function(x) { return x.id }), ["chat-1", "calendar-1", "chat-2"], "all entries in matching visible group are removed")
            Test.same(History.unreadCount(after), 2, "remaining unread count is recalculated")
            Test.deepSame(History.groupedEntries(after).map(function(x) { return x.appGroup; }), ["Chat", "Chat", "org.example.calendar"], "remaining groups are regenerated")
            Test.same(history.length, 5, "source history remains unchanged")
            Test.same(History.removeGroupByApp(history, "").length, 5, "empty group cannot clear history")
        })

        // test_notifications_history_grouping.sh
        Test.runCase("history groups sort by recent app activity and entries sort newest-first", function() {
            var history = [
                { id: "1", appName: "Mail", receivedAt: 100, unread: true },
                { id: "2", appName: "Chat", receivedAt: 200, unread: true },
                { id: "3", appName: "mail", receivedAt: 300, unread: false },
                { id: "4", desktopEntry: "calendar.desktop", receivedAt: 150, unread: true },
                { id: "5", appName: "Chat", receivedAt: 250, unread: false }
            ]
            var grouped = History.groupedEntries(history)
            Test.deepSame(grouped.map(function(x) { return x.id; }), ["3", "1", "5", "2", "4"], "groups follow latest activity and rows are newest-first")
            Test.deepSame(grouped.map(function(x) { return x.appGroup; }), ["Mail", "Mail", "Chat", "Chat", "calendar.desktop"], "group labels preserve first visible identity")
            Test.same(History.unreadCount(history), 3, "unread count includes only unread records")
            Test.same(History.unreadCount(History.markAllRead(history)), 0, "opening history marks all records read")
            Test.same(history[0].unread, true, "mark-all-read does not mutate the source")
        })

        // test_notifications_history_ignore_app.sh
        Test.runCase("per-app history exclusion is independent from popup DND rules and protects ambiguous aliases", function() {
            var senders = [
                { id: "org.mozilla.firefox", desktopEntry: "org.mozilla.firefox", appName: "Firefox", appNameAliases: ["Firefox"] },
                { id: "org.telegram.desktop", desktopEntry: "org.telegram.desktop", appName: "Telegram", appNameAliases: ["Telegram"] }
            ]
            var firefox = { id: 1, desktopEntry: "org.mozilla.firefox", appName: "Firefox" }
            var telegram = { id: 2, desktopEntry: "org.telegram.desktop", appName: "Telegram" }
            Test.same(Dnd.isHistoryIgnored(firefox, "org.mozilla.firefox", senders), true, "history ignore matches canonical desktop ID")
            Test.same(Dnd.isHistoryIgnored(telegram, "org.mozilla.firefox", senders), false, "history ignore does not leak to another sender")
            Test.same(Dnd.isHistoryIgnored(firefox, "Firefox", senders), true, "unique legacy app-name alias remains supported")
            Test.same(Dnd.isHistoryIgnored({ desktopEntry: "", appName: "Firefox" }, "Firefox", senders), true, "name-only event resolves to the unique sender")
            var ambiguous = [
                { id: "mail-a", desktopEntry: "mail-a", appName: "Mail", appNameAliases: ["Mail"] },
                { id: "mail-b", desktopEntry: "mail-b", appName: "Mail", appNameAliases: ["Mail"] }
            ]
            Test.same(Dnd.isHistoryIgnored({ desktopEntry: "mail-a", appName: "Mail" }, "Mail", ambiguous), false, "ambiguous name cannot target multiple sender identities")
            Test.same(Dnd.isHistoryIgnored({ desktopEntry: "mail-a", appName: "Mail" }, "mail-a", ambiguous), true, "canonical rule remains deterministic with a shared name")
            Test.same(Dnd.shouldSuppress(firefox, false, "", "", senders), false, "history-only rule does not suppress popup while DND is off")
            Test.same(Dnd.shouldSuppress(firefox, true, "", "", senders), true, "history-only rule does not bypass global DND")
            Test.same(Dnd.shouldSuppress(firefox, true, "org.mozilla.firefox", "", senders), false, "Ignore DND remains a separate rule")
            Test.same(Dnd.shouldSuppress(firefox, false, "", "org.mozilla.firefox", senders), true, "Disable remains a separate rule")
            Test.same(notifications.text().indexOf("NotificationDnd.isHistoryIgnored(") >= 0, true, "history recording uses the independent exclusion gate")
        })

        // test_notifications_history_management.sh
        Test.runCase("history retention applies age expiry and item limit together", function() {
            var now = 40 * 86400000
            var history = [
                { id: "old", receivedAt: now - 10 * 86400000 },
                { id: "recent-1", receivedAt: now - 2 * 86400000 },
                { id: "recent-2", receivedAt: now - 86400000 },
                { id: "recent-3", receivedAt: now }
            ]
            Test.deepSame(History.pruneEntries(history, now, 3, 200).map(function(x) { return x.id; }), ["recent-1", "recent-2", "recent-3"], "age retention removes expired records")
            Test.deepSame(History.pruneEntries(history, now, 0, 2).map(function(x) { return x.id; }), ["recent-2", "recent-3"], "zero disables age expiry but preserves count limit")
            Test.deepSame(History.pruneEntries(history, now, 365, 1).map(function(x) { return x.id; }), ["recent-3"], "count limit retains newest record")
            Test.check(notifications.text().indexOf("function scheduleNotificationHistoryPrune()") >= 0,
                       "history retention remains scheduled at the nearest expiry")
        })

        // test_notifications_history_search.sh
        Test.runCase("history model search supports sender desktop ID and body terms", function() {
            var grouped = History.groupedEntries([
                { id: "mail-1", appName: "KMail", desktopEntry: "org.kde.kmail", summary: "Login failed", body: "Authentication token expired", receivedAt: 300 },
                { id: "chat-1", appName: "Telegram", desktopEntry: "org.telegram.desktop", summary: "Build finished", body: "Deployment completed", receivedAt: 250 },
                { id: "browser-1", appName: "Firefox", summary: "Release notes", body: "New browser features", receivedAt: 200 }
            ])
            Test.deepSame(History.filterEntries(grouped, "org.kde.kmail", []).map(function(x) { return x.id; }), ["mail-1"], "desktop entry is searchable")
            Test.deepSame(History.filterEntries(grouped, "token expired", []).map(function(x) { return x.id; }), ["mail-1"], "body terms are searchable")
            Test.deepSame(History.filterEntries(grouped, "missing", []).map(function(x) { return x.id; }), [], "unmatched query returns an empty model")
            Test.same(dashboard.text().indexOf("root.filteredNotificationHistoryModel") >= 0, true, "Dashboard renders the filtered history model")
        })

        // test_notifications_history_upsert.sh
        Test.runCase("history upsert replaces by stable ID and enforces retention", function() {
            var original = [
                { id: "mail-1", appName: "Mail", summary: "Old subject", body: "Old body", receivedAt: 100, unread: false },
                { id: "chat-1", appName: "Chat", summary: "Chat item", receivedAt: 90, unread: true }
            ]
            var replaced = History.upsertEntry(original, { id: "mail-1", appName: "New Mail Name", summary: "Updated subject", body: "Updated body", desktopEntry: "org.example.mail", receivedAt: 200, unread: true }, 30)
            Test.deepSame(replaced.map(function(x) { return x.id; }), ["chat-1", "mail-1"], "replacement moves to newest position without duplicating ID")
            Test.same(replaced[1].summary, "Updated subject", "replacement refreshes summary")
            Test.same(replaced[1].body, "Updated body", "replacement refreshes body")
            Test.same(replaced[1].unread, true, "replacement marks the updated event unread")
            Test.same(History.unreadCount(replaced), 2, "unread count follows replacement")
            Test.same(original[0].summary, "Old subject", "original history remains unchanged")
            var capped = History.upsertEntry(replaced, { id: "mail-2", summary: "New", receivedAt: 300 }, 2)
            Test.deepSame(capped.map(function(x) { return x.id; }), ["mail-1", "mail-2"], "item limit stays enforced")
            Test.same(History.upsertEntry(replaced, { summary: "missing ID" }, 30).length, replaced.length, "invalid ID is ignored")
        })

        // test_notifications_history_batching.sh
        Test.runCase("batched history upserts preserve replacement order and stay bounded", function() {
            var original = [
                { id: "a", summary: "A old", receivedAt: 10 },
                { id: "b", summary: "B", receivedAt: 20 },
                { id: "c", summary: "C", receivedAt: 30 }
            ]
            var batch = [
                { id: "d", summary: "D first", receivedAt: 40 },
                { id: "a", summary: "A new", receivedAt: 50 },
                { id: "d", summary: "D latest", receivedAt: 60 },
                { id: "c", summary: "C new", receivedAt: 70 },
                { summary: "invalid ID is ignored" }
            ]
            var updated = History.upsertEntries(original, batch, 10)
            Test.deepSame(updated.map(function(entry) { return entry.id }), ["b", "a", "d", "c"], "last-update order matches sequential upserts")
            Test.same(updated[2].summary, "D latest", "the final duplicate snapshot wins")
            Test.same(original[0].summary, "A old", "batch upserts do not mutate the input history")
            var capped = History.upsertEntries(original, batch, 3)
            Test.deepSame(capped.map(function(entry) { return entry.id }), ["a", "d", "c"], "the configured history limit applies after the whole batch")
            Test.same(History.upsertEntries(original, [{ summary: "no ID" }], 10).length, 3, "a batch without valid IDs is a no-op")

            var stress = []
            for (var i = 0; i < 12000; ++i)
                stress.push({ id: "batch-" + (i % 300), summary: "Update " + i, receivedAt: i })
            var stressResult = History.upsertEntries([], stress, 200)
            Test.same(stressResult.length, 200, "large batches remain within the hard history bound")
            Test.same(stressResult[stressResult.length - 1].summary, "Update 11999", "latest snapshot is retained for every repeated ID")

            var senderSnapshot = [{ id: "org.example.mail", desktopEntry: "org.example.mail", name: "Mail", appNameAliases: ["Mail"] }]
            Test.same(Catalog.sameSenderCatalog(senderSnapshot, JSON.parse(JSON.stringify(senderSnapshot))), true, "unchanged sender snapshots are detected without republishing")
            Test.same(Catalog.sameSenderCatalog(senderSnapshot, [{ id: "org.example.mail", desktopEntry: "org.example.mail", name: "Mail 2", appNameAliases: ["Mail"] }]), false, "changed sender metadata remains observable")
        })

        // test_notifications_history_batching.sh
        Test.runCase("timer remaining replacements preserve read state and DND recency", function() {
            var notificationQml = notifications.text()
            var committed = [
                { id: "timer-1", summary: "Осталось времени", body: "00:30", receivedAt: 100, unread: false },
                { id: "mail-1", summary: "Mail", receivedAt: 90, unread: true }
            ]
            var pending = [
                { id: "timer-1", summary: "Осталось времени", body: "00:20", receivedAt: 110, unread: true }
            ]
            var timerUpdate = {
                id: "timer-1", summary: "Осталось времени", body: "00:10", receivedAt: 300, unread: true
            }
            var preserved = History.preserveReplacementState(committed, pending, timerUpdate)
            Test.same(preserved.unread, false, "the committed read state wins over an older pending unread snapshot")
            Test.same(preserved.receivedAt, 100, "timer progress does not change the original history timestamp")
            Test.same(preserved.body, "00:10", "the latest timer text can still refresh")
            Test.same(committed[0].body, "00:30", "history replacement does not mutate the committed entry")
            Test.includesText(notificationQml, "NotificationHistory.preserveReplacementState(",
                              "timer replacement handling is wired into the notification history recorder")
            Test.includesText(notificationQml, "root.pendingNotificationHistoryEntries = pending.map(",
                              "opening history also marks not-yet-flushed snapshots as read")

            var pendingOnly = History.preserveReplacementState([], [
                { id: "timer-2", receivedAt: 50, unread: false }
            ], { id: "timer-2", receivedAt: 500, unread: true, body: "00:05" })
            Test.same(pendingOnly.unread, false, "pending timer snapshots preserve a user read action before flush")
            Test.same(pendingOnly.receivedAt, 50, "pending timer snapshots retain their first receipt time")
            var fresh = History.preserveReplacementState([], [], { id: "timer-3", receivedAt: 600, unread: true })
            Test.same(fresh.unread, true, "a genuinely new timer notification starts unread")

            var dndHistory = [
                { id: "timer-1", body: "00:30", receivedAt: 100 },
                { id: "message-1", body: "A real message", receivedAt: 200 }
            ]
            var refreshedDnd = Dnd.upsertTimerRemainingSnapshot(dndHistory, {
                id: "timer-1", body: "00:10", receivedAt: 700
            }, 200)
            Test.deepSame(refreshedDnd.map(function(entry) { return entry.id }), ["timer-1", "message-1"],
                          "timer progress refresh keeps its original DND history position")
            Test.same(refreshedDnd[0].receivedAt, 100, "DND timer refresh preserves its original receipt time")
            Test.same(refreshedDnd[0].body, "00:10", "DND timer refresh still updates the current snapshot")
            Test.same(dndHistory[0].body, "00:30", "DND snapshot update does not mutate the source")
        })

        // test_notifications_history_batching.sh
        Test.runCase("history age pruning exposes only the nearest one-shot expiry", function() {
            var oneDay = 86400000
            var history = [
                { id: "new", receivedAt: 5000 },
                { id: "old", receivedAt: 1000 },
                { id: "middle", receivedAt: 3000 }
            ]
            Test.same(History.nextExpiryAt(history, 7), 1000 + 7 * oneDay,
                      "the oldest retained notification determines the next expiry")
            Test.same(History.nextExpiryAt([], 7), 0, "empty history has no scheduled expiry")
            Test.same(History.nextExpiryAt(history, 0), 0, "disabled age retention has no scheduled expiry")
            Test.same(History.nextExpiryAt(history, 999), 1000 + 365 * oneDay,
                      "retention remains clamped to the supported maximum")
            Test.same(History.nextExpiryAt([{ receivedAt: "invalid" }], 1), oneDay,
                      "malformed receipt timestamps expire deterministically")
            var notificationSource = notifications.text()
            Test.includesText(notificationSource, "onNotificationHistoryChanged: root.scheduleNotificationHistoryPrune()")
            Test.includesText(notificationSource, "notificationHistoryPruneTimer.restart()")
            Test.same(notificationSource.indexOf("interval: 60000\n        repeat: true"), -1,
                      "history age pruning no longer wakes every minute")
        })

        Test.finish("notifications-history-filters", 12)
    }
}
