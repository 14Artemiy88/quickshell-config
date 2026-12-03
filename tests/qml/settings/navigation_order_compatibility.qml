import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as Registry
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaultsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: navigationSource; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: widgetSource; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: writerSource; path: Qt.resolvedUrl("../../../scripts/settings"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        var defaults = Registry.defaultNavigationOrder()
        var owner = {
            profileDefaults: { settingsNavigationOrder: defaults, settingsTabLabels: {}, colors: {}, weatherToken: "" },
            profileStorageFormat: "sparse-v1", profileMigrationPending: false, resetOverrides: {},
            colorNames: [], activeProfile: "Work",
            normalizeSettingsNavigationOrder: function(value) { return Registry.normalizeNavigationOrder(value) },
            settingsNavigationOrderFromLegacyTabOrder: function(value) { return Registry.navigationOrderFromLegacyTabOrder(value) }
        }
        var legacyRootOrder = ["weather", "modules", "settingsWindow", "themes", "calendar", "notifications",
                               "dashboard", "launcherSearch", "launcher"]
        var legacyProfileOrder = ["modules", "weather", "timers", "settingsWindow", "themes"]

        Test.runCase("flat navigation order is absent from live QML and defaults", function() {
            Test.check(configSource.text().indexOf("property var settingsTabOrder:") < 0,
                       "Config no longer declares the legacy flat runtime property")
            Test.check(defaultsSource.text().indexOf("settingsTabOrder:") < 0,
                       "new profile defaults no longer store flat order")
            Test.check(navigationSource.text().indexOf("Config.settingsTabOrder") < 0,
                       "live navigation does not read or write the obsolete key")
            Test.check(widgetSource.text().indexOf("settingsTabOrderNormalized") < 0,
                       "SettingsWidget no longer exposes a flat-order adapter")
            Test.check(settingsSource.text().indexOf("function flattenSettingsNavigationOrder(value)") < 0,
                       "Settings singleton no longer exposes the removed flat-order adapter")
        })

        Test.runCase("legacy flat page order maps into canonical groups without inventing group order", function() {
            var converted = Registry.navigationOrderFromLegacyTabOrder(legacyRootOrder)
            Test.deepSame(converted.groupOrder, defaults.groupOrder,
                          "legacy pages cannot invent a sidebar frame order")
            Test.deepSame(converted.pagesByGroup.modules.slice(0, 3), ["weather", "modules", "calendar"],
                          "legacy module ordering is retained inside the canonical Modules frame")
            Test.check(converted.pagesByGroup.appearance.indexOf("settingsWindow") >= 0,
                       "legacy Appearance page remains in its canonical frame")
            Test.check(converted.pagesByGroup.dashboard.indexOf("dashboard") >= 0,
                       "Dashboard remains in its own frame")
            Test.check(converted.pagesByGroup.launcher.indexOf("launcherSearch") >= 0,
                       "Launcher subpages retain their frame ownership")
            var noisy = Registry.navigationOrderFromLegacyTabOrder(["weather", "weather", "unknown", 7, "modules"])
            Test.deepSame(noisy.pagesByGroup.modules.slice(0, 2), ["weather", "modules"],
                          "duplicate, invalid and unknown page IDs are ignored")
        })

        Test.runCase("stored root, profile and override flat orders migrate exactly once", function() {
            var expanded = Profiles.expandStoredSettings(owner, {
                settingsPersistenceFormat: "profile-overrides-v1", settingsSchemaVersion: 1,
                profileStorageFormat: "sparse-v1", activeProfile: "Work",
                settingsTabOrder: legacyRootOrder,
                profiles: { Work: { settingsTabOrder: legacyProfileOrder } },
                profileOverrides: { settingsTabOrder: ["settingsWindow", "themes", "weather", "modules"] },
                customThemes: {}
            })
            Test.deepSame(expanded.settingsNavigationOrder.groupOrder, defaults.groupOrder,
                          "root legacy state migrates using canonical group ordering")
            Test.deepSame(expanded.profiles.Work.settingsNavigationOrder.pagesByGroup.modules.slice(0, 3),
                          ["modules", "weather", "timers"],
                          "legacy active-profile order is retained inside its canonical group")
            Test.deepSame(expanded.settingsNavigationOrder.pagesByGroup.modules.slice(0, 3), ["weather", "modules", "time"],
                          "legacy sparse override order is retained in the effective settings")
            Test.check(!Object.prototype.hasOwnProperty.call(expanded, "settingsTabOrder"),
                       "expanded root state no longer exposes the old flat field")
            Test.check(!Object.prototype.hasOwnProperty.call(expanded.profiles.Work, "settingsTabOrder"),
                       "migrated profile no longer stores the old flat field")
            Test.check(!Object.prototype.hasOwnProperty.call(owner.resetOverrides, "settingsTabOrder"),
                       "migrated sparse overrides no longer store the old flat field")
            Test.check(Object.prototype.hasOwnProperty.call(owner.resetOverrides, "settingsNavigationOrder"),
                       "migrated sparse overrides retain the canonical hierarchical field")
            Test.same(owner.profileMigrationPending, true,
                      "legacy flat order schedules one writeback to the new format")
            Test.check(expanded.settingsNavigationOrder.pagesByGroup.appearance.indexOf("settingsWindow") >= 0,
                       "legacy pages remain in their canonical frame")
        })

        Test.runCase("compact payload retains hierarchical order and requests stale-key pruning", function() {
            var expanded = Profiles.expandStoredSettings(owner, {
                settingsPersistenceFormat: "profile-overrides-v1", settingsSchemaVersion: 1,
                profileStorageFormat: "sparse-v1", activeProfile: "Work",
                settingsTabOrder: legacyRootOrder,
                profiles: { Work: { settingsTabOrder: legacyProfileOrder } },
                profileOverrides: {}, customThemes: {}
            })
            var snapshot = {
                settingsNavigationOrder: Registry.normalizeNavigationOrder(expanded.settingsNavigationOrder),
                settingsTabLabels: {},
                settingsNavigationCollapsedGroups: { appearance: false, modules: true, launcher: false },
                settingsLastActivePageId: "weather"
            }
            var saveOwner = {
                profileDefaults: { settingsNavigationOrder: defaults, settingsTabLabels: {} },
                activeProfile: "Work", profiles: { Work: expanded.profiles.Work }, customThemes: {},
                profileStorageFormat: "sparse-v1", weatherToken: "",
                snapshotObject: function() { return JSON.parse(JSON.stringify(snapshot)) },
                expandedProfileData: function() { return { settingsNavigationOrder: defaults, settingsTabLabels: {} } }
            }
            var payload = Persistence.payloadObject(saveOwner, {
                settingsNavigationCollapsedGroups: snapshot.settingsNavigationCollapsedGroups,
                settingsLastActivePageId: snapshot.settingsLastActivePageId
            })
            Test.check(payload.managedKeys.indexOf("settingsTabOrder") >= 0,
                       "writer marks the old flat root key for deletion")
            Test.check(!Object.prototype.hasOwnProperty.call(payload, "settingsTabOrder"),
                       "new payload never writes the old root field")
            Test.check(!Object.prototype.hasOwnProperty.call(payload.profileOverrides, "settingsTabOrder"),
                       "sparse overrides never recreate the old field")
            Test.check(!Object.prototype.hasOwnProperty.call(payload.profiles.Work, "settingsTabOrder"),
                       "profile payload contains only hierarchical page order")
            Test.check(Object.prototype.hasOwnProperty.call(payload.profileOverrides, "settingsNavigationOrder"),
                       "hierarchical navigation order remains the canonical persisted field")
            Test.check(payload.managedKeys.indexOf("settingsNavigationOrder") >= 0,
                       "writer also manages the canonical hierarchical key")
            var writer = writerSource.text()
            Test.check(writer.indexOf('($incoming.managedKeys // []) as $managed') >= 0,
                       "disk writer reads the payload's managed-key list")
            Test.check(writer.indexOf('else del(.[$key]) end') >= 0,
                       "disk writer deletes stale root keys before deep-merging the new payload")
        })

        Test.finish("settings-navigation-order-compatibility", 4)
    }
}
