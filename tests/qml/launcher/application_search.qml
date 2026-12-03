import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/launcher/LauncherAppSearch.js" as LauncherAppSearch
import "../../../js/notifications/NotificationAppSearch.js" as NotificationAppSearch
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: appModelSource; path: Qt.resolvedUrl("../../../components/launcher/models/AppModel.qml"); blockLoading: true; printErrors: false }
    FileView { id: dndSectionSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsDndSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_application_search_shared.sh.
        Test.runCase("Launcher and DND share application search ranking", function() {
            var entries = [
                { id: "org.mozilla.firefox.desktop", name: "Firefox", genericName: "Web Browser", comment: "Browse the web", keywords: ["Internet", "Browser"], categories: ["Network", "WebBrowser"], runInTerminal: false },
                { id: "org.telegram.desktop", name: "Telegram", genericName: "Messenger", comment: "Chat with friends", keywords: ["Chat"], categories: ["Network"], runInTerminal: false },
                { id: "org.kde.dolphin", name: "Dolphin", genericName: "File Manager", comment: "Manage files and folders", keywords: ["Files", "Folders"], categories: ["System", "FileManager"], runInTerminal: false },
                { id: "com.transmissionbt.Transmission", name: "Transmission", genericName: "BitTorrent Client", comment: "Download and share files over BitTorrent", keywords: ["torrent", "download"], categories: ["Network", "FileTransfer"], runInTerminal: false },
                { id: "org.example.btop", name: "btop", genericName: "Resource Monitor", comment: "System resource monitor", keywords: ["monitor", "system"], categories: ["System", "Monitor"], runInTerminal: true }
            ]
            var qmlListLike = { length: entries.length, 0: entries[0], 1: entries[1], 2: entries[2], 3: entries[3], 4: entries[4] }
            Test.same(LauncherAppSearch.valuesOf(entries).length, 5, "native JS array is accepted")
            Test.same(LauncherAppSearch.valuesOf(qmlListLike).length, 5, "QML list-like catalog is converted")
            Test.same(LauncherAppSearch.searchValue({ length: 2, 0: "Files", 1: "Folders" }), "Files Folders", "list-like metadata remains searchable")
            Test.check(LauncherAppSearch.fuzzyScore("Firefox", "ff", true) >= 0, "fuzzy mode supports subsequence matching")
            Test.same(LauncherAppSearch.fuzzyScore("Firefox", "ff", false), -1, "strict mode disables subsequence matching")
            Test.check(LauncherAppSearch.fuzzyScore("Firefox", "ащч", true) >= 0, "keyboard-layout correction remains available")
            Test.check(LauncherAppSearch.scoreApplication(entries[0], "@i org.mozilla", true) >= 0, "special metadata selector finds application ID")
            Test.same(LauncherAppSearch.scoreApplication(entries[0], "@c", true), -1, "bare selector has no application result")
            var observed = [entries[0], entries[3]]
            var emptyRows = NotificationAppSearch.buildRows(observed, [], [], "", 40, true, [])
            Test.same(emptyRows.length, 0, "empty DND search does not enumerate observed senders")
            var configured = NotificationAppSearch.buildRows(observed, ["org.telegram.desktop"], ["org.kde.dolphin"], "", 40, true, [])
            Test.deepSame(configured.map(function(row) { return row.id }).sort(), ["org.kde.dolphin", "org.telegram.desktop"],
                          "empty DND search only exposes existing configured rules")
            var searched = NotificationAppSearch.buildRows(observed, [], [], "fire", 40, true, [])
            Test.deepSame(searched.map(function(row) { return row.id }), ["org.mozilla.firefox.desktop"],
                          "DND short query excludes unrelated metadata-only matches")
            var installedButUnobserved = NotificationAppSearch.buildRows(observed, [], [], "btop", 40, true, [])
            Test.same(installedButUnobserved.length, 0, "DND does not expose an installed app before it sent a notification")
            Test.check(appModelSource.text().indexOf("LauncherAppSearch.buildApplicationEntries(") >= 0,
                       "Launcher AppModel uses canonical result builder")
            var section = dndSectionSource.text()
            Test.check(section.indexOf("NotificationAppSearch.buildRows(") >= 0, "DND section uses shared notification search adapter")
            Test.check(section.indexOf("Config.notificationsSeenSenders || []") >= 0, "DND catalog is based on observed senders")
            Test.check(section.indexOf("DesktopEntries.applications.values") < 0, "DND does not enumerate every installed application")
        })

        Test.finish("launcher-application-search", 1)
    }
}
