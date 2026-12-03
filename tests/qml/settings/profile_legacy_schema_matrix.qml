import Quickshell
import QtQml
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsSchema.js" as Schema
import "../../../js/settings/SettingsThemes.js" as Themes
import "../../../js/settings/SettingsDefaults.js" as Defaults
import "../../../js/settings/SettingsMetadata.js" as Metadata
import "../../../js/settings/SettingsApply.js" as Apply
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        var currentDefaults = {
            font: "Current Font", fontSize: 12,
            timerPresetDefaults: [5, 7, 15], timerIconOrder: "alarm-left",
            timerIconX: 45, timerAlarmIconX: 8, timerFinishedImageMargin: 10,
            mopidyShowMoveUpIcon: true, mopidyShowMoveDownIcon: true, mopidyAlbumBold: true,
            launcherItemRadius: 11, launcherTitleY: 0, launcherTitleColor: "#ffffff",
            modules: { player: true, mopidy: true, topAppsCpu: true, topAppsRam: true },
            moduleFrames: { player: true, mopidy: true, topAppsCpu: true, topAppsRam: true },
            moduleBackgrounds: { player: true, mopidy: true, topAppsCpu: true, topAppsRam: true },
            moduleMonitors: ({}),
            geometry: {
                player: [10, 20, 300, 180], mopidy: [330, 865, 300, 150],
                topAppsCpu: [5, 329, 315, 96], topAppsRam: [5, 430, 315, 96]
            },
            colors: { accent: "#00cccc", text: "#ffffff" }, activeTheme: "14 Theme"
        }
        var v839Profile = {
            font: "Legacy v839 Font", fontSize: 16,
            timerPresets: [2, 9, 21], timerIconX: 67, timerAlarmIconX: 12,
            timerFinishedImageTopMargin: 23, mopidyShowMoveButtons: false,
            playerControlIconSize: 22,
            modules: { topApps: false, player: false },
            moduleFrames: { topApps: false, player: false },
            moduleBackgrounds: { topApps: false, player: false },
            moduleMonitors: { topApps: "Legacy-Monitor" },
            geometry: { topApps: [12, 20, 301, 198], mopidy: [330, 730, 300, 150], player: [111, 122, 333, 188] },
            colors: { accent: "#AABBCC", text: "#fefefe" }, activeTheme: "14 Theme"
        }
        function createOwner() {
            return {
                profileDefaults: JSON.parse(JSON.stringify(currentDefaults)),
                profileStorageFormat: "legacy", profileMigrationPending: false,
                profiles: ({}), profileList: [], profilesRevision: 0, activeProfile: "stale-before-load",
                timerPresetDefaults: [5, 7, 15], timerPresets: [5, 7, 15],
                moduleFrames: { player: true, mopidy: true, topAppsCpu: true, topAppsRam: true },
                moduleBackgrounds: { player: true, mopidy: true, topAppsCpu: true, topAppsRam: true },
                moduleMonitors: ({}), geometry: JSON.parse(JSON.stringify(currentDefaults.geometry)),
                settingsGeometry: [0, 0, 600, 800], settingsMonitorName: "", customThemes: ({}),
                activeTheme: "14 Theme", themeStateRevision: 0, loaded: false, weatherToken: "",
                rebuildProfileList: function() {
                    this.profileList = Object.keys(this.profiles || {}).sort()
                    this.profilesRevision++
                },
                changed: function() {}
            }
        }
        var config = Object.assign({}, Themes.palette("14 Theme", {}), JSON.parse(JSON.stringify(Defaults.defaultConfig)))
        config.normalizeAnimationProfile = function(value) { return Profiles.normalizeAnimationProfileValue(value) }
        var owner = createOwner()
        var legacyRootSnapshot = {
            modules: { topApps: false, player: true },
            moduleFrames: { topApps: false, player: true },
            moduleBackgrounds: { topApps: false, player: true },
            moduleMonitors: { topApps: "Legacy-Monitor" },
            geometry: { topApps: [12, 20, 301, 198], mopidy: [330, 730, 300, 150] },
            timerPresets: [3, 8, 14], timerIconX: 67, timerAlarmIconX: 12, timerFinishedImageTopMargin: 19,
            profiles: { "Legacy v839": v839Profile, "Removed Profile": null },
            activeProfile: "Removed Profile", colors: { accent: "#AABBCC", text: "#fefefe" }, activeTheme: "14 Theme"
        }
        Apply.applyObject(owner, config, legacyRootSnapshot, Metadata.moduleNames,
                          Metadata.defaultModuleFrames, Metadata.defaultModuleBackgrounds,
                          Metadata.colorNames, Metadata.defaultModuleBlurEnabled)

        Test.runCase("legacy root snapshot applies schema and geometry migrations", function() {
            Test.same(owner.activeProfile, "", "stale active profile is cleared after invalid entries are filtered")
            Test.deepSame(owner.geometry.topAppsCpu, [12, 20, 301, 96], "legacy root Top Apps geometry splits into CPU")
            Test.deepSame(owner.geometry.topAppsRam, [12, 121, 301, 96], "legacy root Top Apps geometry splits into RAM")
            Test.deepSame(owner.geometry.mopidy, [330, 865, 300, 150], "legacy root Mopidy default is migrated")
            Test.deepSame(owner.timerPresetDefaults, [3, 8, 14], "root timerPresets alias is migrated")
        })

        Test.runCase("legacy root timer aliases preserve the historical icon position mapping", function() {
            Test.same(config.timerFinishedImageMargin, 19, "legacy root timer margin alias is migrated")
            Test.same(config.timerIconX, 12, "legacy root timer icon position migration still applies")
            Test.same(config.timerAlarmIconX, 67, "legacy root alarm icon position migration still applies")
        })

        var expanded = Profiles.expandedProfileByName(owner, "Legacy v839")
        Test.runCase("legacy full profile keeps explicit values and migrates aliases", function() {
            Test.check(!!expanded, "legacy full profile survives migration")
            Test.same(expanded.font, "Legacy v839 Font", "explicit legacy value survives")
            Test.deepSame(expanded.timerPresetDefaults, [2, 9, 21], "timer preset alias migrates before defaults fill missing keys")
            Test.same(expanded.timerIconOrder, "alarm-left", "legacy full profile receives current icon order")
            Test.same(expanded.timerIconX, 12, "legacy profile timer icon X migrates")
            Test.same(expanded.timerAlarmIconX, 67, "legacy profile alarm icon X migrates")
            Test.same(expanded.timerFinishedImageMargin, 23, "legacy profile image margin migrates")
            Test.same(expanded.mopidyShowMoveUpIcon, false, "legacy Mopidy move toggle maps to up icon")
            Test.same(expanded.mopidyShowMoveDownIcon, false, "legacy Mopidy move toggle maps to down icon")
        })

        Test.runCase("legacy full profile removes obsolete keys and migrates module geometry", function() {
            Test.check(!Object.prototype.hasOwnProperty.call(expanded, "timerPresets"), "old timer alias is removed")
            Test.check(!Object.prototype.hasOwnProperty.call(expanded, "mopidyShowMoveButtons"), "old Mopidy alias is removed")
            Test.check(!Object.prototype.hasOwnProperty.call(expanded, "playerControlIconSize"), "obsolete shared Player icon size is removed")
            Test.deepSame(expanded.geometry.mopidy, [330, 865, 300, 150], "legacy profile Mopidy default migrates like root geometry")
            Test.deepSame(expanded.geometry.topAppsCpu, [12, 20, 301, 96], "legacy Top Apps geometry splits into CPU")
            Test.deepSame(expanded.geometry.topAppsRam, [12, 121, 301, 96], "legacy Top Apps geometry splits into RAM")
            Test.same(expanded.modules.topAppsCpu, false, "legacy Top Apps toggle maps to CPU")
            Test.same(expanded.modules.topAppsRam, false, "legacy Top Apps toggle maps to RAM")
        })

        Test.runCase("modern full and sparse profiles avoid legacy value rewrites", function() {
            var modern = Schema.normalizeProfile({
                launcherItemRadius: 18, launcherTitleY: -12, launcherTitleColor: "#abcdef",
                timerIconOrder: "timer-left", timerIconX: 72, timerAlarmIconX: 14,
                geometry: { mopidy: [330, 865, 300, 150] }, timerPresetDefaults: [4, 10, 25]
            }, false)
            Test.same(modern.launcherItemRadius, 18, "explicit modern launcher appearance survives")
            Test.same(modern.timerIconX, 72, "explicit modern icon position is not swapped")
            Test.same(modern.timerAlarmIconX, 14, "explicit modern alarm position remains intact")
            var sparse = Schema.normalizeProfile({
                timerPresets: [6, 12], timerIconX: 72, timerAlarmIconX: 14,
                geometry: { mopidy: [330, 730, 300, 150] }
            }, true)
            Test.deepSame(sparse.timerPresetDefaults, [6, 12], "sparse timer preset alias remains supported")
            Test.same(sparse.timerIconX, 72, "sparse profile does not receive full-snapshot icon swap")
            Test.same(sparse.timerIconOrder, undefined, "missing sparse icon order remains inherited")
            Test.deepSame(sparse.geometry.mopidy, [330, 730, 300, 150], "intentional sparse geometry remains unchanged")
        })

        Test.finish("settings-profile-legacy-schema-matrix", 5)
    }
}
