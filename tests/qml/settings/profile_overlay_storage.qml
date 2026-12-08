import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        function clone(value) { return JSON.parse(JSON.stringify(value)) }
        var defaults = {
            font: "JetBrainsMono Nerd Font", fontSize: 12, activeTheme: "14 Theme",
            modules: { time: true, calendar: true }, geometry: { time: [1, 2, 300, 60] },
            colors: { accent: "#00cccc", text: "#ffffff" },
            settingsNavigationOrder: {
                groupOrder: ["appearance", "modules", "dashboard", "launcher", "notifications", "general"],
                pagesByGroup: {
                    appearance: ["themes", "interface", "settingsWindow"],
                    modules: ["modules", "time", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "osd", "calendar"],
                    dashboard: ["dashboard"], launcher: ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"],
                    notifications: ["notifications", "notificationsDnd"], general: ["general", "hotkeys"]
                }
            }
        }
        var savedWork = clone(defaults)
        savedWork.fontSize = 15
        savedWork.modules = { time: true, calendar: false }
        savedWork.geometry = { time: [20, 30, 300, 60] }
        var current = clone(savedWork)
        current.fontSize = 17
        current.modules = { time: false, calendar: false }
        current.weatherToken = "global-token"

        var owner = {
            profileDefaults: clone(defaults), profileStorageFormat: "sparse-v1",
            profiles: ({}), activeProfile: "Work", customThemes: { Custom: { accent: "#abcdef" } },
            activeTheme: current.activeTheme, weatherToken: "global-token",
            moduleNames: ["time", "calendar"], colorNames: ["accent", "text"], timerPresetDefaults: [],
            moduleFrames: ({}), moduleBackgrounds: ({}), moduleMonitors: ({}), geometry: current.geometry,
            snapshotObject: function() { return clone(current) },
            expandedProfileData: function(name) { return Profiles.expandedProfileByName(this, name) },
            save: function() {}, rebuildProfileList: function() {},
            applyObject: function(value) { this.applied = clone(value) }
        }
        owner.profiles.Work = Profiles.sparseProfile(owner, savedWork)

        Test.runCase("Settings startup expands compact overlays and tracks both migration flags", function() {
            var settingsSourceText = settingsSource.text()
            Test.check(settingsSourceText.indexOf("SettingsProfiles.expandStoredSettings(root, diskObject)") >= 0,
                       "startup expands compact profile overlays before applying settings")
            Test.check(settingsSourceText.indexOf("storageFormatNeedsMigration") >= 0,
                       "legacy flat snapshots are marked for compact-format migration")
            Test.check(settingsSourceText.indexOf("schemaNeedsMigration") >= 0,
                       "old compact snapshots are marked for schema migration")
            Test.same(Persistence.SETTINGS_SCHEMA_VERSION, 5,
                      "settings schema version is exposed to the loader")
        })

        var payload = Persistence.payloadObject(owner, ({}))
        Test.runCase("disk payload stores only sparse active-profile overrides", function() {
            Test.same(payload.settingsPersistenceFormat, "profile-overrides-v1", "compact persistence marker is written")
            Test.same(payload.settingsSchemaVersion, 5, "current schema version is persisted")
            Test.same(payload.activeProfile, "Work", "active profile identity is persisted")
            Test.same(payload.weatherToken, "global-token", "credentials remain installation-global")
            Test.same(payload.fontSize, undefined, "effective scalar is not duplicated at the root")
            Test.same(payload.modules, undefined, "module flags are not duplicated at the root")
            Test.same(payload.geometry, undefined, "geometry is not duplicated at the root")
            Test.same(payload.profileOverrides.fontSize, 17, "only changed scalar values are saved as overrides")
            Test.same(payload.profileOverrides.modules.time, false, "nested differences are sparse too")
            Test.same(payload.profileOverrides.modules.calendar, undefined, "matching nested values remain inherited")
        })

        var expanded = Profiles.expandStoredSettings(owner, payload)
        Test.runCase("compact payload expands back to effective settings and global data", function() {
            Test.same(expanded.fontSize, 17, "compact storage restores effective scalar state")
            Test.same(expanded.modules.time, false, "compact storage restores nested overrides")
            Test.same(expanded.modules.calendar, false, "profile values remain inherited when not overridden")
            Test.same(expanded.geometry.time[0], 20, "matching profile geometry remains inherited")
            Test.same(expanded.weatherToken, "global-token", "installation credential survives expansion")
            Test.same(expanded.settingsSchemaVersion, 5, "stored settings schema reaches ApplyState after overlay expansion")
            Test.deepSame(expanded.customThemes, owner.customThemes, "custom theme catalog remains global")
        })

        Test.runCase("saving current values as the active profile clears redundant overrides", function() {
            Test.same(Profiles.saveProfile(owner, "Current"), true, "current snapshot is saved as a new profile")
            var savedPayload = Persistence.payloadObject(owner, ({}))
            Test.deepSame(savedPayload.profileOverrides, ({}), "saving into a profile clears redundant overrides")
            Test.same(savedPayload.weatherToken, "global-token", "installation credential remains outside profile data")
        })

        Test.finish("settings-profile-overlay-storage", 4)
    }
}
