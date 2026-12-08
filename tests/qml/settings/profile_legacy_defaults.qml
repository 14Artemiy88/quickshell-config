import Quickshell
import QtQml
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsSchema.js" as Schema
import "../../../js/settings/SettingsApplyState.js" as ApplyState
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        var defaults = {
            font: "Default Font", fontSize: 12,
            launcherWidth: 720, launcherHeight: 640, launcherItemRadius: 11,
            launcherTitleX: 0, launcherTitleY: 0, launcherTitleColor: "#ffffff",
            launcherSearchTextColor: "", launcherSearchTextX: 0, launcherSearchTextY: 0,
            launcherNavigationHintsFont: "", launcherNavigationHintsColor: "",
            launcherNavigationHintsTextX: 0, launcherNavigationHintsTextY: 0,
            launcherCrossSearchProjects: true, launcherCrossSearchRunHistory: true,
            launcherTabVisible: [true, true, true, true, true, true, true, true, true],
            launcherProjects: [],
            modules: { player: true, networks: true, launcher: true },
            moduleFrames: { player: true, networks: true, launcher: true },
            moduleBackgrounds: { player: true, networks: true, launcher: true },
            moduleMonitors: {},
            geometry: {
                player: [10, 20, 300, 180], networks: [20, 30, 250, 120],
                launcher: [-999999, -999999, 720, 640]
            },
            colors: { accent: "#00cccc", text: "#ffffff" },
            activeTheme: "14 Theme"
        }
        var legacyFullProfile = {
            font: "Legacy Font", fontSize: 16, launcherWidth: 910,
            modules: { player: false }, moduleFrames: { player: false },
            moduleBackgrounds: { player: false }, moduleMonitors: {},
            geometry: { player: [111, 122, 333, 188] },
            colors: { accent: "#123456" }, activeTheme: "14 Theme"
        }
        var owner = {
            profileDefaults: JSON.parse(JSON.stringify(defaults)),
            profiles: ({}), profileStorageFormat: "legacy", profileMigrationPending: false,
            profileList: [], profilesRevision: 0, activeProfile: "",
            timerPresetDefaults: [], timerPresets: [],
            moduleNames: ["player", "networks", "launcher"],
            moduleFrames: { player: true, networks: true, launcher: true },
            moduleBackgrounds: { player: true, networks: true, launcher: true },
            moduleMonitors: ({}), geometry: JSON.parse(JSON.stringify(defaults.geometry)),
            settingsGeometry: [0, 0, 600, 800], settingsMonitorName: "", loaded: false,
            customThemes: ({}), activeTheme: "14 Theme", themeStateRevision: 0,
            rebuildProfileList: function() { this.profileList = Object.keys(this.profiles).sort() },
            changed: function() {}
        }
        var config = { accent: "#00cccc", text: "#ffffff", notificationsCardWidth: 380 }
        var saved = {
            profiles: { Legacy: legacyFullProfile },
            modules: { player: true, networks: true, launcher: true },
            moduleFrames: { player: true, networks: true, launcher: true },
            moduleBackgrounds: { player: true, networks: true, launcher: true },
            moduleMonitors: ({}), geometry: defaults.geometry, colors: defaults.colors
        }

        Test.runCase("legacy snapshot completion fills missing nested defaults recursively", function() {
            var completed = Profiles.completeLegacySnapshot(defaults, legacyFullProfile)
            Test.same(completed.font, "Legacy Font", "explicit legacy scalar wins over defaults")
            Test.same(completed.launcherItemRadius, 11, "new launcher appearance inherits the captured default")
            Test.same(completed.modules.launcher, true, "missing nested module flag inherits its default")
            Test.deepSame(completed.geometry.launcher, defaults.geometry.launcher,
                          "missing nested geometry inherits its default")
        })

        Test.runCase("startup converts full legacy snapshots into sparse profile storage", function() {
            ApplyState.apply(owner, config, saved, owner.moduleNames,
                             { player: true, networks: true, launcher: true },
                             { player: true, networks: true, launcher: true }, ["accent", "text"])
            Test.same(owner.profileStorageFormat, "sparse-v1", "legacy full snapshots are migrated to sparse-v1")
            Test.same(owner.profileMigrationPending, true, "one-time storage migration schedules writeback")
            Test.same(owner.profileList.length, 1, "normalized profile catalog is rebuilt")
            Test.same(owner.profileList[0], "Legacy", "legacy profile remains in the catalog")
        })

        Test.runCase("expanded migrated profile preserves explicit values and fills new defaults", function() {
            var expanded = Profiles.expandedProfileByName(owner, "Legacy")
            Test.check(!!expanded, "legacy profile remains loadable after migration")
            Test.same(expanded.font, "Legacy Font", "explicit legacy font is retained")
            Test.same(expanded.fontSize, 16, "explicit legacy scalar is retained")
            Test.same(expanded.launcherWidth, 910, "explicit launcher width is retained")
            Test.same(expanded.launcherItemRadius, 11, "new launcher radius inherits current default")
            Test.same(expanded.launcherTitleX, 0, "new launcher title X inherits current default")
            Test.same(expanded.launcherTitleY, 0, "new launcher title Y inherits current default")
            Test.same(expanded.launcherTitleColor, "#ffffff", "new launcher title color inherits current default")
            Test.same(expanded.launcherSearchTextColor, "", "new launcher search color inherits theme fallback")
            Test.same(expanded.launcherSearchTextX, 0, "new launcher search X inherits neutral position")
            Test.same(expanded.launcherSearchTextY, 0, "new launcher search Y inherits neutral position")
            Test.same(expanded.launcherNavigationHintsFont, "", "new launcher hints font inherits system UI font")
            Test.same(expanded.launcherNavigationHintsColor, "", "new launcher hints color inherits theme fallback")
            Test.same(expanded.launcherNavigationHintsTextX, 0, "new launcher hints X inherits neutral position")
            Test.same(expanded.launcherNavigationHintsTextY, 0, "new launcher hints Y inherits neutral position")
        })

        Test.runCase("new nested module and geometry values inherit while old values survive", function() {
            var expanded = Profiles.expandedProfileByName(owner, "Legacy")
            Test.same(expanded.modules.launcher, true, "new launcher module toggle is inherited")
            Test.same(expanded.moduleFrames.launcher, true, "new launcher frame toggle is inherited")
            Test.same(expanded.moduleBackgrounds.launcher, true, "new launcher background toggle is inherited")
            Test.deepSame(expanded.geometry.launcher, [-999999, -999999, 720, 640], "new launcher geometry is inherited")
            Test.deepSame(expanded.geometry.player, [111, 122, 333, 188], "legacy geometry remains intact")
            Test.same(expanded.moduleFrames.player, false, "explicit legacy module flag remains intact")
            Test.same(expanded.colors.accent, "#123456", "explicit legacy color remains intact")
            Test.same(expanded.activeTheme, "14 Theme", "legacy theme identity remains intact")
        })

        Test.finish("settings-profile-legacy-defaults", 4)
    }
}
