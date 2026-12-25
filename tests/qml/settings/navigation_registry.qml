import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as SettingsPageRegistry
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        Test.runCase("canonical navigation group IDs, order and labels stay stable", function() {
            var groups = SettingsPageRegistry.navigationGroupDefinitions()
            Test.same(groups.length, 7, "seven top-level navigation entries are registered")
            Test.deepSame(groups.map(function(group) { return group.id; }),
                          ["appearance", "modules", "dashboard", "launcher", "bar", "notifications", "general"],
                          "group IDs and order are canonical")
            Test.deepSame(groups.map(function(group) { return group.label; }),
                          ["Внешний вид", "Модули", "Dashboard", "Лаунчер", "Bar", "Уведомления", "Общие"],
                          "group labels remain localized")
            Test.same(SettingsPageRegistry.navigationGroupForId("missing"), null, "unknown group has no definition")
            Test.same(SettingsPageRegistry.navigationGroupForId("notifications").label, "Уведомления", "group lookup returns its label")
        })

        Test.runCase("Bar is a single-row top-level page and old navigation keeps its custom order", function() {
            var current = SettingsPageRegistry.navigationGroupsForOrder(SettingsPageRegistry.defaultNavigationOrder(), {})
            var barGroup = current.filter(function(group) { return group.id === "bar" })[0]
            Test.check(!!barGroup, "the default sidebar contains Bar")
            Test.same(barGroup.items.length, 1, "Bar is a direct single-page navigation row, not a folder")
            Test.same(barGroup.items[0].id, "bar", "the direct row routes to the Bar settings page")
            Test.same(barGroup.items[0].label, "Bar", "the direct row uses the Bar label")

            var v2268Order = SettingsPageRegistry.normalizeNavigationOrder({
                groupOrder: ["general", "appearance", "modules", "dashboard", "launcher", "notifications"],
                pagesByGroup: {
                    general: ["general", "hotkeys", "powerWindow"],
                    appearance: ["themes", "interface", "settingsWindow"],
                    modules: ["modules", "time", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "calendar"],
                    dashboard: ["dashboard"],
                    launcher: ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"],
                    notifications: ["notifications", "notificationsDnd"]
                }
            })
            Test.deepSame(v2268Order.groupOrder,
                ["general", "appearance", "modules", "dashboard", "launcher", "bar", "notifications"],
                "v2268 custom order is preserved and the new Bar row is inserted after Launcher")
            Test.deepSame(v2268Order.pagesByGroup.bar, ["bar"],
                "old profiles automatically gain the Bar page in its own group")

            var movedBar = SettingsPageRegistry.normalizeNavigationOrder({
                groupOrder: ["appearance", "modules", "dashboard", "launcher", "notifications", "general"],
                pagesByGroup: {
                    appearance: ["themes", "interface", "settingsWindow"],
                    modules: ["modules", "bar", "time", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "calendar"],
                    dashboard: ["dashboard"],
                    launcher: ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"],
                    notifications: ["notifications", "notificationsDnd"],
                    general: ["general", "hotkeys", "powerWindow"]
                }
            })
            Test.check(movedBar.pagesByGroup.modules.indexOf("bar") >= 0,
                "a customized Bar page moved into another folder remains there")
            Test.same(movedBar.groupOrder.indexOf("bar"), -1,
                "migration does not recreate an empty Bar folder after a user move")

            var standaloneBar = SettingsPageRegistry.normalizeNavigationOrder({
                groupOrder: ["appearance", "modules", "dashboard", "launcher", "standalone:bar", "notifications", "general"],
                pagesByGroup: {},
                standalonePages: ["bar"]
            })
            Test.check(standaloneBar.groupOrder.indexOf("standalone:bar") >= 0,
                "a user-extracted Bar page retains its standalone top-level slot")
            Test.same(standaloneBar.groupOrder.indexOf("bar"), -1,
                "a standalone Bar page does not gain a duplicate default group")
        })

        Test.runCase("all 29 settings pages have unique IDs and valid canonical group membership", function() {
            var pages = SettingsPageRegistry.tabDefinitions()
            var groups = SettingsPageRegistry.navigationGroupDefinitions()
            var ids = pages.map(function(page) { return page.id })
            Test.same(pages.length, 29, "all registered settings pages are included")
            Test.same(ids.filter(function(id, index) { return ids.indexOf(id) === index }).length, 29, "stable page IDs are unique")
            for (var i = 0; i < pages.length; ++i) {
                Test.check(groups.some(function(group) { return group.id === pages[i].groupId }),
                           pages[i].id + " belongs to a registered navigation group")
                Test.same(SettingsPageRegistry.pageMetadataForId(pages[i].id).id, pages[i].id,
                          pages[i].id + " round-trips through page metadata")
            }
            Test.same(SettingsPageRegistry.pageMetadataForId("missing"), null, "unknown page metadata is rejected")
        })

        Test.runCase("page route metadata exposes the expected save scopes and subtabs", function() {
            Test.same(SettingsPageRegistry.otherPageDefinitions().length, 27, "27 pages use the shared page host")
            Test.same(SettingsPageRegistry.saveScopeForPageId("time", 0), "clock", "Clock page keeps clock save scope")
            Test.same(SettingsPageRegistry.saveScopeForPageId("launcherActions", 1), "launcher", "Launcher subtabs share Launcher save scope")
            Test.same(SettingsPageRegistry.saveScopeForPageId("notificationsDnd", 1), "notifications", "DND history uses Notifications save scope")
            Test.same(SettingsPageRegistry.saveScopeForPageId("general", 0), "", "General profile subtabs do not expose scoped save")
            Test.same(SettingsPageRegistry.saveScopeForPageId("modules", 0), "", "special Modules route has no shared page save scope")
            Test.same(SettingsPageRegistry.saveScopeForPageId("bar", 0), "bar", "Bar owns an independent page save scope")
            Test.same(SettingsPageRegistry.pageMetadataForId("bar").hasSharedPageRoute, true, "Bar uses the shared page host")
            Test.deepSame(SettingsPageRegistry.subtabsForPageId("modules"), ["Основные", "Порядок"],
                          "special Modules page exposes General and Order subtabs")
            Test.same(SettingsPageRegistry.pageMetadataForId("modules").hasSharedPageRoute, false,
                      "Modules keeps its dedicated page renderer while exposing subtab metadata")
            Test.same(SettingsPageRegistry.subtabsForPageId("launcherActions").length, 3, "Launcher Actions has three subtabs")
            Test.same(SettingsPageRegistry.subtabsForPageId("notifications").length, 4, "Notifications has four subtabs")
            Test.same(SettingsPageRegistry.subtabsForPageId("missing").length, 0, "unknown page has no subtabs")
            Test.same(SettingsPageRegistry.pageMetadataForId("powerWindow").defaultLabel, "Окно питания", "Power Window receives its own sidebar tab label")
        })

        Test.runCase("malformed navigation order drops duplicates and unknown values then restores omissions", function() {
            var normalized = SettingsPageRegistry.normalizeNavigationOrder({
                groupOrder: ["general", "modules", "modules", "unknown"],
                pagesByGroup: {
                    appearance: ["settingsWindow", "settingsWindow", "modules"],
                    modules: ["weather", "weather", "calendar", "not-a-page"],
                    general: []
                }
            })
            Test.deepSame(normalized.groupOrder, ["general", "modules", "appearance", "dashboard", "launcher", "bar", "notifications"],
                          "valid saved group order is retained and missing groups are appended")
            Test.deepSame(normalized.pagesByGroup.appearance.slice(0, 3), ["settingsWindow", "modules", "themes"],
                          "first valid occurrence wins, including cross-folder move")
            Test.deepSame(normalized.pagesByGroup.modules.slice(0, 2), ["weather", "calendar"],
                          "duplicate and unknown pages are discarded")
            var flat = SettingsPageRegistry.flattenNavigationOrder(normalized)
            Test.check(normalized.pagesByGroup.general.indexOf("powerWindow") >= 0, "older saved navigation orders gain the new Power Window page")
            Test.same(flat.length, 29, "every registered page is restored exactly once")
            Test.same(flat.filter(function(id, index) { return flat.indexOf(id) === index }).length, 29, "normalization guarantees unique membership")
        })

        Test.runCase("standalone pages are independently sortable between top-level folders", function() {
            var source = SettingsPageRegistry.defaultNavigationOrder()
            source.pagesByGroup.general = source.pagesByGroup.general.filter(function(id) { return id !== "powerWindow" })
            source.standalonePages = ["powerWindow"]
            source.groupOrder = ["appearance", "standalone:powerWindow", "modules", "dashboard", "launcher", "bar", "notifications", "general"]

            var normalized = SettingsPageRegistry.normalizeNavigationOrder(source)
            Test.deepSame(normalized.groupOrder, source.groupOrder,
                          "normalization preserves the standalone tab slot between folders")
            var groups = SettingsPageRegistry.navigationGroupsForOrder(normalized, {})
            Test.deepSame(groups.map(function(group) { return group.id; }), source.groupOrder,
                          "sidebar and folder-order editor expose the mixed top-level order")
            Test.same(groups[1].standalone, true, "the extracted tab remains an independent top-level entry")
            Test.same(groups[1].items[0].id, "powerWindow", "standalone entry keeps its stable page route")
            var flattened = SettingsPageRegistry.flattenNavigationOrder(normalized)
            Test.check(flattened.indexOf("powerWindow") < flattened.indexOf("modules"),
                       "flattened navigation places the extracted tab before the next folder")

            var moved = normalized.groupOrder.slice()
            var fromIndex = moved.indexOf("standalone:powerWindow")
            moved.splice(fromIndex, 1)
            moved.splice(moved.indexOf("general") + 1, 0, "standalone:powerWindow")
            normalized.groupOrder = moved
            var reordered = SettingsPageRegistry.normalizeNavigationOrder(normalized)
            Test.same(reordered.groupOrder[reordered.groupOrder.length - 1], "standalone:powerWindow",
                      "top-level drag order persists after normalization")
            Test.same(SettingsPageRegistry.navigationGroupsForOrder(reordered, {}).slice(-1)[0].items[0].id,
                      "powerWindow", "sidebar row follows the persisted top-level drag order")

            var legacyStandalone = SettingsPageRegistry.normalizeNavigationOrder({
                pagesByGroup: { general: ["general", "hotkeys"] },
                standalonePages: ["powerWindow"]
            })
            Test.same(legacyStandalone.groupOrder.slice(-1)[0], "standalone:powerWindow",
                      "older profiles without top-level tokens gain a safe trailing standalone slot")

            var staleToken = SettingsPageRegistry.normalizeNavigationOrder({
                groupOrder: ["appearance", "standalone:powerWindow", "modules"],
                pagesByGroup: { general: ["general", "hotkeys", "powerWindow"] },
                standalonePages: ["powerWindow"]
            })
            Test.same(staleToken.groupOrder.indexOf("standalone:powerWindow"), -1,
                      "folder membership wins over a stale standalone top-level token")
        })

        Test.runCase("legacy flat order migration preserves page order within each canonical group", function() {
            var legacy = ["weather", "modules", "settingsWindow", "themes", "calendar", "notifications", "notificationsDnd",
                          "dashboard", "launcherSearch", "launcher"]
            var migrated = SettingsPageRegistry.navigationOrderFromLegacyTabOrder(legacy)
            Test.deepSame(migrated.groupOrder, ["appearance", "modules", "dashboard", "launcher", "bar", "notifications", "general"],
                          "legacy migration starts with canonical frame order")
            Test.deepSame(migrated.pagesByGroup.modules.slice(0, 3), ["weather", "modules", "calendar"],
                          "legacy module order is retained")
            Test.deepSame(migrated.pagesByGroup.appearance.slice(0, 2), ["settingsWindow", "themes"],
                          "legacy appearance order is retained")
            Test.deepSame(migrated.pagesByGroup.launcher.slice(0, 2), ["launcherSearch", "launcher"],
                          "legacy Launcher order is retained")
            Test.check(migrated.pagesByGroup.general.indexOf("powerWindow") >= 0, "legacy navigation migration adds the new Power Window page")
            Test.same(SettingsPageRegistry.flattenNavigationOrder(migrated).length, 29, "migration restores every omitted page")
        })

        Test.finish("settings-navigation-registry", 7)
    }
}
