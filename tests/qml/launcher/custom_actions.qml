import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsLauncherActions.js" as SettingsActions
import "../../../js/settings/SettingsApplySystemVisual.js" as ApplyVisual
import "../../../js/launcher/LauncherCustomActions.js" as SearchActions
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: applySource; path: Qt.resolvedUrl("../../../js/settings/SettingsApplySystemVisual.js"); blockLoading: true; printErrors: false }
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_launcher_custom_action_profile_override_semantics.sh.
        Test.runCase("Launcher custom-action arrays are atomic profile overrides and reset to the profile baseline", function() {
            var owner = { profileDefaults: { launcherCustomActions: [] }, colorNames: [] }
            var stored = {
                settingsPersistenceFormat: "profile-overrides-v1",
                profileStorageFormat: "sparse-v1",
                settingsSchemaVersion: 1,
                activeProfile: "hide_NW",
                profiles: { hide_NW: { launcherCustomActions: [{ id: "old", enabled: true, name: "tttt", command: "old-command" }] } },
                profileOverrides: { launcherCustomActions: [{ id: "new", enabled: true, name: "qqq", command: "new-command" }] }
            }
            var effective = Profiles.expandStoredSettings(owner, stored)
            Test.deepSame(effective.launcherCustomActions.map(function(item) { return item.name }), ["qqq"],
                          "array override replaces, rather than concatenates with, the active profile baseline")
            Test.same(effective.profiles.hide_NW.launcherCustomActions[0].name, "tttt",
                      "saved profile baseline remains available for reset")
            var reset = Profiles.expandStoredSettings(owner, {
                settingsPersistenceFormat: stored.settingsPersistenceFormat,
                profileStorageFormat: stored.profileStorageFormat,
                settingsSchemaVersion: stored.settingsSchemaVersion,
                activeProfile: stored.activeProfile,
                profiles: stored.profiles,
                profileOverrides: {}
            })
            Test.deepSame(reset.launcherCustomActions.map(function(item) { return item.name }), ["tttt"],
                          "clearing the scoped override restores the inherited profile action")
        })

        // Port of test_launcher_custom_actions_cross_context.sh.
        Test.runCase("Launcher custom actions survive foreign-realm settings arrays and remain searchable", function() {
            var configActions = [{
                id: "terminal", enabled: true, icon: "terminal", name: "Terminal",
                description: "Open a terminal", command: "foot"
            }]
            var updated = SettingsActions.update(configActions, 0, "command", "foot")
            Test.same(updated.length, 1, "settings update retains a foreign-context action array")
            Test.same(updated[0].name, "Terminal", "settings update preserves action label")
            Test.same(updated[0].command, "foot", "settings update preserves command value")

            function score(text, query) {
                var value = String(text).toLowerCase()
                var needle = String(query).toLowerCase()
                if (value === needle) return 10000
                if (value.indexOf(needle) === 0) return 9000 - value.length
                if (value.indexOf(needle) >= 0) return 8000 - value.indexOf(needle)
                return -1
            }
            var results = SearchActions.buildResults(updated, "terminal", score, 0, false)
            Test.same(results.length, 1, "custom-action search accepts normalized action arrays")
            Test.same(results[0].name, "Terminal", "search returns the configured action")
            Test.same(SearchActions.buildResults(updated, "foot", score, 0, false).length, 1,
                      "command text remains searchable")

            var foreignArray = JSON.parse('[{"id":"terminal","enabled":true,"icon":"terminal","name":"Terminal","description":"Open a terminal","command":"foot"}]')
            var config = { launcherCustomActions: [] }
            Test.same(Array.isArray(foreignArray), true, "settings fixture is an array at the QML boundary")
            // Exercise the same imported-library entry point used by real profile loading.
            ApplyVisual.apply(config, { launcherCustomActions: foreignArray })
            Test.same(config.launcherCustomActions.length, 1, "production settings apply retains the action array")
            Test.same(config.launcherCustomActions[0].command, "foot", "production normalizer preserves the command")
            Test.check(launcherSource.text().indexOf("LauncherCustomActions.buildResults(") >= 0,
                       "Launcher search consumes the normalized custom action list")
        })

        Test.finish("launcher-custom-actions", 2)
    }
}
