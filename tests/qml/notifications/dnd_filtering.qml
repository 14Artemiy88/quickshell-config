import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationDnd.js" as Dnd
import "../../../js/notifications/NotificationAppCatalog.js" as Catalog
import "../../../js/notifications/NotificationAppSearch.js" as AppSearch
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: notifications; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }
    FileView { id: dndSettings; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsDndSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: persistence; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }

    function fakeDesktopEntry(id) {
        return { id: id, name: id, genericName: "", comment: "", keywords: [], categories: [], execString: "", startupClass: "", runInTerminal: false, icon: "" }
    }

    Component.onCompleted: {
        Test.begin()

        // test_notifications_dnd.sh
        Test.runCase("DND filters tracked notifications and bounds in-memory snapshots", function() {
            var first = { id: 1, appName: "GitLab", desktopEntry: "firefox", appIcon: "firefox", summary: "Merge request", body: "Review needed", image: "file:///tmp/avatar.png", urgency: 1 }
            var second = { id: 2, appName: "Telegram", summary: "Message", body: "Hello", urgency: 0 }
            Test.deepSame(Dnd.visibleNotifications([first, second], { "1": true }).map(function(x) { return x.id; }), [2], "only suppressed IDs disappear from the visible model")
            var saved = Dnd.snapshot(first, 12345)
            Test.same(saved.id, "1", "snapshot normalizes stable ID to string")
            Test.same(saved.receivedAt, 12345, "snapshot retains supplied receipt time")
            Test.same(saved.summary, "Merge request", "snapshot retains bounded summary")
            var large = Dnd.snapshot({ id: 3, appName: "A".repeat(400), summary: "S".repeat(900), body: "B".repeat(10000), image: "data:image/png;base64," + "x".repeat(10000) }, 1)
            Test.same(large.appName.length, 256, "sender label is bounded")
            Test.same(large.summary.length, 512, "summary is bounded")
            Test.same(large.body.length, 8192, "body is bounded")
            Test.same(large.image, "", "inline data image is not copied into history snapshot")
            Test.same(Dnd.trackedIdSet({ 0: first, 1: second, length: 2 })["1"], true, "QML array-like tracked values are supported")
            Test.deepSame(Object.keys(Dnd.pruneSuppressedIds({ "1": true, "3": true }, [first, second])), ["1"], "suppression cache removes untracked IDs")
            Test.same(Dnd.dueRecords([{ id: "a", expiresAt: 100 }, { id: "b", expiresAt: 0 }], 100).length, 1, "expired suppression record is due at its boundary")
            Test.same(persistence.text().indexOf("notificationsSeenSenders") < 0, true, "observed sender catalog remains out of disk persistence")
        })

        // test_notifications_dnd_catalog_summary.sh
        Test.runCase("DND summary distinguishes independent canonical rules and unresolved aliases", function() {
            var senders = [
                { id: "org.mozilla.firefox", desktopEntry: "org.mozilla.firefox", appName: "Firefox", name: "Firefox", notificationSender: true },
                { id: "org.telegram.desktop", desktopEntry: "org.telegram.desktop", appName: "Telegram", name: "Telegram", notificationSender: true },
                { id: "org.example.mail-a", desktopEntry: "org.example.mail-a", appName: "Mail", name: "Mail A", notificationSender: true },
                { id: "org.example.mail-b", desktopEntry: "org.example.mail-b", appName: "Mail", name: "Mail B", notificationSender: true }
            ]
            var summary = Catalog.summarizeSenders(senders, ["org.mozilla.firefox", "Mail"], ["org.telegram.desktop", "Mail"], ["org.example.mail-a"])
            Test.same(summary.senderCount, 4, "observed sender identities are counted independently")
            Test.same(summary.senderWithRulesCount, 3, "three senders have a resolvable rule")
            Test.same(summary.historyIgnoredCount, 1, "history ignore follows canonical identity")
            Test.same(summary.senderWithoutRulesCount, 1, "unconfigured senders remain counted")
            Test.same(summary.ignoreDndCount, 1, "allow-while-DND count is canonical")
            Test.same(summary.disabledOutsideDndCount, 1, "block-while-DND-off count is canonical")
            Test.same(summary.savedOnlyCount, 1, "ambiguous old app-name rule remains separately manageable")
            Test.same(summary.unresolvedCount, 1, "ambiguous rule is marked unresolved")
            Test.same(summary.managedEntryCount, 5, "summary includes configured-only rules")
            Test.same(dndSettings.text().indexOf("NotificationAppCatalog.summarizeSenders(") >= 0, true, "settings bind summary to full source catalog")
        })

        // test_notifications_dnd_exceptions.sh
        Test.runCase("DND rules normalize tokens and avoid ambiguous name aliases", function() {
            var allowed = " org.telegram.desktop ; Firefox; firefox, Slack "
            Test.deepSame(Dnd.allowedAppTokens(allowed), ["org.telegram.desktop", "firefox", "slack"], "rule tokens trim and deduplicate")
            Test.same(Dnd.isAllowed({ desktopEntry: "org.telegram.desktop", appName: "Telegram" }, allowed), true, "desktop ID matches exactly")
            Test.same(Dnd.isAllowed({ desktopEntry: "", appName: "FIREFOX" }, allowed), true, "name fallback is case-insensitive")
            Test.same(Dnd.isAllowed({ desktopEntry: "org.telegram.desktop.beta", appName: "Telegram Beta" }, allowed), false, "similar IDs do not partially match")
            Test.same(Dnd.shouldSuppress({ desktopEntry: "discord" }, true, allowed, ""), true, "unlisted sender is suppressed during DND")
            Test.same(Dnd.shouldSuppress({ desktopEntry: "firefox" }, true, allowed, ""), false, "allowlisted sender bypasses DND")
            Test.same(Dnd.shouldSuppress({ desktopEntry: "discord" }, false, "", "discord"), true, "blocked sender is suppressed outside DND")
            var sameName = [
                { id: "org.example.mail-a", desktopEntry: "org.example.mail-a", appName: "Mail" },
                { id: "org.example.mail-b", desktopEntry: "org.example.mail-b", appName: "Mail" }
            ]
            Test.same(Dnd.isAllowed({ desktopEntry: "org.example.mail-a", appName: "Mail" }, "Mail", sameName), false, "ambiguous app-name legacy rule cannot select either sender")
            Test.same(Dnd.isAllowed({ desktopEntry: "org.example.mail-a", appName: "Mail" }, "org.example.mail-a", sameName), true, "canonical ID selects only the exact sender")
            Test.same(Dnd.isHistoryIgnored({ desktopEntry: "org.example.mail-a", appName: "Mail" }, "Mail", sameName), false, "history exclusion uses the same ambiguity guard")
        })

        // test_notifications_dnd_remove_app.sh
        Test.runCase("removing an observed sender removes only its identity and safe rules", function() {
            var firefox = { id: "org.mozilla.firefox", name: "Firefox", desktopEntry: "org.mozilla.firefox", appName: "Firefox" }
            var telegram = { id: "org.telegram.desktop", name: "Telegram", desktopEntry: "org.telegram.desktop", appName: "Telegram" }
            var remaining = Catalog.removeSenderById([firefox, telegram], "org.mozilla.firefox")
            Test.deepSame(remaining.map(function(item) { return item.id; }), ["org.telegram.desktop"], "only the requested sender is removed")
            Test.same(Catalog.removeSenderById([firefox, telegram], "missing").length, 2, "missing sender is a no-op")
            var mailA = { id: "org.example.mail-a", desktopEntry: "org.example.mail-a", appName: "Mail", name: "Mail A" }
            var mailB = { id: "org.example.mail-b", desktopEntry: "org.example.mail-b", appName: "Mail", name: "Mail B" }
            Test.deepSame(Catalog.removableRuleIds(mailA, Catalog.removeSenderById([mailA, mailB], mailA.id)), ["org.example.mail-a"], "ambiguous alias is not removed with another sender")
            Test.deepSame(Catalog.removableRuleIds(telegram, [firefox]), ["org.telegram.desktop", "Telegram"], "unambiguous sender exposes desktop ID and unique app-name aliases")
            Test.same(dndSettings.text().indexOf("NotificationAppCatalog.removableRuleIds") >= 0, true, "UI resolves removable rule aliases through catalog helper")
        })

        // test_notifications_dnd_search.sh
        Test.runCase("DND sender search shares Launcher result ranking and selectors", function() {
            var entries = [
                { id: "org.mozilla.firefox.desktop", name: "Firefox", genericName: "Web Browser", comment: "Browse the web", keywords: ["Internet", "Browser"], categories: ["Network", "WebBrowser"], runInTerminal: false },
                { id: "org.telegram.desktop", name: "Telegram", genericName: "Messenger", comment: "Chat with friends", keywords: ["Chat"], categories: ["Network"], runInTerminal: false },
                { id: "org.example.terminal", name: "Alacritty", genericName: "Terminal", comment: "GPU terminal emulator", keywords: ["Shell", "Console"], categories: ["System", "TerminalEmulator"], runInTerminal: true }
            ]
            function ids(rows) { return rows.map(function(row) { return row.id }) }
            Test.deepSame(ids(AppSearch.buildRows(entries, [], [], "", 40, true, [])), [], "empty search hides unconfigured installed apps")
            Test.deepSame(ids(AppSearch.buildRows(entries, ["org.telegram.desktop"], ["org.example.terminal"], "", 40, true, [])), ["org.example.terminal", "org.telegram.desktop"], "empty search shows only configured rows")
            Test.deepSame(ids(AppSearch.buildRows(entries, [], [], "firefox", 40, true, [])), ["org.mozilla.firefox.desktop"], "app-name search returns matching observed sender")
            Test.deepSame(ids(AppSearch.buildRows(entries, [], [], "@i org.example.terminal", 40, true, [])), ["org.example.terminal"], "@i selector searches desktop IDs")
            Test.deepSame(ids(AppSearch.buildRows(entries, [], [], "@t alacritty", 40, true, [])), ["org.example.terminal"], "@t selector searches terminal apps")
            Test.same(AppSearch.buildRows(entries, [], [], "@c", 40, true, []).every(function(row) { return row.kind === "category"; }), true, "bare @c opens the category browser")
            Test.same(dndSettings.text().indexOf("Config.notificationsSeenSenders || []") >= 0, true, "search catalog contains only observed senders")
        })

        // test_notifications_sender_catalog.sh
        Test.runCase("sender catalog deduplicates stable desktop IDs and promotes name-only senders", function() {
            var lookup = function(id) { return fakeDesktopEntry(id) }
            var senders = Catalog.upsertSender([], { desktopEntry: "org.example.mail-a", appName: "Mail" }, lookup)
            senders = Catalog.upsertSender(senders, { desktopEntry: "org.example.mail-b", appName: "Mail" }, lookup)
            Test.same(senders.length, 2, "distinct desktop IDs stay distinct despite shared app name")
            Test.same(Catalog.matchesAnyRule(senders[0], ["Mail"], senders), false, "ambiguous shared name is not a rule alias")
            Test.deepSame(Catalog.canonicalRuleIds(senders[0]), ["org.example.mail-a"], "canonical rule ID uses desktop entry")
            var promoted = Catalog.upsertSender([], { desktopEntry: "", appName: "Promoted App" }, lookup)
            promoted = Catalog.upsertSender(promoted, { desktopEntry: "org.example.promoted", appName: "Promoted App" }, lookup)
            Test.same(promoted.length, 1, "name-only sender is promoted instead of duplicated")
            Test.same(promoted[0].id, "org.example.promoted", "desktop ID replaces weaker name-only identity")
            Test.same(Catalog.matchesAnyRule(promoted[0], ["Promoted App"]), true, "historical app-name alias remains compatible")
        })

        // test_notifications_sender_identity_audit.sh
        Test.runCase("sender identity audit preserves rename aliases without merging collisions", function() {
            var lookup = function(id) { return fakeDesktopEntry(id) }
            var senders = Catalog.upsertSender([], { desktopEntry: "org.example.mail-a", appName: "Mail" }, lookup)
            senders = Catalog.upsertSender(senders, { desktopEntry: "org.example.mail-b", appName: "Mail" }, lookup)
            Test.same(Catalog.isAmbiguousAppName("Mail", senders), true, "shared app name is identified as ambiguous")
            Test.same(Catalog.matchesAnyRule(senders[0], ["Mail"], senders), false, "shared alias cannot enable either app")
            Test.same(Catalog.matchesAnyRule(senders[0], ["org.example.mail-a"], senders), true, "canonical desktop entry remains usable")
            var renamed = Catalog.upsertSender([], { desktopEntry: "org.example.renamed", appName: "Old Name" }, lookup)
            renamed = Catalog.upsertSender(renamed, { desktopEntry: "org.example.renamed", appName: "New Name" }, lookup)
            Test.same(renamed.length, 1, "stable desktop identity is not duplicated by rename")
            Test.same(Dnd.isAllowed({ desktopEntry: "org.example.renamed", appName: "New Name" }, "Old Name", renamed), true, "historical alias remains valid after rename")
            Test.deepSame(Catalog.migrateUniqueLegacyRules(renamed, ["Old Name"]), ["org.example.renamed"], "unique legacy rule migrates to canonical ID")
        })

        Test.finish("notifications-dnd-filtering", 7)
    }
}
