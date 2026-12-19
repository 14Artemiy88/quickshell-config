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
            moduleFrames: { time: true, player: true, mopidy: true, topAppsCpu: true, topAppsRam: true },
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
                moduleFrames: { time: true, player: true, mopidy: true, topAppsCpu: true, topAppsRam: true },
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
            settingsSchemaVersion: 1,
            moduleFrames: { time: false, topApps: false, player: true },
            moduleBackgrounds: { topApps: false, player: true },
            moduleMonitors: { topApps: "Legacy-Monitor" },
            geometry: { topApps: [12, 20, 301, 198], mopidy: [330, 730, 300, 150] },
            timerPresets: [3, 8, 14], timerIconX: 67, timerAlarmIconX: 12, timerFinishedImageTopMargin: 19,
            playerTimeX: 14, playerTimeRightPadding: 22,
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
            Test.same(config.playerTimeX, -8, "legacy root Player time padding is folded into X")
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

        Test.runCase("OSD transition profile normalization preserves existing settings", function() {
            var legacyFull = Schema.normalizeProfile({
                fontSize: 17,
                volumeOsdShowAnimationStyle: "slideLeft",
                volumeOsdHideAnimationStyle: "slideDown",
                playerOsdShowAnimationStyle: "none",
                playerOsdHideAnimationStyle: "fade",
                notificationsDndOsdShowAnimationStyle: "slideUp",
                notificationsDndOsdHideAnimationStyle: "slideRight"
            }, false)
            Test.same(legacyFull.fontSize, 17, "unrelated legacy profile setting survives normalization")
            Test.same(legacyFull.volumeOsdShowAnimationStyle, "slideLeft", "volume show transition survives")
            Test.same(legacyFull.volumeOsdHideAnimationStyle, "slideDown", "volume hide transition survives")
            Test.same(legacyFull.playerOsdShowAnimationStyle, "none", "player show transition survives")
            Test.same(legacyFull.playerOsdHideAnimationStyle, "fade", "player hide transition survives")
            Test.same(legacyFull.notificationsDndOsdShowAnimationStyle, "slideUp", "DND show transition survives")
            Test.same(legacyFull.notificationsDndOsdHideAnimationStyle, "slideRight", "DND hide transition survives")

            var sparse = Schema.normalizeProfile({ fontSize: 19, volumeOsdShowAnimationStyle: "slideRight" }, true)
            Test.same(sparse.fontSize, 19, "sparse unrelated setting survives normalization")
            Test.same(sparse.volumeOsdShowAnimationStyle, "slideRight", "sparse OSD transition survives normalization")
            Test.check(!Object.prototype.hasOwnProperty.call(sparse, "playerOsdShowAnimationStyle"),
                       "missing sparse transition keys remain inherited")
        })

        Test.runCase("Player remaining-time right padding migrates into X without changing placement", function() {
            var oldFull = Schema.normalizeProfile({ playerTimeX: 14, playerTimeRightPadding: 22 }, false)
            Test.same(oldFull.playerTimeX, -8, "legacy full profile folds right padding into X")
            Test.check(!Object.prototype.hasOwnProperty.call(oldFull, "playerTimeRightPadding"),
                       "legacy full profile drops the obsolete right-padding key")

            var oldSparse = Schema.normalizeProfile({ playerTimeX: -4, playerTimeRightPadding: 7 }, true)
            Test.same(oldSparse.playerTimeX, -11, "legacy sparse profile preserves the combined horizontal shift")
            Test.check(!Object.prototype.hasOwnProperty.call(oldSparse, "playerTimeRightPadding"),
                       "legacy sparse profile drops the obsolete right-padding key")

            var migrationOwner = createOwner()
            migrationOwner.profileStorageFormat = "sparse-v1"
            var migratedOverrideSnapshot = Profiles.expandStoredSettings(migrationOwner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                profileStorageFormat: "sparse-v1",
                activeProfile: "Work",
                profiles: { Work: { playerTimeX: 12, playerTimeRightPadding: 20 } },
                profileOverrides: { playerTimeX: 4 },
                customThemes: {}
            })
            Test.same(migratedOverrideSnapshot.playerTimeX, -16,
                      "an explicit X override also inherits the old active-profile padding")
            Test.same(migrationOwner.resetOverrides.playerTimeX, -16,
                      "the reset/dirty override cache receives the migrated X value")
            Test.check(!Object.prototype.hasOwnProperty.call(migrationOwner.resetOverrides, "playerTimeRightPadding"),
                       "the reset/dirty override cache drops the obsolete key")
            Test.same(migrationOwner.profileMigrationPending, true,
                      "one-time profile migration schedules a settings rewrite")
        })

        Test.runCase("malformed sparse profile entries are removed before schema migration", function() {
            var malformedOwner = createOwner()
            malformedOwner.profileStorageFormat = "sparse-v1"
            malformedOwner.profileMigrationPending = false
            var malformedSnapshot = Profiles.expandStoredSettings(malformedOwner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                settingsSchemaVersion: 2,
                profileStorageFormat: "sparse-v1",
                activeProfile: "BrokenNull",
                profiles: {
                    Work: { fontSize: 18 },
                    BrokenNull: null,
                    BrokenArray: [],
                    BrokenScalar: "not-a-profile"
                },
                profileOverrides: { fontSize: 19 },
                customThemes: {}
            })
            Test.deepSame(Object.keys(malformedSnapshot.profiles).sort(), ["Work"],
                          "only valid object profiles survive sparse catalog normalization")
            Test.same(malformedSnapshot.activeProfile, "",
                      "an invalid active profile is cleared rather than crashing startup")
            Test.same(malformedSnapshot.fontSize, 19,
                      "global sparse overrides still apply after an invalid active profile is removed")
            Test.same(malformedOwner.profileMigrationPending, true,
                      "removing malformed catalog entries schedules a canonical writeback")
            malformedOwner.profiles = malformedSnapshot.profiles
            Test.same(Profiles.expandedProfileByName(malformedOwner, "Work").fontSize, 18,
                      "valid sibling profiles remain loadable")

            var malformedContainerOwner = createOwner()
            malformedContainerOwner.profileStorageFormat = "sparse-v1"
            malformedContainerOwner.profileMigrationPending = false
            var malformedContainerSnapshot = Profiles.expandStoredSettings(malformedContainerOwner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                settingsSchemaVersion: 2,
                profileStorageFormat: "sparse-v1",
                profiles: ["not", "a", "profile-map"],
                profileOverrides: { fontSize: 21 },
                customThemes: {}
            })
            Test.deepSame(Object.keys(malformedContainerSnapshot.profiles), [],
                          "a non-object profile catalog is normalized to an empty catalog")
            Test.same(malformedContainerOwner.profileMigrationPending, true,
                      "a malformed catalog container also schedules canonical writeback")
            Test.same(malformedContainerSnapshot.fontSize, 21,
                      "settings overrides survive malformed catalog-container recovery")

            var mixedOwner = createOwner()
            mixedOwner.profileStorageFormat = "sparse-v1"
            mixedOwner.profileMigrationPending = false
            var mixedSnapshot = Profiles.expandStoredSettings(mixedOwner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                settingsSchemaVersion: 2,
                profileStorageFormat: "sparse-v1",
                activeProfile: "Work",
                profiles: { Work: { fontSize: 18 }, Broken: null },
                profileOverrides: {},
                customThemes: {}
            })
            Test.same(mixedSnapshot.activeProfile, "Work",
                      "a valid active profile remains selected while malformed siblings are removed")
            Test.same(mixedSnapshot.profileStorageFormat, "sparse-v1",
                      "catalog sanitation preserves the sparse storage format")
            var cleanOwner = createOwner()
            cleanOwner.profileStorageFormat = "sparse-v1"
            cleanOwner.profileMigrationPending = false
            Profiles.expandStoredSettings(cleanOwner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                settingsSchemaVersion: 2,
                profileStorageFormat: "sparse-v1",
                activeProfile: "Work",
                profiles: mixedSnapshot.profiles,
                profileOverrides: {},
                customThemes: {}
            })
            Test.same(cleanOwner.profileMigrationPending, false,
                      "a second load of the sanitized catalog does not schedule another migration")

            var malformedOverridesOwner = createOwner()
            malformedOverridesOwner.profileStorageFormat = "sparse-v1"
            malformedOverridesOwner.profileMigrationPending = false
            var malformedOverridesSnapshot = Profiles.expandStoredSettings(malformedOverridesOwner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                settingsSchemaVersion: 2,
                profileStorageFormat: "sparse-v1",
                activeProfile: "Work",
                profiles: { Work: { fontSize: 18 } },
                profileOverrides: ["invalid", "override-map"],
                customThemes: {}
            })
            Test.same(malformedOverridesSnapshot.fontSize, 18,
                      "malformed overrides are ignored without damaging the active profile")
            Test.same(malformedOverridesOwner.profileMigrationPending, true,
                      "a malformed override container schedules canonical writeback")
            Test.deepSame(malformedOverridesOwner.resetOverrides, {},
                          "reset cache is rebuilt from the sanitized override map")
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

        Test.runCase("v1781 sparse settings restore the Clock frame in root and every profile", function() {
            var sparseOwner = createOwner()
            sparseOwner.profileStorageFormat = "sparse-v1"
            sparseOwner.moduleFrames.time = false
            var sparseConfig = Object.assign({}, Themes.palette("14 Theme", {}), JSON.parse(JSON.stringify(Defaults.defaultConfig)))
            sparseConfig.normalizeAnimationProfile = function(value) { return Profiles.normalizeAnimationProfileValue(value) }
            var storedSparseSnapshot = {
                settingsPersistenceFormat: "profile-overrides-v1",
                settingsSchemaVersion: 1,
                profileStorageFormat: "sparse-v1",
                activeProfile: "Work",
                profiles: {
                    Work: { moduleFrames: { time: false }, clockDateOffsetX: 19 },
                    Other: { moduleFrames: { time: false } }
                },
                profileOverrides: { moduleFrames: { time: false } },
                customThemes: {}
            }
            var sparseSnapshot = Profiles.expandStoredSettings(sparseOwner, storedSparseSnapshot)
            Test.same(sparseSnapshot.settingsSchemaVersion, 1, "disk schema version passes through sparse expansion")
            Test.same(sparseOwner.resetOverrides.moduleFrames.time, false,
                      "v1781 frame override is present before ApplyState migration")
            Apply.applyObject(sparseOwner, sparseConfig, sparseSnapshot, Metadata.moduleNames,
                              Metadata.defaultModuleFrames, Metadata.defaultModuleBackgrounds,
                              Metadata.colorNames, Metadata.defaultModuleBlurEnabled)
            Test.same(sparseOwner.moduleFrames.time, true, "root Clock frame is restored from v1781's forced false value")
            Test.same(Profiles.expandedProfileByName(sparseOwner, "Work").moduleFrames.time, true,
                      "active sparse profile restores the Clock frame")
            Test.same(Profiles.expandedProfileByName(sparseOwner, "Other").moduleFrames.time, true,
                      "inactive sparse profiles restore the Clock frame too")
            Test.same(Profiles.expandedProfileByName(sparseOwner, "Work").clockDateOffsetX, 19,
                      "Clock text-position override is preserved during migration")
            Test.same(sparseOwner.resetOverrides.moduleFrames, undefined,
                      "the forced frame override is cleared from the dirty-state cache")
            Test.same(sparseOwner.profileMigrationPending, true, "one-time schema migration schedules a new settings save")
        })

        Test.finish("settings-profile-legacy-schema-matrix", 9)
    }
}
