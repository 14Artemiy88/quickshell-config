import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as SettingsPageRegistry
import "../../../js/settings/SettingsNavigationVisualState.js" as SettingsNavigationVisualState
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: navigationSource; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigation.qml"); blockLoading: true; printErrors: false }
    FileView { id: folderSource; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsNavigationFolder.qml"); blockLoading: true; printErrors: false }
    FileView { id: tabBaseSource; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsTabBase.qml"); blockLoading: true; printErrors: false }
    FileView { id: pageHostSource; path: Qt.resolvedUrl("../../../components/settings/SettingsPageHost.qml"); blockLoading: true; printErrors: false }
    FileView { id: widgetSource; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: controllerSource; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("navigation row models keep stable IDs, default labels and group IDs", function() {
            var items = SettingsPageRegistry.navigationItemsForOrder(["themes", "cpuRam", "dashboard", "missing", "launcher"],
                { themes: "Custom themes", cpuRam: "", launcher: "  Custom launcher  " })
            Test.same(items.length, 4, "unknown page is omitted from row model")
            Test.deepSame(items.map(function(item) { return item.id; }), ["themes", "cpuRam", "dashboard", "launcher"],
                          "row order follows the configured page order")
            Test.same(items[0].label, "Custom themes", "custom label overrides default")
            Test.same(items[1].label, "CPU/RAM", "empty custom label falls back to canonical label")
            Test.same(items[2].groupId, "dashboard", "row model keeps singleton group ID")
            Test.same(items[3].label, "Custom launcher", "custom label is trimmed")
        })

        Test.runCase("user-defined group order and cross-folder page membership drive sidebar models", function() {
            var order = SettingsPageRegistry.defaultNavigationOrder()
            order.groupOrder = ["general", "launcher", "appearance", "dashboard", "notifications", "modules"]
            order.pagesByGroup.modules = ["time", "modules", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "osd", "calendar"]
            order.pagesByGroup.appearance = ["themes", "interface", "settingsWindow"]
            order.pagesByGroup.launcher = ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"]
            var groups = SettingsPageRegistry.navigationGroupsForOrder(order, {})
            Test.deepSame(groups.map(function(group) { return group.id; }), order.groupOrder, "sidebar group order follows the saved frame order")
            Test.same(SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, "time"), "modules", "current membership resolves by saved order")
            order.pagesByGroup.appearance.unshift("time")
            order.pagesByGroup.modules = order.pagesByGroup.modules.filter(function(id) { return id !== "time" })
            Test.same(SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, "time"), "appearance", "cross-folder move updates authoritative group lookup")
            var moved = SettingsPageRegistry.navigationGroupsForOrder(order, {})
            Test.same(moved[2].items[0].id, "time", "sidebar page model reflects the moved item")
        })

        Test.runCase("multi-page folders and singleton pages have different selected states", function() {
            var multi = { id: "modules", items: [{ id: "time" }, { id: "weather" }] }
            var singleton = { id: "dashboard", items: [{ id: "dashboard" }] }
            Test.same(SettingsNavigationVisualState.groupContainsCurrentPage(multi, "weather"), true, "multi-page group contains selected page")
            Test.same(SettingsNavigationVisualState.isStandalonePageSelected(multi, "weather"), false, "folder header is not a selected page")
            Test.same(SettingsNavigationVisualState.isStandalonePageSelected(singleton, "dashboard"), true, "singleton page owns its selected state")
            Test.same(SettingsNavigationVisualState.isStandalonePageSelected(singleton, "general"), false, "unrelated singleton stays inactive")
            Test.same(SettingsNavigationVisualState.groupContainsCurrentPage(null, "weather"), false, "missing group is safe")
            Test.same(SettingsNavigationVisualState.groupContainsCurrentPage({ id: "empty", items: [] }, "weather"), false, "empty group contains no page")
        })

        Test.runCase("collapsed page hints appear only for a current page inside its collapsed group", function() {
            var modules = { id: "modules", items: [{ id: "time" }, { id: "weather" }] }
            var launcher = { id: "launcher", items: [{ id: "launcher" }, { id: "launcherSearch" }] }
            Test.same(SettingsNavigationVisualState.shouldShowCollapsedPageHint(modules, true, "weather"), true,
                      "collapsed folder tells which current page is inside")
            Test.same(SettingsNavigationVisualState.shouldShowCollapsedPageHint(modules, false, "weather"), false,
                      "expanded folder does not show collapsed hint")
            Test.same(SettingsNavigationVisualState.shouldShowCollapsedPageHint(launcher, true, "dashboard"), false,
                      "unrelated current page does not leak into hint")
            Test.same(SettingsNavigationVisualState.shouldShowCollapsedPageHint(modules, 1, "weather"), false,
                      "collapsed state must be a boolean true")
        })

        Test.runCase("collapsed group schema preserves booleans and sidebar primitives share selection wiring", function() {
            var current = { appearance: true, modules: false, launcher: true, notifications: false }
            Test.deepSame(SettingsSchema.normalizeSettingsNavigationCollapsedGroups({}, current), current,
                          "missing values preserve current UI preference")
            Test.deepSame(SettingsSchema.normalizeSettingsNavigationCollapsedGroups({ modules: true, stale: true }, current),
                          { appearance: true, modules: true, launcher: true, notifications: false },
                          "known booleans override current values and unknown IDs disappear")
            Test.deepSame(SettingsSchema.normalizeSettingsNavigationCollapsedGroups({ appearance: "yes", modules: 1 }, {}),
                          { appearance: false, modules: false, launcher: false, notifications: false },
                          "malformed values default to expanded")
            Test.check(navigationSource.text().indexOf("SettingsSubTab {") >= 0, "sidebar pages use the shared tab primitive")
            Test.check(navigationSource.text().indexOf("SettingsNavigationFolder {") >= 0, "multi-page groups use folder primitive")
            Test.check(navigationSource.text().indexOf("selected: root.host.isSettingsTabSelected") >= 0, "page rows use canonical selected state")
            Test.check(folderSource.text().indexOf("root.toggleRequested()") >= 0, "folder header routes expansion through its signal")
            Test.check(tabBaseSource.text().indexOf("persistentSelectionActive") >= 0, "shared tab primitive keeps persistent selection")
            Test.check(pageHostSource.text().indexOf("persistentSelectionHighlight: true") >= 0, "horizontal subtabs retain selected styling")
            Test.check(widgetSource.text().indexOf("settingsNavigationCollapsedGroups") >= 0, "SettingsWidget owns persisted collapse state")
            Test.check(controllerSource.text().indexOf("SettingsPageRegistry.navigationItemsForOrder") >= 0, "controller binds canonical row builder")
            Test.check(configSource.text().indexOf("settingsNavigationCollapsedGroups") >= 0, "collapse preference has a Config property")
        })

        Test.finish("settings-navigation-models", 5)
    }
}
