import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as Registry
import "../../../js/settings/SettingsApplyCore.js" as ApplyCore
import "../../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../../../js/hotkeys/HotkeyRegistry.js" as Hotkeys
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: hotkeysSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsHotkeysSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: pageHost; path: Qt.resolvedUrl("../../../components/settings/SettingsPageHost.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: timerSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsTimersSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: notificationsSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsWindowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsPlayerSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerPage; path: Qt.resolvedUrl("../../../components/settings/pages/SettingsPlayerPage.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerAnimationSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsPlayerAnimationSection.qml"); blockLoading: true; printErrors: false }

    function topLevelGroupCount(source) {
        var lines = source.split("\n")
        var count = 0
        for (var i = 0; i < lines.length; ++i)
            if (lines[i] === "    SettingsGroup {") count++
        return count
    }

    function countLiteral(source, needle) {
        var count = 0
        var offset = 0
        while (true) {
            var found = source.indexOf(needle, offset)
            if (found < 0) break
            count++
            offset = found + needle.length
        }
        return count
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("unified page metadata includes all registered groups, routes and subtabs", function() {
            var metadata = Registry.pageMetadataCatalog()
            var groups = Registry.navigationGroupDefinitions()
            var routes = Registry.otherPageDefinitions()
            var subtabCount = 0
            for (var i = 0; i < metadata.length; ++i) subtabCount += metadata[i].subTabs.length
            Test.same(groups.length, 6, "six navigation groups are registered")
            Test.same(metadata.length, 27, "all 27 pages appear in unified catalog")
            Test.same(routes.length, 25, "25 pages have route definitions")
            Test.same(subtabCount, 72, "72 subtabs are present")
            Test.same(Registry.pageMetadataForId("missing"), null, "unknown page has no metadata")
            Test.same(Registry.saveScopeForPageId("interface", 0), "general", "Interface retains General save scope")
            Test.same(Registry.saveScopeForPageId("themes", 0), "", "special Themes page remains unscoped")
        })

        Test.runCase("tab label normalization accepts only simple bounded strings", function() {
            var current = { launcher: "Лаунчер", weather: "Погода" }
            var labels = ApplyCore.normalizeSettingsTabLabels({ launcher: "  Свой ярлык  ", weather: { bad: true }, unknown: "Скрытый" }, current)
            Test.same(labels.launcher, "Свой ярлык", "valid label is trimmed")
            Test.same(labels.weather, "Погода", "malformed object does not leak into UI text")
            Test.same(labels.interface, "Интерфейс", "missing known value uses default label")
            Test.same(labels.unknown, undefined, "unknown page IDs are omitted")
            Test.same(ApplyCore.normalizeSettingsTabLabel("x".repeat(40), "Fallback").length, 32, "labels are bounded")
        })

        Test.runCase("hotkey frame groups cover every registered action exactly once", function() {
            var groups = [
                ["shell.toggleLauncher"],
                ["launcher.tab.1", "launcher.tab.2", "launcher.tab.3", "launcher.tab.4", "launcher.tab.5", "launcher.tab.6", "launcher.tab.7", "launcher.tab.8", "launcher.tab.9", "launcher.tab.0", "launcher.showApps"],
                ["launcher.emoji.toggleFavorite", "launcher.nix.openAddCommand"],
                ["shell.openSettings", "settings.close"],
                ["settings.search.next", "settings.search.previous", "settings.exitMoveMode"],
                ["shell.openDashboard"],
                ["dashboard.openNotificationHistory", "dashboard.backOrClose"],
                ["dashboard.toggleCardEditMode"],
                ["shell.toggleDnd"]
            ]
            var seen = []
            for (var g = 0; g < groups.length; ++g) {
                var actions = Hotkeys.actionsForIds(groups[g])
                Test.deepSame(actions.map(function(item) { return item.id }), groups[g], "frame action order is stable")
                for (var a = 0; a < groups[g].length; ++a) {
                    Test.check(seen.indexOf(groups[g][a]) < 0, "action appears in one frame only")
                    seen.push(groups[g][a])
                    Test.check(Hotkeys.actionById(groups[g][a]) !== null, "action exists in central registry")
                }
            }
            Test.same(seen.length, 24, "all 24 hotkey actions are assigned")
            Test.same(countLiteral(hotkeysSection.text(), "showFrame: true"), 9, "nine logical frames remain visible")
        })

        Test.runCase("hotkey subtabs and dirty-state selectors remain isolated", function() {
            Test.deepSame(Registry.subtabsForPageId("hotkeys"), ["Лаунчер", "Окно настроек", "Dashboard"], "three horizontal subtabs retain canonical order")
            var section = hotkeysSection.text()
            Test.same(countLiteral(section, "showFrame: true"), 9, "nine logical groups are framed")
            Test.check(section.indexOf("settingsSearchSubTabIndex: 0") >= 0, "Launcher actions point to first subtab")
            Test.check(section.indexOf("settingsSearchSubTabIndex: 1") >= 0, "Settings actions point to second subtab")
            Test.check(section.indexOf("settingsSearchSubTabIndex: 2") >= 0, "Dashboard actions point to third subtab")
            var launcherScope = SettingsSubTabScopes.changeSpec("hotkeys", 0).nested.hotkeyBindings
            var settingsScope = SettingsSubTabScopes.changeSpec("hotkeys", 1).nested.hotkeyBindings
            var dashboardScope = SettingsSubTabScopes.changeSpec("hotkeys", 2).nested.hotkeyBindings
            Test.check(launcherScope.indexOf("shell.toggleLauncher") >= 0
                       && launcherScope.indexOf("launcher.nix.openAddCommand") >= 0,
                       "Launcher hotkey dirty scope has its own first and last bindings")
            Test.check(settingsScope.indexOf("shell.openSettings") >= 0
                       && settingsScope.indexOf("settings.search.previous") >= 0,
                       "Settings hotkey dirty scope remains separate")
            Test.check(dashboardScope.indexOf("shell.openDashboard") >= 0
                       && dashboardScope.indexOf("shell.toggleDnd") >= 0,
                       "Dashboard hotkey dirty scope remains separate")
            Test.check(pageHost.text().indexOf("settingsSearchSubTabMatchCount") >= 0, "hotkey search counts route through subtab")
        })

        Test.runCase("settings section structure keeps stable routes and shared group frames", function() {
            var sectionFiles = [launcherSection, timerSection, notificationsSection, settingsWindowSection, playerSection]
            var expected = [19, 9, 11, 6, 7]
            for (var i = 0; i < sectionFiles.length; ++i) {
                var source = sectionFiles[i].text()
                Test.same(topLevelGroupCount(source), expected[i], "top-level group structure remains stable")
                Test.check(source.indexOf("showFrame: true") >= 0, "shared frame primitive remains in use")
            }
            Test.check(notificationsSection.text().indexOf("SettingsNotificationsDndSection {") >= 0, "DND/history composition remains extracted")
            Test.check(timerSection.text().indexOf("currentPageSubTabIndex === 5") >= 0, "timer options remain in final subtab")
            Test.check(playerPage.text().indexOf("SettingsPlayerAnimationSection {") >= 0, "Player page composes the dedicated animation section")
            Test.check(playerAnimationSection.text().indexOf("currentPageSubTabIndex === 7") >= 0, "Player animation remains in eighth subtab")
            Test.check(playerAnimationSection.text().indexOf("settingsSearchSubTabIndex: 7") >= 0, "Player animation search metadata targets the eighth subtab")
        })

        Test.finish("settings-hotkeys-metadata", 5)
    }
}
