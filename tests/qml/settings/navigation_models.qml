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
    FileView { id: windowSectionSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }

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
            var normalizedGroups = ["general", "launcher", "bar", "appearance", "dashboard", "notifications", "modules"]
            Test.deepSame(groups.map(function(group) { return group.id; }), normalizedGroups,
                          "legacy frame order restores the Bar folder beside Launcher without disturbing saved groups")
            Test.same(SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, "time"), "modules", "current membership resolves by saved order")
            order.pagesByGroup.appearance.unshift("time")
            order.pagesByGroup.modules = order.pagesByGroup.modules.filter(function(id) { return id !== "time" })
            Test.same(SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, "time"), "appearance", "cross-folder move updates authoritative group lookup")
            var moved = SettingsPageRegistry.navigationGroupsForOrder(order, {})
            Test.same(moved[3].items[0].id, "time", "sidebar page model reflects the moved item after the restored Bar folder")
        })

        Test.runCase("pages can leave folders and rejoin a folder without changing their route IDs", function() {
            var order = SettingsPageRegistry.defaultNavigationOrder()
            order.pagesByGroup.dashboard = ["dashboard", "powerWindow"]
            order.pagesByGroup.general = ["general", "hotkeys"]
            order.standalonePages = ["powerWindow"]
            order.pagesByGroup.dashboard = ["dashboard"]
            var standalone = SettingsPageRegistry.normalizeNavigationOrder(order)
            Test.deepSame(standalone.standalonePages, ["powerWindow"], "the extracted page is stored as standalone")
            Test.same(SettingsPageRegistry.navigationGroupIdForTabIdInOrder(standalone, "powerWindow"),
                      "standalone:powerWindow", "standalone page receives a stable synthetic placement ID")
            var groups = SettingsPageRegistry.navigationGroupsForOrder(standalone, { powerWindow: "Power actions" })
            var separate = groups.filter(function(group) { return group.standalone && group.items[0].id === "powerWindow" })
            Test.same(separate.length, 1, "standalone page is rendered as its own top-level tab")
            Test.same(separate[0].items[0].label, "Power actions", "custom page labels survive extraction")
            standalone.pagesByGroup.dashboard.push("powerWindow")
            standalone.standalonePages = []
            var regrouped = SettingsPageRegistry.normalizeNavigationOrder(standalone)
            Test.same(SettingsPageRegistry.navigationGroupIdForTabIdInOrder(regrouped, "powerWindow"), "dashboard",
                      "dragging a standalone page into a folder restores folder membership")
            Test.same(regrouped.standalonePages.length, 0, "folder membership removes stale standalone state")
            var duplicate = SettingsPageRegistry.normalizeNavigationOrder({
                pagesByGroup: { dashboard: ["dashboard", "powerWindow"] }, standalonePages: ["powerWindow"]
            })
            Test.same(duplicate.standalonePages.length, 0, "folder membership wins over a stale duplicate standalone entry")
        })

        Test.runCase("standalone pages can be reordered and receive pages from folders", function() {
            var source = SettingsPageRegistry.defaultNavigationOrder()
            source.pagesByGroup.general = source.pagesByGroup.general.filter(function(id) { return id !== "powerWindow" })
            source.pagesByGroup.modules = source.pagesByGroup.modules.filter(function(id) { return id !== "weather" })
            source.pagesByGroup.appearance = source.pagesByGroup.appearance.filter(function(id) { return id !== "themes" })
            source.standalonePages = ["powerWindow", "weather", "themes"]

            var movedBefore = SettingsPageRegistry.movePageToStandaloneRelativeTo(
                source, "themes", "powerWindow", false)
            Test.deepSame(movedBefore.standalonePages, ["themes", "powerWindow", "weather"],
                          "dragging a standalone tab above another updates the top-level order")

            var movedAfter = SettingsPageRegistry.movePageToStandaloneRelativeTo(
                movedBefore, "powerWindow", "weather", true)
            Test.deepSame(movedAfter.standalonePages, ["themes", "weather", "powerWindow"],
                          "dragging a standalone tab below another updates the top-level order")

            var folderSource = SettingsPageRegistry.defaultNavigationOrder()
            folderSource.pagesByGroup.general = folderSource.pagesByGroup.general.filter(function(id) { return id !== "powerWindow" })
            folderSource.standalonePages = ["powerWindow"]
            var folderPageMoved = SettingsPageRegistry.movePageToStandaloneRelativeTo(
                folderSource, "weather", "powerWindow", true)
            Test.deepSame(folderPageMoved.standalonePages, ["powerWindow", "weather"],
                          "a page dragged onto a standalone tab joins the top-level sequence")
            Test.same(SettingsPageRegistry.navigationGroupIdForTabIdInOrder(folderPageMoved, "weather"),
                      "standalone:weather", "folder membership is removed when the page becomes standalone")
            Test.same(SettingsPageRegistry.movePageToStandaloneRelativeTo(
                folderPageMoved, "weather", "weather", false), null,
                "dropping a page on itself is rejected as a no-op")
        })

        Test.runCase("active tab appearance is split between sidebar and horizontal subtabs", function() {
            var fullDefault = SettingsSchema.normalizeProfile({}, false)
            Test.same(fullDefault.settingsSidebarActiveTabStyle, "border_text", "older full profiles default the sidebar to frame and text")
            Test.same(fullDefault.settingsSubTabActiveTabStyle, "border_text", "older full profiles default horizontal subtabs to frame and text")
            Test.same(fullDefault.settingsActiveTabColor, "", "empty active color inherits the theme accent")
            Test.same(Object.prototype.hasOwnProperty.call(fullDefault, "settingsActiveTabBackgroundOpacity"), false,
                      "full profiles no longer retain a separate opacity property")
            var sparseDefault = SettingsSchema.normalizeProfile({}, true)
            Test.same(Object.prototype.hasOwnProperty.call(sparseDefault, "settingsSidebarActiveTabStyle"), false,
                      "sparse overlays inherit sidebar appearance")
            Test.same(Object.prototype.hasOwnProperty.call(sparseDefault, "settingsSubTabActiveTabStyle"), false,
                      "sparse overlays inherit horizontal subtab appearance")
            Test.same(Object.prototype.hasOwnProperty.call(sparseDefault, "settingsActiveTabColor"), false,
                      "sparse overlays inherit active color")
            Test.same(Object.prototype.hasOwnProperty.call(sparseDefault, "settingsActiveTabBackgroundOpacity"), false,
                      "sparse overlays do not retain the removed opacity property")
            var migrated = SettingsSchema.normalizeProfile({ settingsActiveTabStyle: "text" }, false)
            Test.same(migrated.settingsSidebarActiveTabStyle, "text", "legacy style is preserved on sidebar tabs")
            Test.same(migrated.settingsSubTabActiveTabStyle, "border_text", "horizontal subtabs receive a separate safe default")
            Test.same(Object.prototype.hasOwnProperty.call(migrated, "settingsActiveTabStyle"), false,
                      "legacy combined style is removed after migration")
            Test.same(SettingsSchema.normalizeProfile({ settingsSidebarActiveTabStyle: "border" }, true).settingsSidebarActiveTabStyle,
                      "border", "frame-only style survives sparse normalization")
            Test.same(SettingsSchema.normalizeProfile({ settingsSubTabActiveTabStyle: "text" }, false).settingsSubTabActiveTabStyle,
                      "text", "text-only horizontal style survives full normalization")
            Test.same(SettingsSchema.normalizeProfile({ settingsActiveTabColor: "#aabbcc" }, true).settingsActiveTabColor,
                      "#aabbcc", "custom RGB active color survives sparse normalization")
            Test.same(SettingsSchema.normalizeProfile({ settingsActiveTabColor: "#80aabbcc" }, true).settingsActiveTabColor,
                      "#80aabbcc", "custom AARRGGBB active color survives sparse normalization")
            Test.same(SettingsSchema.normalizeProfile({ settingsActiveTabColor: "#aabbcc", settingsActiveTabBackgroundOpacity: 18 }, true).settingsActiveTabColor,
                      "#2EAABBCC", "legacy 18 percent opacity migrates into the AARRGGBB alpha byte")
            Test.same(SettingsSchema.normalizeProfile({ settingsActiveTabColor: "#aabbcc", settingsActiveTabBackgroundOpacity: 50 }, false).settingsActiveTabColor,
                      "#80AABBCC", "legacy custom opacity migrates to the matching alpha byte")
            Test.same(SettingsSchema.normalizeProfile({ settingsActiveTabBackgroundOpacity: 50, colors: { accent: "#123456" } }, false).settingsActiveTabColor,
                      "#80123456", "legacy theme-following custom opacity migrates to one ARGB override while preserving its visible color")
            Test.same(SettingsSchema.normalizeProfile({ settingsActiveTabColor: "bad" }, false).settingsActiveTabColor,
                      "", "invalid active colors fall back to theme accent")
            Test.same(Object.prototype.hasOwnProperty.call(SettingsSchema.normalizeProfile({ settingsActiveTabColor: "#aabbcc", settingsActiveTabBackgroundOpacity: 140 }, true), "settingsActiveTabBackgroundOpacity"),
                      false, "legacy opacity is discarded after alpha migration")
            var tabSource = tabBaseSource.text()
            Test.check(tabSource.indexOf('root.persistentSelectionKind === "sidebar"') >= 0, "tab primitive distinguishes navigation levels")
            Test.check(tabSource.indexOf('persistentSelectionStyle === "border_text"') >= 0, "frame and text style is rendered")
            Test.check(tabSource.indexOf('persistentSelectionStyle === "border"') >= 0, "frame-only style is rendered")
            Test.check(tabSource.indexOf('persistentSelectionStyle === "text"') >= 0, "text-only style is rendered")
            Test.check(tabSource.indexOf('persistentSelectionColor') >= 0, "active color is independent from the theme palette")
            Test.check(tabSource.indexOf('persistentSelectionBackgroundColor') >= 0, "background uses the alpha channel embedded in the selected color")
            Test.check(tabSource.indexOf('0.18') >= 0, "theme-following background preserves the familiar default alpha")
            Test.check(windowSectionSource.text().indexOf('label: "Активная вкладка слева"') >= 0,
                       "sidebar appearance has its own selector")
            Test.check(windowSectionSource.text().indexOf('label: "Активная подвкладка сверху"') >= 0,
                       "horizontal subtab appearance has its own selector")
            Test.check(windowSectionSource.text().indexOf('allowAlpha: true') >= 0,
                       "active color editor accepts AARRGGBB alpha values")
            Test.check(windowSectionSource.text().indexOf('#AARRGGBB') >= 0,
                       "active color editor documents alpha-channel format")
            Test.check(windowSectionSource.text().indexOf('width: 167') >= 0,
                       "theme accent button is adjacent to the compact color editor")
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
            var current = { appearance: true, modules: false, dashboard: true, launcher: true, bar: false, notifications: false, general: true }
            Test.deepSame(SettingsSchema.normalizeSettingsNavigationCollapsedGroups({}, current), current,
                          "missing values preserve current UI preference")
            Test.deepSame(SettingsSchema.normalizeSettingsNavigationCollapsedGroups({ modules: true, stale: true }, current),
                          { appearance: true, modules: true, dashboard: true, launcher: true, bar: false, notifications: false, general: true },
                          "known booleans override current values, missing Bar state is preserved, and unknown IDs disappear")
            Test.deepSame(SettingsSchema.normalizeSettingsNavigationCollapsedGroups({ bar: true }, current),
                          { appearance: true, modules: false, dashboard: true, launcher: true, bar: true, notifications: false, general: true },
                          "the standalone Bar group's collapsed state is persisted")
            Test.same(SettingsSchema.normalizeSettingsNavigationCollapsedGroups({ dashboard: true }, {}).dashboard, true,
                      "Dashboard collapse state is accepted instead of being discarded")
            Test.deepSame(SettingsSchema.normalizeSettingsNavigationCollapsedGroups({ appearance: "yes", modules: 1 }, {}),
                          { appearance: false, modules: false, dashboard: false, launcher: false, bar: false, notifications: false, general: false },
                          "malformed values default to expanded")
            Test.check(navigationSource.text().indexOf("SettingsSubTab {") >= 0, "sidebar pages use the shared tab primitive")
            Test.check(navigationSource.text().indexOf("SettingsNavigationFolder {") >= 0, "multi-page groups use folder primitive")
            Test.check(navigationSource.text().indexOf("selected: root.host.isSettingsTabSelected") >= 0, "page rows use canonical selected state")
            Test.check(folderSource.text().indexOf("root.toggleRequested()") >= 0, "folder header routes expansion through its signal")
            Test.check(folderSource.text().indexOf("visible: true") >= 0, "folder outline remains visible while collapsed")
            Test.check(folderSource.text().indexOf("rotation: root.collapsed ? 0 : 180") >= 0, "folder arrow rotates a stable glyph instead of swapping glyphs")
            Test.check(tabBaseSource.text().indexOf("persistentSelectionActive") >= 0, "shared tab primitive keeps persistent selection")
            Test.check(pageHostSource.text().indexOf("persistentSelectionHighlight: true") >= 0, "horizontal subtabs retain selected styling")
            Test.check(widgetSource.text().indexOf("settingsNavigationCollapsedGroups") >= 0, "SettingsWidget owns persisted collapse state")
            Test.check(controllerSource.text().indexOf("SettingsPageRegistry.navigationItemsForOrder") >= 0, "controller binds canonical row builder")
            Test.check(configSource.text().indexOf("settingsNavigationCollapsedGroups") >= 0, "collapse preference has a Config property")
        })

        Test.finish("settings-navigation-models", 8)
    }
}
