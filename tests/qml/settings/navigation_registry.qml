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
            Test.same(groups.length, 6, "six top-level folders are registered")
            Test.deepSame(groups.map(function(group) { return group.id; }),
                          ["appearance", "modules", "dashboard", "launcher", "notifications", "general"],
                          "group IDs and order are canonical")
            Test.deepSame(groups.map(function(group) { return group.label; }),
                          ["Внешний вид", "Модули", "Dashboard", "Лаунчер", "Уведомления", "Общие"],
                          "group labels remain localized")
            Test.same(SettingsPageRegistry.navigationGroupForId("missing"), null, "unknown group has no definition")
            Test.same(SettingsPageRegistry.navigationGroupForId("notifications").label, "Уведомления", "group lookup returns its label")
        })

        Test.runCase("all 27 settings pages have unique IDs and valid canonical group membership", function() {
            var pages = SettingsPageRegistry.tabDefinitions()
            var groups = SettingsPageRegistry.navigationGroupDefinitions()
            var ids = pages.map(function(page) { return page.id })
            Test.same(pages.length, 27, "all registered settings pages are included")
            Test.same(ids.filter(function(id, index) { return ids.indexOf(id) === index }).length, 27, "stable page IDs are unique")
            for (var i = 0; i < pages.length; ++i) {
                Test.check(groups.some(function(group) { return group.id === pages[i].groupId }),
                           pages[i].id + " belongs to a registered navigation group")
                Test.same(SettingsPageRegistry.pageMetadataForId(pages[i].id).id, pages[i].id,
                          pages[i].id + " round-trips through page metadata")
            }
            Test.same(SettingsPageRegistry.pageMetadataForId("missing"), null, "unknown page metadata is rejected")
        })

        Test.runCase("page route metadata exposes the expected save scopes and subtabs", function() {
            Test.same(SettingsPageRegistry.otherPageDefinitions().length, 25, "25 pages use the shared page host")
            Test.same(SettingsPageRegistry.saveScopeForPageId("time", 0), "clock", "Clock page keeps clock save scope")
            Test.same(SettingsPageRegistry.saveScopeForPageId("launcherActions", 1), "launcher", "Launcher subtabs share Launcher save scope")
            Test.same(SettingsPageRegistry.saveScopeForPageId("notificationsDnd", 1), "notifications", "DND history uses Notifications save scope")
            Test.same(SettingsPageRegistry.saveScopeForPageId("general", 0), "", "General profile subtabs do not expose scoped save")
            Test.same(SettingsPageRegistry.saveScopeForPageId("modules", 0), "", "special Modules route has no shared page save scope")
            Test.same(SettingsPageRegistry.subtabsForPageId("launcherActions").length, 3, "Launcher Actions has three subtabs")
            Test.same(SettingsPageRegistry.subtabsForPageId("notifications").length, 4, "Notifications has four subtabs")
            Test.same(SettingsPageRegistry.subtabsForPageId("missing").length, 0, "unknown page has no subtabs")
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
            Test.deepSame(normalized.groupOrder, ["general", "modules", "appearance", "dashboard", "launcher", "notifications"],
                          "valid saved group order is retained and missing groups are appended")
            Test.deepSame(normalized.pagesByGroup.appearance.slice(0, 3), ["settingsWindow", "modules", "themes"],
                          "first valid occurrence wins, including cross-folder move")
            Test.deepSame(normalized.pagesByGroup.modules.slice(0, 2), ["weather", "calendar"],
                          "duplicate and unknown pages are discarded")
            var flat = SettingsPageRegistry.flattenNavigationOrder(normalized)
            Test.same(flat.length, 27, "every registered page is restored exactly once")
            Test.same(flat.filter(function(id, index) { return flat.indexOf(id) === index }).length, 27, "normalization guarantees unique membership")
        })

        Test.runCase("legacy flat order migration preserves page order within each canonical group", function() {
            var legacy = ["weather", "modules", "settingsWindow", "themes", "calendar", "notifications", "notificationsDnd",
                          "dashboard", "launcherSearch", "launcher"]
            var migrated = SettingsPageRegistry.navigationOrderFromLegacyTabOrder(legacy)
            Test.deepSame(migrated.groupOrder, ["appearance", "modules", "dashboard", "launcher", "notifications", "general"],
                          "legacy migration starts with canonical frame order")
            Test.deepSame(migrated.pagesByGroup.modules.slice(0, 3), ["weather", "modules", "calendar"],
                          "legacy module order is retained")
            Test.deepSame(migrated.pagesByGroup.appearance.slice(0, 2), ["settingsWindow", "themes"],
                          "legacy appearance order is retained")
            Test.deepSame(migrated.pagesByGroup.launcher.slice(0, 2), ["launcherSearch", "launcher"],
                          "legacy Launcher order is retained")
            Test.same(SettingsPageRegistry.flattenNavigationOrder(migrated).length, 27, "migration restores every omitted page")
        })

        Test.finish("settings-navigation-registry", 5)
    }
}
