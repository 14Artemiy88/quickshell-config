import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationTimeout.js" as NotificationTimeout
import "../../../js/osd/OsdTimeoutIndicator.js" as OsdTimeoutIndicator
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../../../js/settings/SettingsProfiles.js" as SettingsProfiles
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../../../js/settings/SettingsResets.js" as SettingsResets
import "../../../js/settings/SettingsDefaults.js" as SettingsDefaults
import "../../../js/settings/SettingsApplyBehaviour.js" as SettingsApplyBehaviour
import "../../../js/AnimationCurves.js" as AnimationCurves
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: osdRuntime; path: Qt.resolvedUrl("../../../components/osd/SystemOsd.qml"); blockLoading: true; printErrors: false }
    FileView { id: osdPage; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsOsdSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: osdIndicatorGroup; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsOsdTimeoutIndicatorGroup.qml"); blockLoading: true; printErrors: false }
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaultsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: persistenceSource; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("OSD timeout progress math follows each presentation's own duration", function() {
            Test.close(NotificationTimeout.remainingFraction(0, 1400), 1, 1e-9, "volume OSD starts full")
            Test.close(NotificationTimeout.remainingFraction(700, 1400), 0.5, 1e-9, "volume OSD reaches half after half its duration")
            Test.close(NotificationTimeout.remainingFraction(1600, 3200), 0.5, 1e-9, "media OSD uses its own duration")
            Test.close(NotificationTimeout.remainingFraction(900, 1800), 0.5, 1e-9, "DND OSD uses its own duration")
            Test.same(NotificationTimeout.elapsedDelta(100, 250), 150, "progress uses measured elapsed time")
            Test.same(NotificationTimeout.elapsedDelta(250, 100), 0, "backwards clock samples do not reverse progress")
            var runtime = osdRuntime.text()
            Test.includesText(runtime, "root.restartTimeoutCountdown()", "all show handlers restart the countdown")
            Test.includesText(runtime, "Timer {\n        id: timeoutIndicatorTimer", "visible OSD has a countdown accumulator")
            Test.includesText(runtime, "interval: root.timeoutIndicatorEnabled ? 16 : 100", "indicator cadence follows the active presentation's setting")
            Test.includesText(runtime, 'root.presentationMode === "media" ? Config.playerOsdShowTimeoutIndicator', "media selects Player indicator settings with a reactive Config reference")
            Test.includesText(runtime, 'root.presentationMode === "dnd" ? Config.notificationsDndOsdShowTimeoutIndicator', "DND selects its own indicator settings with a reactive Config reference")
            Test.includesText(runtime, 'Config.volumeOsdShowTimeoutIndicator', "Volume selects its own indicator settings")
            Test.same(runtime.indexOf("Config[root.timeoutIndicatorPrefix"), -1, "runtime avoids dynamic Config indexing for indicator enable state")
        })

        Test.runCase("legacy shared indicator values migrate to each mode without overriding explicit values", function() {
            var legacyFull = SettingsSchema.normalizeProfile({
                osdShowTimeoutIndicator: true, osdTimeoutIndicatorColor: "#AABBCC",
                osdTimeoutIndicatorStyle: "border", osdTimeoutIndicatorDirection: "counterclockwise",
                volumeOsdShowTimeoutIndicator: false, volumeOsdTimeoutIndicatorColor: "#112233"
            }, false)
            Test.same(legacyFull.volumeOsdShowTimeoutIndicator, false, "explicit Volume value wins over legacy shared value")
            Test.same(legacyFull.volumeOsdTimeoutIndicatorColor, "#112233", "explicit Volume color wins")
            Test.same(legacyFull.playerOsdShowTimeoutIndicator, true, "legacy enable migrates to Player")
            Test.same(legacyFull.playerOsdTimeoutIndicatorColor, "#aabbcc", "legacy color migrates to Player")
            Test.same(legacyFull.notificationsDndOsdTimeoutIndicatorStyle, "border", "legacy style migrates to DND")
            Test.same(legacyFull.notificationsDndOsdTimeoutIndicatorDirection, "counterclockwise", "legacy direction migrates to DND")
            Test.same(Object.prototype.hasOwnProperty.call(legacyFull, "osdShowTimeoutIndicator"), false, "legacy keys are removed after migration")

            var sparseEmpty = SettingsSchema.normalizeProfile({}, true)
            var allKeys = [
                "volumeOsdShowTimeoutIndicator", "volumeOsdTimeoutIndicatorColor", "volumeOsdTimeoutIndicatorStyle", "volumeOsdTimeoutIndicatorDirection",
                "playerOsdShowTimeoutIndicator", "playerOsdTimeoutIndicatorColor", "playerOsdTimeoutIndicatorStyle", "playerOsdTimeoutIndicatorDirection",
                "notificationsDndOsdShowTimeoutIndicator", "notificationsDndOsdTimeoutIndicatorColor", "notificationsDndOsdTimeoutIndicatorStyle", "notificationsDndOsdTimeoutIndicatorDirection"
            ]
            for (var i = 0; i < allKeys.length; ++i)
                Test.same(Object.prototype.hasOwnProperty.call(sparseEmpty, allKeys[i]), false, "empty sparse profile omits " + allKeys[i])

            var sparseLegacy = SettingsSchema.normalizeProfile({
                osdShowTimeoutIndicator: true, osdTimeoutIndicatorStyle: "border",
                playerOsdShowTimeoutIndicator: false
            }, true)
            Test.same(sparseLegacy.volumeOsdShowTimeoutIndicator, true, "legacy value migrates to Volume")
            Test.same(sparseLegacy.playerOsdShowTimeoutIndicator, false, "explicit Player override remains independent")
            Test.same(sparseLegacy.notificationsDndOsdTimeoutIndicatorStyle, "border", "legacy style migrates to DND")
            Test.same(Object.prototype.hasOwnProperty.call(sparseLegacy, "osdShowTimeoutIndicator"), false, "sparse migration removes shared legacy key")

            var invalid = SettingsSchema.normalizeProfile({
                volumeOsdTimeoutIndicatorColor: "not-a-color", playerOsdTimeoutIndicatorStyle: "diagonal",
                notificationsDndOsdTimeoutIndicatorDirection: "sideways"
            }, false)
            Test.same(invalid.volumeOsdTimeoutIndicatorColor, "", "invalid Volume color falls back to inherited accent")
            Test.same(invalid.playerOsdTimeoutIndicatorStyle, "bar", "invalid Player style falls back to bar")
            Test.same(invalid.notificationsDndOsdTimeoutIndicatorDirection, "clockwise", "invalid DND direction falls back clockwise")
        })

        Test.runCase("legacy persisted settings and profiles migrate to independent presentation settings", function() {
            var stored = {
                osdShowTimeoutIndicator: true, osdTimeoutIndicatorColor: "#aabbcc",
                osdTimeoutIndicatorStyle: "border", osdTimeoutIndicatorDirection: "counterclockwise"
            }
            Test.check(SettingsProfiles.migrateLegacyOsdTimeoutIndicatorSettings(stored), "legacy root values migrate")
            Test.same(stored.volumeOsdShowTimeoutIndicator, true, "root migration enables Volume")
            Test.same(stored.playerOsdShowTimeoutIndicator, true, "root migration enables Player")
            Test.same(stored.notificationsDndOsdShowTimeoutIndicator, true, "root migration enables DND")
            Test.same(stored.osdTimeoutIndicatorColor, undefined, "legacy key is removed")

            var explicit = { osdShowTimeoutIndicator: true, playerOsdShowTimeoutIndicator: false }
            SettingsProfiles.migrateLegacyOsdTimeoutIndicatorSettings(explicit)
            Test.same(explicit.volumeOsdShowTimeoutIndicator, true, "legacy setting fills missing Volume field")
            Test.same(explicit.playerOsdShowTimeoutIndicator, false, "explicit Player field remains unchanged")
            Test.same(explicit.notificationsDndOsdShowTimeoutIndicator, true, "legacy setting fills missing DND field")

            var profileDefaults = {
                volumeOsdShowTimeoutIndicator: false, volumeOsdTimeoutIndicatorColor: "", volumeOsdTimeoutIndicatorStyle: "bar", volumeOsdTimeoutIndicatorDirection: "clockwise",
                playerOsdShowTimeoutIndicator: false, playerOsdTimeoutIndicatorColor: "", playerOsdTimeoutIndicatorStyle: "bar", playerOsdTimeoutIndicatorDirection: "clockwise",
                notificationsDndOsdShowTimeoutIndicator: false, notificationsDndOsdTimeoutIndicatorColor: "", notificationsDndOsdTimeoutIndicatorStyle: "bar", notificationsDndOsdTimeoutIndicatorDirection: "clockwise", notificationsDndOsdTimeoutBackgroundMode: "fade", notificationsDndOsdTimeoutBackgroundDirection: "left-to-right"
            }
            var migrationOwner = { profileDefaults: profileDefaults, profileMigrationPending: false, resetOverrides: {} }
            var expanded = SettingsProfiles.expandStoredSettings(migrationOwner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                profileStorageFormat: "sparse-v1",
                settingsSchemaVersion: 3,
                activeProfile: "Daily",
                profiles: { Daily: {
                    volumeOsdShowTimeoutIndicator: true,
                    playerOsdShowTimeoutIndicator: false,
                    playerOsdTimeoutIndicatorStyle: "border"
                } },
                profileOverrides: {},
                osdShowTimeoutIndicator: false,
                osdTimeoutIndicatorStyle: "bar"
            })
            Test.same(expanded.volumeOsdShowTimeoutIndicator, true, "root legacy value cannot overwrite explicit active-profile Volume setting")
            Test.same(expanded.playerOsdShowTimeoutIndicator, false, "root legacy value cannot overwrite explicit active-profile Player setting")
            Test.same(expanded.playerOsdTimeoutIndicatorStyle, "border", "root legacy style cannot overwrite explicit active-profile Player style")
            Test.same(expanded.notificationsDndOsdShowTimeoutIndicator, false, "root legacy value fills only the missing active-profile DND setting")
            Test.same(expanded.notificationsDndOsdTimeoutIndicatorStyle, "bar", "root legacy style fills only the missing DND style")
            Test.same(expanded.osdShowTimeoutIndicator, undefined, "expanded settings no longer expose the obsolete shared key")
            Test.same(migrationOwner.profileMigrationPending, true, "root legacy migration schedules a canonical rewrite")

            var overrideOwner = { profileDefaults: profileDefaults, profileMigrationPending: false, resetOverrides: {} }
            var expandedOverrides = SettingsProfiles.expandStoredSettings(overrideOwner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                profileStorageFormat: "sparse-v1",
                settingsSchemaVersion: 3,
                activeProfile: "Daily",
                profiles: { Daily: {} },
                profileOverrides: { playerOsdShowTimeoutIndicator: true },
                osdShowTimeoutIndicator: false
            })
            Test.same(expandedOverrides.volumeOsdShowTimeoutIndicator, false, "legacy root fallback fills Volume")
            Test.same(expandedOverrides.playerOsdShowTimeoutIndicator, true, "typed profile override wins over legacy root fallback")
            Test.same(expandedOverrides.notificationsDndOsdShowTimeoutIndicator, false, "legacy root fallback fills DND")
        })

        Test.runCase("OSD modes load, serialize and own only their respective indicator fields", function() {
            var config = { normalizeAnimationProfile: AnimationCurves.normalizeProfile }
            SettingsApplyBehaviour.apply(config, {
                volumeOsdShowTimeoutIndicator: true, volumeOsdTimeoutIndicatorColor: "#AABBCC",
                volumeOsdTimeoutIndicatorStyle: "background", volumeOsdTimeoutIndicatorDirection: "counterclockwise",
                volumeOsdTimeoutBackgroundMode: "shrink", volumeOsdTimeoutBackgroundDirection: "bottom-to-top",
                playerOsdShowTimeoutIndicator: false, playerOsdTimeoutIndicatorColor: "#112233",
                playerOsdTimeoutIndicatorStyle: "bar", playerOsdTimeoutIndicatorDirection: "clockwise",
                playerOsdTimeoutBackgroundMode: "fade", playerOsdTimeoutBackgroundDirection: "right-to-left",
                notificationsDndOsdShowTimeoutIndicator: true, notificationsDndOsdTimeoutIndicatorColor: "#445566",
                notificationsDndOsdTimeoutIndicatorStyle: "border", notificationsDndOsdTimeoutIndicatorDirection: "clockwise",
                notificationsDndOsdTimeoutBackgroundMode: "shrink", notificationsDndOsdTimeoutBackgroundDirection: "top-to-bottom",
                volumeOsdIntegrateWithNotifications: true, playerOsdIntegrateWithNotifications: false,
                notificationsDndOsdIntegrateWithNotifications: true,
                playerOsdFallbackIcon: "", playerOsdFallbackIconSize: 40, playerOsdFallbackIconColor: "#A1B2C3",
                playerOsdFallbackIconX: 12, playerOsdFallbackIconY: -7, playerOsdFallbackIconEnabled: false
            })
            Test.same(config.volumeOsdShowTimeoutIndicator, true, "Volume enable loads")
            Test.same(config.volumeOsdTimeoutIndicatorColor, "#aabbcc", "Volume color loads canonicalized")
            Test.same(config.volumeOsdTimeoutIndicatorStyle, "background", "Volume Background style survives profile application")
            Test.same(config.volumeOsdTimeoutBackgroundMode, "shrink", "Volume OSD background mode loads")
            Test.same(config.volumeOsdTimeoutBackgroundDirection, "bottom-to-top", "Volume OSD background direction loads")
            Test.same(config.playerOsdShowTimeoutIndicator, false, "Player enable remains independent")
            Test.same(config.playerOsdTimeoutBackgroundMode, "fade", "Player OSD fade mode loads independently")
            Test.same(config.playerOsdTimeoutBackgroundDirection, "right-to-left", "Player OSD background direction loads independently")
            Test.same(config.playerOsdTimeoutIndicatorColor, "#112233", "Player color remains independent")
            Test.same(config.notificationsDndOsdShowTimeoutIndicator, true, "DND enable loads independently")
            Test.same(config.notificationsDndOsdTimeoutIndicatorColor, "#445566", "DND color loads independently")
            Test.same(config.notificationsDndOsdTimeoutBackgroundMode, "shrink", "DND OSD background mode loads independently")
            Test.same(config.notificationsDndOsdTimeoutBackgroundDirection, "top-to-bottom", "DND OSD background direction loads independently")
            Test.same(config.playerOsdFallbackIcon, "", "Player OSD fallback Glyph loads")
            Test.same(config.playerOsdFallbackIconSize, 40, "Player OSD fallback size loads")
            Test.same(config.playerOsdFallbackIconColor, "#a1b2c3", "Player OSD fallback color is normalized")
            Test.same(config.playerOsdFallbackIconX, 12, "Player OSD fallback X loads")
            Test.same(config.playerOsdFallbackIconY, -7, "Player OSD fallback Y loads")
            Test.same(config.playerOsdFallbackIconEnabled, false, "Player OSD fallback visibility loads")
            Test.same(config.volumeOsdIntegrateWithNotifications, true, "Volume integration loads independently")
            Test.same(config.playerOsdIntegrateWithNotifications, false, "Player integration loads independently")
            Test.same(config.notificationsDndOsdIntegrateWithNotifications, true, "DND integration loads independently")

            var isolatedConfig = { normalizeAnimationProfile: AnimationCurves.normalizeProfile }
            SettingsApplyBehaviour.apply(isolatedConfig, {
                volumeOsdShowTimeoutIndicator: true,
                volumeOsdTimeoutIndicatorStyle: "border"
            })
            Test.same(isolatedConfig.volumeOsdShowTimeoutIndicator, true, "changing Volume enable applies to Volume")
            Test.same(isolatedConfig.volumeOsdTimeoutIndicatorStyle, "border", "changing Volume style applies to Volume")
            SettingsApplyBehaviour.apply(isolatedConfig, { volumeOsdTimeoutIndicatorStyle: "background" })
            Test.same(isolatedConfig.volumeOsdTimeoutIndicatorStyle, "background", "Background style is not silently rewritten to Bar")
            SettingsApplyBehaviour.apply(isolatedConfig, { volumeOsdTimeoutBackgroundMode: "shrink", volumeOsdTimeoutBackgroundDirection: "right-to-left" })
            Test.same(isolatedConfig.volumeOsdTimeoutBackgroundMode, "shrink", "Volume applies the selected shrinking background mode")
            Test.same(isolatedConfig.volumeOsdTimeoutBackgroundDirection, "right-to-left", "Volume applies the selected background direction")
            Test.same(isolatedConfig.playerOsdShowTimeoutIndicator, undefined, "Volume changes do not create or alter Player values")
            Test.same(isolatedConfig.notificationsDndOsdShowTimeoutIndicator, undefined, "Volume changes do not create or alter DND values")
            SettingsApplyBehaviour.apply(isolatedConfig, { playerOsdShowTimeoutIndicator: true })
            Test.same(isolatedConfig.volumeOsdShowTimeoutIndicator, true, "subsequent Player change preserves Volume")
            Test.same(isolatedConfig.playerOsdShowTimeoutIndicator, true, "Player changes apply independently")
            Test.same(isolatedConfig.notificationsDndOsdShowTimeoutIndicator, undefined, "Player changes do not create or alter DND values")

            SettingsApplyBehaviour.apply(config, { osdShowTimeoutIndicator: true, osdTimeoutIndicatorStyle: "border" })
            Test.same(config.volumeOsdShowTimeoutIndicator, true, "legacy apply populates Volume")
            Test.same(config.playerOsdShowTimeoutIndicator, true, "legacy apply populates Player")
            Test.same(config.notificationsDndOsdShowTimeoutIndicator, true, "legacy apply populates DND")

            var legacyIntegrationConfig = {}
            SettingsApplyBehaviour.apply(legacyIntegrationConfig, {
                osdIntegrateWithNotifications: true,
                playerOsdIntegrateWithNotifications: false
            })
            Test.same(legacyIntegrationConfig.volumeOsdIntegrateWithNotifications, true, "legacy apply populates missing Volume integration")
            Test.same(legacyIntegrationConfig.playerOsdIntegrateWithNotifications, false, "legacy apply preserves explicit Player integration")
            Test.same(legacyIntegrationConfig.notificationsDndOsdIntegrateWithNotifications, true, "legacy apply populates missing DND integration")

            var prefixes = ["volumeOsd", "playerOsd", "notificationsDndOsd"]
            var suffixes = ["ShowTimeoutIndicator", "TimeoutIndicatorColor", "TimeoutIndicatorStyle", "TimeoutIndicatorDirection", "TimeoutBackgroundMode", "TimeoutBackgroundDirection"]
            for (var pi = 0; pi < prefixes.length; ++pi) {
                var expectedSubtab = prefixes[pi]
                var spec = SettingsSubTabScopes.changeSpec("osd", pi)
                var json = JSON.stringify(spec)
                for (var si = 0; si < suffixes.length; ++si) {
                    var ownedKey = prefixes[pi] + suffixes[si]
                    Test.check(json.indexOf(ownedKey) >= 0, expectedSubtab + " scope owns " + ownedKey)
                    Test.same(SettingsProfiles.profileSavePathMatches({}, "osd", null, [ownedKey]), true, "OSD page owns " + ownedKey)
                    Test.same(SettingsProfiles.profileSavePathMatches({}, "notifications", null, [ownedKey]), false, "Notifications page does not own " + ownedKey)
                }
                for (var other = 0; other < prefixes.length; ++other) {
                    if (other === pi) continue
                    Test.same(json.indexOf(prefixes[other] + "ShowTimeoutIndicator") >= 0, false, expectedSubtab + " excludes other mode " + prefixes[other])
                }
            }
            var integrationKeys = [
                "volumeOsdIntegrateWithNotifications",
                "playerOsdIntegrateWithNotifications",
                "notificationsDndOsdIntegrateWithNotifications"
            ]
            for (var integrationIndex = 0; integrationIndex < integrationKeys.length; ++integrationIndex) {
                var integrationKey = integrationKeys[integrationIndex]
                var integrationScope = JSON.stringify(SettingsSubTabScopes.changeSpec("osd", integrationIndex))
                Test.check(integrationScope.indexOf(integrationKey) >= 0, prefixes[integrationIndex] + " subtab owns its integration toggle")
                Test.same(SettingsProfiles.profileSavePathMatches({}, "osd", null, [integrationKey]), true, "OSD page Save owns " + integrationKey)
                Test.same(SettingsProfiles.profileSavePathMatches({}, "notifications", null, [integrationKey]), false, "Notifications page does not own " + integrationKey)
            }

            var snapshotOwner = { moduleNames: [], colorNames: [], weatherToken: "" }
            var snapshot = Persistence.snapshotObject(snapshotOwner, config)
            Test.same(snapshot.volumeOsdShowTimeoutIndicator, true, "profile snapshot serializes Volume enable")
            Test.same(snapshot.playerOsdTimeoutIndicatorColor, "#112233", "profile snapshot serializes Player color")
            Test.same(snapshot.notificationsDndOsdTimeoutIndicatorColor, "#445566", "profile snapshot serializes DND color")
            Test.same(snapshot.volumeOsdTimeoutBackgroundMode, "shrink", "profile snapshot serializes Volume background mode")
            Test.same(snapshot.volumeOsdTimeoutBackgroundDirection, "bottom-to-top", "profile snapshot serializes Volume background direction")
            Test.same(snapshot.playerOsdTimeoutBackgroundMode, "fade", "profile snapshot serializes Player background mode")
            Test.same(snapshot.playerOsdTimeoutBackgroundDirection, "right-to-left", "profile snapshot serializes Player background direction")
            Test.same(snapshot.notificationsDndOsdTimeoutBackgroundMode, "shrink", "profile snapshot serializes DND background mode")
            Test.same(snapshot.notificationsDndOsdTimeoutBackgroundDirection, "top-to-bottom", "profile snapshot serializes DND background direction")
            Test.same(snapshot.playerOsdFallbackIcon, "", "profile snapshot serializes Player fallback Glyph")
            Test.same(snapshot.playerOsdFallbackIconSize, 40, "profile snapshot serializes Player fallback size")
            Test.same(snapshot.playerOsdFallbackIconColor, "#a1b2c3", "profile snapshot serializes Player fallback color")
            Test.same(snapshot.playerOsdFallbackIconX, 12, "profile snapshot serializes Player fallback X")
            Test.same(snapshot.playerOsdFallbackIconY, -7, "profile snapshot serializes Player fallback Y")
            Test.same(snapshot.playerOsdFallbackIconEnabled, false, "profile snapshot serializes Player fallback visibility")
            Test.same(snapshot.volumeOsdIntegrateWithNotifications, true, "profile snapshot serializes Volume integration independently")
            Test.same(snapshot.playerOsdIntegrateWithNotifications, false, "profile snapshot serializes Player integration independently")
            Test.same(snapshot.notificationsDndOsdIntegrateWithNotifications, true, "profile snapshot serializes DND integration independently")
            Test.same(snapshot.osdIntegrateWithNotifications, undefined, "profile snapshot no longer writes shared legacy integration")
            Test.same(snapshot.osdShowTimeoutIndicator, undefined, "profile snapshot no longer writes shared legacy fields")
        })

        Test.runCase("OSD reset restores each presentation's indicator preferences independently", function() {
            var config = {
                volumeOsdCompactMode: false, playerOsdCompactMode: true, notificationsDndOsdCompactMode: false,
                volumeOsdEnabled: false, volumeOsdHideDelay: 2000, volumeOsdAnimationDuration: 180, animationVolumeOsdMorphProfile: "ease-out",
                playerOsdEnabled: true, playerOsdHideDelay: 3200, playerOsdAnimationDuration: 220, animationPlayerOsdMorphProfile: "ease-out",
                notificationsDndOsdEnabled: true, notificationsDndOsdHideDelay: 1800, notificationsDndOsdAnimationDuration: 180, animationNotificationsDndOsdMorphProfile: "ease-out",
                volumeOsdIntegrateWithNotifications: true, playerOsdIntegrateWithNotifications: false, notificationsDndOsdIntegrateWithNotifications: true,
                volumeOsdShowTimeoutIndicator: false, volumeOsdTimeoutIndicatorColor: "", volumeOsdTimeoutIndicatorStyle: "bar", volumeOsdTimeoutIndicatorDirection: "clockwise", volumeOsdTimeoutBackgroundMode: "fade", volumeOsdTimeoutBackgroundDirection: "left-to-right",
                playerOsdShowTimeoutIndicator: true, playerOsdTimeoutIndicatorColor: "#111111", playerOsdTimeoutIndicatorStyle: "bar", playerOsdTimeoutIndicatorDirection: "clockwise", playerOsdTimeoutBackgroundMode: "fade", playerOsdTimeoutBackgroundDirection: "left-to-right",
                playerOsdFallbackIcon: "old-current", playerOsdFallbackIconSize: 14, playerOsdFallbackIconColor: "#111111", playerOsdFallbackIconX: -5, playerOsdFallbackIconY: 6, playerOsdFallbackIconEnabled: false,
                notificationsDndOsdShowTimeoutIndicator: false, notificationsDndOsdTimeoutIndicatorColor: "", notificationsDndOsdTimeoutIndicatorStyle: "bar", notificationsDndOsdTimeoutIndicatorDirection: "clockwise"
            }
            var savedProfile = {
                volumeOsdEnabled: true,
                volumeOsdShowTimeoutIndicator: true, volumeOsdTimeoutIndicatorColor: "#123456", volumeOsdTimeoutIndicatorStyle: "border", volumeOsdTimeoutIndicatorDirection: "counterclockwise", volumeOsdTimeoutBackgroundMode: "shrink", volumeOsdTimeoutBackgroundDirection: "right-to-left",
                playerOsdShowTimeoutIndicator: false, playerOsdTimeoutIndicatorColor: "#654321", playerOsdTimeoutIndicatorStyle: "bar", playerOsdTimeoutIndicatorDirection: "clockwise", playerOsdTimeoutBackgroundMode: "fade", playerOsdTimeoutBackgroundDirection: "top-to-bottom",
                playerOsdFallbackIcon: "profile-glyph", playerOsdFallbackIconSize: 36, playerOsdFallbackIconColor: "#abcdef", playerOsdFallbackIconX: 8, playerOsdFallbackIconY: -4, playerOsdFallbackIconEnabled: true,
                notificationsDndOsdShowTimeoutIndicator: true, notificationsDndOsdTimeoutIndicatorColor: "#778899", notificationsDndOsdTimeoutIndicatorStyle: "border", notificationsDndOsdTimeoutIndicatorDirection: "clockwise", notificationsDndOsdTimeoutBackgroundMode: "shrink", notificationsDndOsdTimeoutBackgroundDirection: "bottom-to-top"
            }
            var owner = {
                activeProfile: "Daily", profiles: { Daily: savedProfile },
                defaultConfig: {
                    volumeOsdShowTimeoutIndicator: false, volumeOsdTimeoutIndicatorColor: "", volumeOsdTimeoutIndicatorStyle: "bar", volumeOsdTimeoutIndicatorDirection: "clockwise", volumeOsdTimeoutBackgroundMode: "fade", volumeOsdTimeoutBackgroundDirection: "left-to-right",
                    playerOsdShowTimeoutIndicator: false, playerOsdTimeoutIndicatorColor: "", playerOsdTimeoutIndicatorStyle: "bar", playerOsdTimeoutIndicatorDirection: "clockwise", playerOsdTimeoutBackgroundMode: "fade", playerOsdTimeoutBackgroundDirection: "left-to-right",
                    playerOsdFallbackIcon: "default-glyph", playerOsdFallbackIconSize: 28, playerOsdFallbackIconColor: "", playerOsdFallbackIconX: 0, playerOsdFallbackIconY: 0, playerOsdFallbackIconEnabled: true,
                    notificationsDndOsdShowTimeoutIndicator: false, notificationsDndOsdTimeoutIndicatorColor: "", notificationsDndOsdTimeoutIndicatorStyle: "bar", notificationsDndOsdTimeoutIndicatorDirection: "clockwise", notificationsDndOsdTimeoutBackgroundMode: "fade", notificationsDndOsdTimeoutBackgroundDirection: "left-to-right"
                },
                saveCount: 0, save: function() { this.saveCount++ }, resetUnavailable: function() {}
            }
            SettingsResets.resetOsdSettings(owner, config)
            Test.same(config.volumeOsdShowTimeoutIndicator, true, "Volume enable restores from profile")
            Test.same(config.volumeOsdTimeoutIndicatorColor, "#123456", "Volume color restores from profile")
            Test.same(config.volumeOsdTimeoutBackgroundMode, "shrink", "Volume background mode restores from profile")
            Test.same(config.volumeOsdTimeoutBackgroundDirection, "right-to-left", "Volume background direction restores from profile")
            Test.same(config.playerOsdTimeoutBackgroundDirection, "top-to-bottom", "Player background direction restores independently")
            Test.same(config.notificationsDndOsdTimeoutBackgroundDirection, "bottom-to-top", "DND background direction restores independently")
            Test.same(config.playerOsdShowTimeoutIndicator, false, "Player enable restores independently")
            Test.same(config.playerOsdTimeoutIndicatorColor, "#654321", "Player color restores independently")
            Test.same(config.notificationsDndOsdShowTimeoutIndicator, true, "DND enable restores independently")
            Test.same(config.notificationsDndOsdTimeoutIndicatorColor, "#778899", "DND color restores independently")
            Test.same(config.playerOsdFallbackIcon, "profile-glyph", "Player fallback Glyph restores from profile")
            Test.same(config.playerOsdFallbackIconSize, 36, "Player fallback size restores from profile")
            Test.same(config.playerOsdFallbackIconColor, "#abcdef", "Player fallback color restores from profile")
            Test.same(config.playerOsdFallbackIconX, 8, "Player fallback X restores from profile")
            Test.same(config.playerOsdFallbackIconY, -4, "Player fallback Y restores from profile")
            Test.same(config.playerOsdFallbackIconEnabled, true, "Player fallback visibility restores from profile")
            Test.same(config.volumeOsdEnabled, true, "existing OSD properties still reset")
            Test.same(owner.saveCount, 1, "OSD reset refreshes persistence once")

            var fallbackConfig = {}
            var fallbackOwner = { activeProfile: "Daily", profiles: { Daily: {} }, defaultConfig: SettingsDefaults.defaultConfig, save: function() {}, resetUnavailable: function() {} }
            SettingsResets.resetOsdSettings(fallbackOwner, fallbackConfig)
            Test.same(fallbackConfig.volumeOsdShowTimeoutIndicator, false, "missing old profile Volume value uses safe default")
            Test.same(fallbackConfig.playerOsdTimeoutIndicatorStyle, "bar", "missing old profile Player style uses safe default")
            Test.same(fallbackConfig.volumeOsdTimeoutBackgroundMode, "fade", "old profiles retain the previous OSD fade appearance")
            Test.same(fallbackConfig.playerOsdTimeoutBackgroundDirection, "left-to-right", "old profiles receive a safe background direction")
            Test.same(fallbackConfig.playerOsdFallbackIcon, "\uF001", "old profiles receive the legacy fallback Glyph")
            Test.same(fallbackConfig.playerOsdFallbackIconSize, 28, "old profiles receive the legacy fallback size")
            Test.same(fallbackConfig.playerOsdFallbackIconEnabled, true, "old profiles keep the fallback Glyph visible")
            Test.same(fallbackConfig.notificationsDndOsdTimeoutIndicatorDirection, "clockwise", "missing old profile DND direction uses safe default")
        })

        Test.runCase("OSD indicator settings survive independent profile save/load and scoped save", function() {
            function copy(value) { return JSON.parse(JSON.stringify(value)) }
            var defaults = {
                font: "Default Font",
                volumeOsdShowTimeoutIndicator: false, volumeOsdTimeoutIndicatorColor: "", volumeOsdTimeoutIndicatorStyle: "bar", volumeOsdTimeoutIndicatorDirection: "clockwise", volumeOsdTimeoutBackgroundMode: "fade", volumeOsdTimeoutBackgroundDirection: "left-to-right",
                playerOsdShowTimeoutIndicator: false, playerOsdTimeoutIndicatorColor: "", playerOsdTimeoutIndicatorStyle: "bar", playerOsdTimeoutIndicatorDirection: "clockwise", playerOsdTimeoutBackgroundMode: "fade", playerOsdTimeoutBackgroundDirection: "left-to-right",
                notificationsDndOsdShowTimeoutIndicator: false, notificationsDndOsdTimeoutIndicatorColor: "", notificationsDndOsdTimeoutIndicatorStyle: "bar", notificationsDndOsdTimeoutIndicatorDirection: "clockwise", notificationsDndOsdTimeoutBackgroundMode: "fade", notificationsDndOsdTimeoutBackgroundDirection: "left-to-right"
            }
            var current = copy(defaults)
            var owner = {
                profileDefaults: copy(defaults), profileStorageFormat: SettingsProfiles.SPARSE_FORMAT,
                profiles: {}, activeProfile: "", profileList: [], profilesRevision: 0,
                resetOverrides: {}, resetOverridePaths: [], saveCount: 0,
                snapshotObject: function() { return copy(current) },
                applyObject: function(value) { current = copy(value) },
                save: function() { this.saveCount++ }
            }

            current.volumeOsdShowTimeoutIndicator = true
            current.volumeOsdTimeoutIndicatorColor = "#112233"
            current.volumeOsdTimeoutIndicatorStyle = "background"
            current.volumeOsdTimeoutBackgroundMode = "shrink"
            current.volumeOsdTimeoutBackgroundDirection = "bottom-to-top"
            current.playerOsdShowTimeoutIndicator = false
            current.playerOsdTimeoutIndicatorColor = "#223344"
            current.playerOsdTimeoutIndicatorStyle = "border"
            current.playerOsdTimeoutIndicatorDirection = "counterclockwise"
            current.notificationsDndOsdShowTimeoutIndicator = true
            current.notificationsDndOsdTimeoutIndicatorColor = "#334455"
            current.notificationsDndOsdTimeoutIndicatorStyle = "bar"
            current.notificationsDndOsdTimeoutBackgroundMode = "shrink"
            current.notificationsDndOsdTimeoutBackgroundDirection = "right-to-left"
            Test.check(SettingsProfiles.saveProfile(owner, "Quiet"), "first independent OSD profile is saved")

            current.volumeOsdShowTimeoutIndicator = false
            current.volumeOsdTimeoutIndicatorStyle = "border"
            current.volumeOsdTimeoutBackgroundMode = "fade"
            current.playerOsdShowTimeoutIndicator = true
            current.playerOsdTimeoutIndicatorColor = "#445566"
            current.playerOsdTimeoutIndicatorStyle = "background"
            current.playerOsdTimeoutBackgroundMode = "shrink"
            current.playerOsdTimeoutBackgroundDirection = "top-to-bottom"
            current.notificationsDndOsdShowTimeoutIndicator = false
            current.notificationsDndOsdTimeoutIndicatorColor = "#556677"
            current.notificationsDndOsdTimeoutIndicatorStyle = "border"
            current.notificationsDndOsdTimeoutIndicatorDirection = "counterclockwise"
            Test.check(SettingsProfiles.saveProfile(owner, "Media"), "second independent OSD profile is saved")

            Test.check(SettingsProfiles.loadProfile(owner, "Quiet"), "Quiet profile loads")
            Test.same(current.volumeOsdShowTimeoutIndicator, true, "Quiet restores Volume enable")
            Test.same(current.volumeOsdTimeoutIndicatorColor, "#112233", "Quiet restores Volume color")
            Test.same(current.volumeOsdTimeoutIndicatorStyle, "background", "Quiet restores Volume style")
            Test.same(current.volumeOsdTimeoutBackgroundMode, "shrink", "Quiet restores Volume background mode")
            Test.same(current.volumeOsdTimeoutBackgroundDirection, "bottom-to-top", "Quiet restores Volume direction")
            Test.same(current.playerOsdShowTimeoutIndicator, false, "Quiet restores Player enable independently")
            Test.same(current.playerOsdTimeoutIndicatorDirection, "counterclockwise", "Quiet restores Player frame direction")
            Test.same(current.notificationsDndOsdShowTimeoutIndicator, true, "Quiet restores DND enable independently")
            Test.same(current.notificationsDndOsdTimeoutBackgroundDirection, "right-to-left", "Quiet restores DND background direction")

            Test.check(SettingsProfiles.loadProfile(owner, "Media"), "Media profile loads")
            Test.same(current.volumeOsdShowTimeoutIndicator, false, "Media restores its own Volume enable")
            Test.same(current.volumeOsdTimeoutIndicatorStyle, "border", "Media restores its own Volume style")
            Test.same(current.playerOsdShowTimeoutIndicator, true, "Media restores its own Player enable")
            Test.same(current.playerOsdTimeoutIndicatorColor, "#445566", "Media restores its own Player color")
            Test.same(current.playerOsdTimeoutIndicatorStyle, "background", "Media restores its own Player style")
            Test.same(current.playerOsdTimeoutBackgroundDirection, "top-to-bottom", "Media restores its own Player background direction")
            Test.same(current.notificationsDndOsdShowTimeoutIndicator, false, "Media restores its own DND enable")
            Test.same(current.notificationsDndOsdTimeoutIndicatorStyle, "border", "Media restores its own DND style")

            Test.check(SettingsProfiles.loadProfile(owner, "Quiet"), "Quiet reloads before scoped-save test")
            current.volumeOsdTimeoutBackgroundDirection = "left-to-right"
            current.playerOsdTimeoutBackgroundMode = "shrink"
            current.playerOsdTimeoutBackgroundDirection = "bottom-to-top"
            current.notificationsDndOsdTimeoutIndicatorColor = "#abcdef"
            current.font = "Unsaved Font"
            Test.check(SettingsProfiles.saveProfileScope(owner, "Quiet", "osd", null), "OSD-scoped Save commits OSD indicator changes")
            var savedQuiet = SettingsProfiles.expandProfile(owner, owner.profiles.Quiet)
            Test.same(savedQuiet.volumeOsdTimeoutBackgroundDirection, "left-to-right", "scoped Save commits Volume direction")
            Test.same(savedQuiet.playerOsdTimeoutBackgroundMode, "shrink", "scoped Save commits Player background mode")
            Test.same(savedQuiet.playerOsdTimeoutBackgroundDirection, "bottom-to-top", "scoped Save commits Player direction")
            Test.same(savedQuiet.notificationsDndOsdTimeoutIndicatorColor, "#abcdef", "scoped Save commits DND color")
            Test.same(savedQuiet.font, "Default Font", "OSD-scoped Save does not absorb unrelated General settings")
            Test.same(owner.resetOverrides.font, "Unsaved Font", "unrelated unsaved General edit remains visible as an override")
        })

        Test.runCase("OSD settings mount three fixed, independent timeout editor groups", function() {
            var page = osdPage.text()
            var group = osdIndicatorGroup.text()
            var runtime = osdRuntime.text()
            var modes = [
                { prefix: "volumeOsd", index: 0, name: "Volume" },
                { prefix: "playerOsd", index: 1, name: "Player" },
                { prefix: "notificationsDndOsd", index: 2, name: "DND" }
            ]
            for (var mi = 0; mi < modes.length; ++mi) {
                var mode = modes[mi]
                Test.includesText(page, 'configPrefix: "' + mode.prefix + '"', mode.name + " has a fixed editor instance")
                Test.includesText(page, "subTabIndex: " + mode.index, mode.name + " editor is bound to its own subtab")
                Test.includesText(page, "indicatorEnabled: Config." + mode.prefix + "ShowTimeoutIndicator", mode.name + " checkbox receives its own value")
                Test.includesText(page, "indicatorColor: Config." + mode.prefix + "TimeoutIndicatorColor", mode.name + " color receives its own value")
                Test.includesText(page, "backgroundMode: Config." + mode.prefix + "TimeoutBackgroundMode", mode.name + " receives its own background mode")
                Test.includesText(page, "backgroundDirection: Config." + mode.prefix + "TimeoutBackgroundDirection", mode.name + " receives its own background direction")
                Test.includesText(page, "onIndicatorEnabledEdited: value => { Config." + mode.prefix + "ShowTimeoutIndicator = value", mode.name + " checkbox writes only its own key")
                Test.includesText(page, "onIndicatorColorEdited: value => { Config." + mode.prefix + "TimeoutIndicatorColor = value", mode.name + " color writes only its own key")
                Test.includesText(page, "onBackgroundModeEdited: value => { Config." + mode.prefix + "TimeoutBackgroundMode = value", mode.name + " background mode writes only its own key")
                Test.includesText(page, "onBackgroundDirectionEdited: value => { Config." + mode.prefix + "TimeoutBackgroundDirection = value", mode.name + " background direction writes only its own key")
            }
            Test.includesText(group, "property bool indicatorEnabled", "editor consumes an explicitly bound enable value")
            Test.includesText(group, "checked: root.indicatorEnabled", "checkbox does not resolve a key from the active subtab")
            Test.includesText(group, "onToggled: root.indicatorEnabledEdited(checked)", "checkbox emits the toggled state rather than mutating Config dynamically")
            Test.includesText(group, "function onIndicatorEnabledChanged()", "checkbox follows profile changes after being used")
            Test.includesText(group, "function onIndicatorStyleChanged()", "style selector follows profile changes after being used")
            Test.includesText(group, 'model: ["Уменьшение", "Затухание"]', "Background exposes Shrink and Fade")
            Test.includesText(group, 'model: ["Слева направо", "Справа налево", "Сверху вниз", "Снизу вверх"]', "Background shrink exposes all four directions")
            Test.includesText(group, "function onBackgroundModeChanged()", "background mode follows profile changes")
            Test.includesText(group, "function onBackgroundDirectionChanged()", "background direction follows profile changes")
            Test.includesText(group, "root.indicatorColorEdited(value)", "color editor emits a value rather than mutating Config dynamically")
            Test.includesText(group, "root.host.currentPageSubTabIndex === root.subTabIndex", "each editor is visible only in its own OSD subtab")
            Test.same(page.indexOf("timeoutIndicatorPrefix"), -1, "OSD page no longer retargets a single live editor across subtabs")
            Test.includesText(runtime, 'root.presentationMode === "media" ? Config.playerOsdShowTimeoutIndicator', "media selects Player indicator settings with a reactive Config reference")
            Test.includesText(runtime, 'root.presentationMode === "dnd" ? Config.notificationsDndOsdShowTimeoutIndicator', "DND selects its own indicator settings with a reactive Config reference")
            Test.includesText(runtime, 'Config.volumeOsdShowTimeoutIndicator', "Volume selects its own indicator settings")
            Test.same(runtime.indexOf("Config[root.timeoutIndicatorPrefix"), -1, "runtime avoids dynamic Config indexing for indicator enable state")
            Test.includesText(runtime, "root.timeoutIndicatorEnabled", "runtime indicator visibility follows active OSD mode")
            Test.includesText(runtime, "root.timeoutIndicatorStyle", "runtime style follows active OSD mode")
            Test.includesText(runtime, 'root.timeoutIndicatorStyle === "background"', "runtime renders the selected full-card background style")
            Test.includesText(runtime, "root.timeoutIndicatorDirection", "frame direction follows active OSD mode")
            Test.includesText(runtime, "root.timeoutBackgroundMode", "background mode follows active OSD mode")
            Test.includesText(runtime, "root.timeoutBackgroundDirection", "background direction follows active OSD mode")
            Test.includesText(runtime, "OsdTimeoutIndicator.backgroundGeometry(", "Fade and Shrink use the shared tested fill geometry")
            Test.includesText(runtime, "Config.playerOsdFallbackIcon", "Player OSD fallback renderer uses its configured Glyph")
            Test.includesText(runtime, "root.playerOsdFallbackIconPixelSize", "Player OSD fallback renderer uses its configured size")
            Test.includesText(runtime, "root.playerOsdFallbackIconColor", "Player OSD fallback renderer uses its configured color")
            Test.includesText(runtime, "Config.playerOsdFallbackIconEnabled", "Player OSD fallback renderer uses its visibility setting")
            Test.includesText(page, 'iconProperty: "playerOsdFallbackIcon"', "Player OSD settings expose the shared icon editor")
            Test.includesText(page, 'enabledProperty: "playerOsdFallbackIconEnabled"', "Player OSD editor exposes all six style fields")
            Test.includesText(runtime, "root.notificationIntegrationEnabled ? root.notificationCardPadding : 12", "indicator respects integrated and standalone card geometry")
            Test.same(Persistence.SETTINGS_SCHEMA_VERSION, 7, "settings schema version includes the selectable Weather provider settings")
        })

        Test.runCase("compact OSD layout is independent for each presentation", function() {
            var runtime = osdRuntime.text()
            var page = osdPage.text()
            var legacyFull = SettingsSchema.normalizeProfile({ osdCompactMode: true }, false)
            var legacySparse = SettingsSchema.normalizeProfile({ osdCompactMode: true }, true)
            Test.same(legacyFull.volumeOsdCompactMode, false, "legacy global compact flag does not enable Volume unexpectedly")
            Test.same(legacyFull.playerOsdCompactMode, false, "legacy global compact flag does not enable Player unexpectedly")
            Test.same(legacyFull.notificationsDndOsdCompactMode, false, "legacy global compact flag does not enable DND unexpectedly")
            Test.same(Object.prototype.hasOwnProperty.call(legacyFull, "osdCompactMode"), false, "legacy shared key is discarded")
            Test.same(Object.prototype.hasOwnProperty.call(legacySparse, "volumeOsdCompactMode"), false, "legacy sparse profile does not force Volume compact mode")

            var explicit = SettingsSchema.normalizeProfile({
                volumeOsdCompactMode: true,
                playerOsdCompactMode: false,
                notificationsDndOsdCompactMode: true
            }, false)
            Test.same(explicit.volumeOsdCompactMode, true, "explicit Volume compact setting is retained")
            Test.same(explicit.playerOsdCompactMode, false, "explicit Player normal layout is retained")
            Test.same(explicit.notificationsDndOsdCompactMode, true, "explicit DND compact setting is retained")

            var applyConfig = {}
            SettingsApplyBehaviour.apply(applyConfig, { volumeOsdCompactMode: true })
            Test.same(applyConfig.volumeOsdCompactMode, true, "profile apply enables only Volume compact mode")
            Test.same(applyConfig.playerOsdCompactMode, undefined, "profile apply does not touch Player compact mode")
            Test.same(applyConfig.notificationsDndOsdCompactMode, undefined, "profile apply does not touch DND compact mode")

            var snapshot = Persistence.snapshotObject({ moduleNames: [], colorNames: [], weatherToken: "" }, {
                volumeOsdCompactMode: true, playerOsdCompactMode: false, notificationsDndOsdCompactMode: true
            })
            Test.same(snapshot.volumeOsdCompactMode, true, "snapshot stores Volume compact mode separately")
            Test.same(snapshot.playerOsdCompactMode, false, "snapshot stores Player compact mode separately")
            Test.same(snapshot.notificationsDndOsdCompactMode, true, "snapshot stores DND compact mode separately")
            Test.same(snapshot.osdCompactMode, undefined, "snapshot no longer writes the shared key")

            var resetConfig = {
                volumeOsdCompactMode: false, playerOsdCompactMode: true, notificationsDndOsdCompactMode: false,
                volumeOsdIntegrateWithNotifications: true, playerOsdIntegrateWithNotifications: true, notificationsDndOsdIntegrateWithNotifications: true
            }
            var resetOwner = {
                activeProfile: "Daily",
                profiles: { Daily: { volumeOsdCompactMode: true, playerOsdCompactMode: false, notificationsDndOsdCompactMode: true } },
                defaultConfig: {
                    volumeOsdIntegrateWithNotifications: false, playerOsdIntegrateWithNotifications: false, notificationsDndOsdIntegrateWithNotifications: false,
                    volumeOsdCompactMode: false, playerOsdCompactMode: false, notificationsDndOsdCompactMode: false
                },
                saveCount: 0, save: function() { this.saveCount++ }, resetUnavailable: function() {}
            }
            SettingsResets.resetOsdSettings(resetOwner, resetConfig)
            Test.same(resetConfig.volumeOsdCompactMode, true, "OSD Reset restores Volume compact mode")
            Test.same(resetConfig.playerOsdCompactMode, false, "OSD Reset restores Player normal mode")
            Test.same(resetConfig.notificationsDndOsdCompactMode, true, "OSD Reset restores DND compact mode")
            Test.same(resetConfig.volumeOsdIntegrateWithNotifications, false, "OSD Reset restores Volume integration default")
            Test.same(resetConfig.playerOsdIntegrateWithNotifications, false, "OSD Reset restores Player integration default")
            Test.same(resetConfig.notificationsDndOsdIntegrateWithNotifications, false, "OSD Reset restores DND integration default")
            Test.same(resetOwner.saveCount, 1, "OSD Reset saves exactly once")

            Test.includesText(page, 'heading: "Компактное отображение громкости"', "Volume has its own compact group")
            Test.includesText(page, 'changeKeys: ({ keys: ["volumeOsdCompactMode"] })', "Volume group owns its own Save/Reset key")
            Test.includesText(page, 'heading: "Компактное отображение плеера"', "Player has its own compact group")
            Test.includesText(page, 'changeKeys: ({ keys: ["playerOsdCompactMode"] })', "Player group owns its own Save/Reset key")
            Test.includesText(page, 'heading: "Компактное отображение режима Не беспокоить"', "DND has its own compact group")
            Test.includesText(page, 'text: "Интегрировать OSD громкости с уведомлениями"', "Volume has its own integration checkbox")
            Test.includesText(page, 'settingsSearchSubTabIndex: 0', "Volume integration is assigned to the Volume OSD subtab")
            Test.includesText(page, 'text: "Интегрировать OSD плеера с уведомлениями"', "Player has its own integration checkbox")
            Test.includesText(page, 'settingsSearchSubTabIndex: 1', "Player integration is assigned to the Player OSD subtab")
            Test.includesText(page, 'text: "Интегрировать OSD Не беспокоить с уведомлениями"', "DND has its own integration checkbox")
            Test.includesText(page, 'changeKeys: ({ keys: ["notificationsDndOsdCompactMode"] })', "DND group owns its own Save/Reset key")
            Test.includesText(runtime, 'root.presentationMode === "media" ? Config.playerOsdCompactMode', "media runtime binds Player compact setting directly")
            Test.includesText(runtime, 'root.presentationMode === "dnd" ? Config.notificationsDndOsdCompactMode', "DND runtime binds its compact setting directly")
            Test.includesText(runtime, 'Config.volumeOsdCompactMode', "Volume runtime binds its compact setting directly")
            Test.same(runtime.indexOf("Config[root.compactModeKey]"), -1, "runtime avoids dynamic Config indexing for compact state")
        })


        Test.runCase("OSD Background shrink geometry supports all directions and safe progress bounds", function() {
            var left = OsdTimeoutIndicator.backgroundGeometry(400, 200, 4, 0.5, "shrink", "left-to-right")
            var right = OsdTimeoutIndicator.backgroundGeometry(400, 200, 4, 0.5, "shrink", "right-to-left")
            var top = OsdTimeoutIndicator.backgroundGeometry(400, 200, 4, 0.5, "shrink", "top-to-bottom")
            var bottom = OsdTimeoutIndicator.backgroundGeometry(400, 200, 4, 0.5, "shrink", "bottom-to-top")
            Test.close(left.x, 4, 1e-9, "left-to-right starts at the left inset")
            Test.close(left.y, 4, 1e-9, "horizontal fill preserves the top inset")
            Test.close(left.width, 196, 1e-9, "horizontal fill shrinks to half width")
            Test.close(left.height, 192, 1e-9, "horizontal fill retains full inner height")
            Test.close(left.opacity, 1, 1e-9, "Shrink remains fully opaque")
            Test.close(right.x, 200, 1e-9, "right-to-left anchors the half fill to the right")
            Test.close(right.width, 196, 1e-9, "right-to-left has the same fill width")
            Test.close(top.y, 4, 1e-9, "top-to-bottom starts at the top inset")
            Test.close(top.height, 96, 1e-9, "vertical fill shrinks to half height")
            Test.close(bottom.y, 100, 1e-9, "bottom-to-top anchors the half fill to the bottom")
            Test.close(bottom.height, 96, 1e-9, "bottom-to-top has the same fill height")

            var fade = OsdTimeoutIndicator.backgroundGeometry(400, 200, 4, 0.5, "fade", "bottom-to-top")
            Test.close(fade.x, 4, 1e-9, "Fade keeps the full-card origin")
            Test.close(fade.width, 392, 1e-9, "Fade keeps the full inner width")
            Test.close(fade.height, 192, 1e-9, "Fade keeps the full inner height")
            Test.close(fade.opacity, 0.23, 1e-9, "Fade changes opacity instead of geometry")

            var over = OsdTimeoutIndicator.backgroundGeometry(400, 200, 4, 2, "shrink", "left-to-right")
            var under = OsdTimeoutIndicator.backgroundGeometry(400, 200, 4, -1, "shrink", "left-to-right")
            var invalidDirection = OsdTimeoutIndicator.backgroundGeometry(400, 200, 4, 0.5, "shrink", "invalid")
            Test.close(over.width, 392, 1e-9, "progress above one is clamped")
            Test.close(under.width, 0, 1e-9, "negative progress is clamped")
            Test.close(invalidDirection.width, 196, 1e-9, "unknown directions safely fall back to left-to-right")
            Test.close(invalidDirection.height, 192, 1e-9, "unknown direction fallback remains horizontal")

            var runtime = osdRuntime.text()
            Test.includesText(runtime, "OsdTimeoutIndicator.backgroundGeometry(", "OSD renderer uses the tested geometry helper")
            Test.includesText(runtime, "onActiveHideDelayChanged:", "changing an active presentation timeout restarts its progress")
            Test.includesText(runtime, "if (root.osdVisible)
            root.restartTimeoutCountdown()", "timeout changes reset progress and restart the hide timer together")
        })

        Test.runCase("notification-card integration is independent for Volume, Player and DND and migrates the old shared switch", function() {
            var legacyFull = SettingsSchema.normalizeProfile({
                osdIntegrateWithNotifications: true,
                playerOsdIntegrateWithNotifications: false
            }, false)
            Test.same(legacyFull.volumeOsdIntegrateWithNotifications, true, "legacy global true migrates to Volume")
            Test.same(legacyFull.playerOsdIntegrateWithNotifications, false, "explicit Player false overrides legacy global true")
            Test.same(legacyFull.notificationsDndOsdIntegrateWithNotifications, true, "legacy global true migrates to DND")
            Test.same(Object.prototype.hasOwnProperty.call(legacyFull, "osdIntegrateWithNotifications"), false, "legacy global key is removed after migration")

            var sparseEmpty = SettingsSchema.normalizeProfile({}, true)
            var newKeys = ["volumeOsdIntegrateWithNotifications", "playerOsdIntegrateWithNotifications", "notificationsDndOsdIntegrateWithNotifications"]
            for (var i = 0; i < newKeys.length; ++i)
                Test.same(Object.prototype.hasOwnProperty.call(sparseEmpty, newKeys[i]), false, "empty sparse profile inherits " + newKeys[i])

            var sparseLegacy = SettingsSchema.normalizeProfile({
                osdIntegrateWithNotifications: false,
                notificationsDndOsdIntegrateWithNotifications: true
            }, true)
            Test.same(sparseLegacy.volumeOsdIntegrateWithNotifications, false, "legacy sparse false migrates to Volume")
            Test.same(sparseLegacy.playerOsdIntegrateWithNotifications, false, "legacy sparse false migrates to Player")
            Test.same(sparseLegacy.notificationsDndOsdIntegrateWithNotifications, true, "explicit DND true overrides legacy sparse false")

            var migration = { osdIntegrateWithNotifications: true, volumeOsdIntegrateWithNotifications: false }
            Test.check(SettingsProfiles.migrateLegacyOsdIntegrationSettings(migration), "profile migration reports a change")
            Test.same(migration.volumeOsdIntegrateWithNotifications, false, "profile migration preserves explicit Volume false")
            Test.same(migration.playerOsdIntegrateWithNotifications, true, "profile migration fills missing Player from legacy value")
            Test.same(migration.notificationsDndOsdIntegrateWithNotifications, true, "profile migration fills missing DND from legacy value")
            Test.same(Object.prototype.hasOwnProperty.call(migration, "osdIntegrateWithNotifications"), false, "profile migration removes legacy key")
            var invalidMigration = { osdIntegrateWithNotifications: true, playerOsdIntegrateWithNotifications: "invalid" }
            SettingsProfiles.migrateLegacyOsdIntegrationSettings(invalidMigration)
            Test.same(invalidMigration.playerOsdIntegrateWithNotifications, true, "invalid per-mode value falls back to valid legacy value")

            var rootOwner = {
                profileDefaults: {
                    volumeOsdIntegrateWithNotifications: false,
                    playerOsdIntegrateWithNotifications: false,
                    notificationsDndOsdIntegrateWithNotifications: false
                },
                profiles: {}, activeProfile: "", resetOverrides: {}, profileMigrationPending: false
            }
            var expandedRoot = SettingsProfiles.expandStoredSettings(rootOwner, {
                settingsPersistenceFormat: "profile-overrides-v1",
                profileStorageFormat: "sparse-v1", settingsSchemaVersion: 6,
                activeProfile: "", profiles: {},
                profileOverrides: { playerOsdIntegrateWithNotifications: false },
                osdIntegrateWithNotifications: true
            })
            Test.same(expandedRoot.volumeOsdIntegrateWithNotifications, true, "root legacy passthrough migrates to Volume")
            Test.same(expandedRoot.playerOsdIntegrateWithNotifications, false, "root legacy migration preserves explicit Player override")
            Test.same(expandedRoot.notificationsDndOsdIntegrateWithNotifications, true, "root legacy passthrough migrates to DND")
            Test.same(Object.prototype.hasOwnProperty.call(expandedRoot, "osdIntegrateWithNotifications"), false, "expanded current-format settings remove legacy passthrough")
            Test.same(rootOwner.profileMigrationPending, true, "root passthrough migration schedules canonical persistence")
        })

        Test.finish("osd-timeout-indicator", 10)
    }
}
