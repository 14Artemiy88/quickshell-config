import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsApplySystemVisual.js" as SystemVisual
import "../../../js/settings/SettingsApplyBehaviour.js" as ApplyBehaviour
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsSchema.js" as Schema
import "../../../js/settings/SettingsResets.js" as Resets
import "../../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../../../js/settings/SettingsResetVisibility.js" as ResetVisibility
import "../../../js/AnimationCurves.js" as Curves
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: section; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNetworkSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/NetworkStat.qml"); blockLoading: true; printErrors: false }
    FileView { id: row; path: Qt.resolvedUrl("../../../components/NetworkStatRow.qml"); blockLoading: true; printErrors: false }
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaults; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: persistence; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: applySource; path: Qt.resolvedUrl("../../../js/settings/SettingsApplySystemVisual.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: profilesSource; path: Qt.resolvedUrl("../../../js/settings/SettingsProfiles.js"); blockLoading: true; printErrors: false }
    FileView { id: schemaSource; path: Qt.resolvedUrl("../../../js/settings/SettingsSchema.js"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }


    Component.onCompleted: {
        Test.begin()

        // Retains the corresponding legacy shell-test coverage.
        Test.runCase("Network upload/download controls remain independent across settings, runtime, save and reset", function() {
            var sectionText = section.text()
            var widgetText = widget.text()
            var configText = configSource.text()
            var defaultsText = defaults.text()
            var persistenceText = persistence.text()
            var schemaText = schemaSource.text()
            var rowText = row.text()
            for (var headingIndex = 0; headingIndex < 3; ++headingIndex)
                Test.includesText(sectionText, 'heading: "' + ["Порядок строк", "Upload", "Download"][headingIndex] + '"', "independent Network settings heading")
            var ids = ["network-row-order", "network-upload-icon", "network-upload-icon-size", "network-upload-color", "network-upload-icon-x", "network-upload-icon-y", "network-upload-icon-enabled", "network-download-icon", "network-download-icon-size", "network-download-color", "network-download-icon-x", "network-download-icon-y", "network-download-icon-enabled", "network-upload-text", "network-download-text"]
            for (var idIndex = 0; idIndex < ids.length; ++idIndex)
                Test.includesText(sectionText, 'settingsSearchId: "' + ids[idIndex] + '"', "Network settings search identity " + ids[idIndex])

            var keys = [
                "networkUploadFirst",
                "networkUploadIcon", "networkUploadIconSize", "networkUploadIconColor", "networkUploadIconX", "networkUploadIconY", "networkUploadIconEnabled",
                "networkDownloadIcon", "networkDownloadIconSize", "networkDownloadIconColor", "networkDownloadIconX", "networkDownloadIconY", "networkDownloadIconEnabled"
            ]
            for (var keyIndex = 0; keyIndex < keys.length; ++keyIndex) {
                Test.includesText(configText, keys[keyIndex], "Config stores " + keys[keyIndex])
                Test.includesText(defaultsText, keys[keyIndex], "profile defaults include " + keys[keyIndex])
                Test.includesText(persistenceText, keys[keyIndex] + ": config." + keys[keyIndex], "profile snapshot persists " + keys[keyIndex])
                Test.includesText(applySource.text(), keys[keyIndex], "settings load normalizes " + keys[keyIndex])
                Test.includesText(resetsSource.text(), keys[keyIndex], "reset restores " + keys[keyIndex])
            }
            var runtimeTokens = [
                "text: Config.networkUploadIcon", "text: Config.networkDownloadIcon",
                "y: root.networkUploadIconY", "y: root.networkDownloadIconY",
                "Config.networkUploadIconColor", "Config.networkDownloadIconColor",
                "Config.networkUploadIconEnabled", "Config.networkDownloadIconEnabled",
                "root.networkUploadIconPixelSize", "root.networkDownloadIconPixelSize",
                "x: root.networkUploadIconX", "x: root.networkDownloadIconX",
                "y: Config.networkUploadFirst ? 0 : downloadRowMorph.geometryHeight + root.networkStatRowGap",
                "y: Config.networkUploadFirst ? uploadRowMorph.geometryHeight + root.networkStatRowGap : 0",
                "rowFontSize: Config.networkUploadTextFontSize", "rowFontSize: Config.networkDownloadTextFontSize",
                "textOffsetX: Config.networkUploadTextX", "textOffsetX: Config.networkDownloadTextX",
                "textOffsetY: Config.networkUploadTextY", "textOffsetY: Config.networkDownloadTextY"
            ]
            for (var tokenIndex = 0; tokenIndex < runtimeTokens.length; ++tokenIndex)
                Test.includesText(widgetText, runtimeTokens[tokenIndex], "Network runtime binding " + runtimeTokens[tokenIndex])
            Test.includesText(rowText, 'text: root.speedText + " / " + root.totalText',
                              "Network displays speed / total in one text field")
            Test.includesText(rowText, "id: combinedValueText",
                              "Network row has one combined value element")
            Test.includesText(widgetText, "NetworkStatIconLayout.iconY(", "each Network icon uses an independent overlay Y calculation")
            Test.includesText(widgetText, "NetworkStatIconLayout.rowHeight(", "row geometry excludes direction icon offsets")
            Test.includesText(widgetText, "visible: Config.networkUploadIconEnabled && uploadRowMorph.normalizedProgress > 0.001", "upload icon follows its own visibility switch and row animation")
            Test.includesText(widgetText, "visible: Config.networkDownloadIconEnabled && downloadRowMorph.normalizedProgress > 0.001", "download icon follows its own visibility switch and row animation")
            Test.includesText(rowText, "NetworkStatIconLayout.rowHeight(", "text row uses stable geometry independent of icon Y")

            var applied = {}
            SystemVisual.apply(applied, {
                networkUploadFirst: false,
                networkUploadIcon: "  U\nP ",
                networkDownloadIcon: "D\tN",
                networkIconSize: 20,
                networkUploadIconOffsetY: 200,
                networkDownloadIconOffsetY: -200,
                networkShowUpload: false,
                networkShowDownload: true
            })
            Test.same(applied.networkUploadFirst, false, "Download-first direction survives settings apply")
            Test.same(applied.networkUploadIcon, "  U P ", "upload glyph is normalized to one line")
            Test.same(applied.networkDownloadIcon, "D N", "download glyph is normalized to one line")
            Test.same(applied.networkUploadIconSize, 20, "legacy shared icon size migrates to Upload")
            Test.same(applied.networkDownloadIconSize, 20, "legacy shared icon size migrates to Download")
            Test.same(applied.networkUploadIconY, 24, "legacy Upload Y offset migrates and clamps")
            Test.same(applied.networkDownloadIconY, -24, "legacy Download Y offset migrates and clamps")
            SystemVisual.apply(applied, {
                networkUploadTextFont: " Upload Row ", networkUploadTextFontSize: 40, networkUploadTextColor: "#123456", networkUploadTextX: 140, networkUploadTextY: -140,
                networkDownloadTextFont: " Download Row ", networkDownloadTextFontSize: 6, networkDownloadTextColor: "not-a-color", networkDownloadTextX: -140, networkDownloadTextY: 140
            })
            Test.same(applied.networkUploadTextFont, "Upload Row", "Upload row font family is normalized")
            Test.same(applied.networkUploadTextFontSize, 32, "Upload row size is clamped")
            Test.same(applied.networkUploadTextColor, "#123456", "Upload row color is restored")
            Test.same(applied.networkUploadTextX, 100, "Upload row X is clamped")
            Test.same(applied.networkUploadTextY, -100, "Upload row Y is clamped")
            Test.same(applied.networkDownloadTextFont, "Download Row", "Download row font family is normalized")
            Test.same(applied.networkDownloadTextFontSize, 8, "Download row size is clamped")
            Test.same(applied.networkDownloadTextColor, "", "invalid Download row color falls back")
            Test.same(applied.networkDownloadTextX, -100, "Download row X is clamped")
            Test.same(applied.networkDownloadTextY, 100, "Download row Y is clamped")
            SystemVisual.apply(applied, {
                networkUploadIconSize: 31, networkUploadIconColor: "#123456", networkUploadIconX: -40, networkUploadIconY: 9, networkUploadIconEnabled: false,
                networkDownloadIconSize: 12, networkDownloadIconColor: "invalid", networkDownloadIconX: 40, networkDownloadIconY: -8, networkDownloadIconEnabled: true
            })
            Test.same(applied.networkUploadIconSize, 31, "Upload icon has independent size")
            Test.same(applied.networkUploadIconColor, "#123456", "Upload icon has independent color")
            Test.same(applied.networkUploadIconX, -24, "Upload icon X clamps independently")
            Test.same(applied.networkUploadIconY, 9, "modern Upload Y overrides the migrated legacy offset")
            Test.same(applied.networkUploadIconEnabled, false, "Upload icon visibility is independent from row visibility")
            Test.same(applied.networkDownloadIconSize, 12, "Download icon has independent size")
            Test.same(applied.networkDownloadIconColor, "", "invalid Download icon color falls back to its semantic palette color")
            Test.same(applied.networkDownloadIconX, 24, "Download icon X clamps independently")
            Test.same(applied.networkDownloadIconY, -8, "Download icon Y is independent")
            Test.same(applied.networkDownloadIconEnabled, true, "Download icon visibility is independently restored")
            var iconOnlyVisibility = { networkShowUpload: true, networkShowDownload: false }
            SystemVisual.apply(iconOnlyVisibility, { networkUploadIconEnabled: false, networkDownloadIconEnabled: true })
            Test.same(iconOnlyVisibility.networkShowUpload, true, "hiding an Upload icon does not hide the Upload row")
            Test.same(iconOnlyVisibility.networkShowDownload, false, "showing a Download icon does not show the Download row")

            var legacyApplied = {}
            SystemVisual.apply(legacyApplied, {
                networkSpeedFont: " Speed Font ", networkSpeedFontSize: 13, networkSpeedColor: "", networkSpeedX: 0, networkSpeedY: 0,
                networkTotalFont: " Total Font ", networkTotalFontSize: 18, networkTotalColor: "#654321", networkTotalX: -8, networkTotalY: 9
            })
            Test.same(legacyApplied.networkUploadTextFont, "Speed Font", "legacy font migrates to Upload row")
            Test.same(legacyApplied.networkDownloadTextFont, "Speed Font", "legacy font migrates to Download row")
            Test.same(legacyApplied.networkUploadTextFontSize, 18, "custom legacy total size is folded into whole row")
            Test.same(legacyApplied.networkDownloadTextColor, "#654321", "custom legacy total color is folded into whole row")
            Test.same(legacyApplied.networkUploadTextX, -8, "legacy row X prefers the customized previous total offset")
            Test.same(legacyApplied.networkDownloadTextY, 9, "legacy row Y prefers the customized previous total offset")

            Test.includesText(schemaText, 'networkLegacySuffixes', "profile schema defines legacy row migration")
            var migratedProfile = Schema.normalizeProfile({
                networkSpeedFont: " Legacy Speed ", networkSpeedFontSize: 13, networkSpeedColor: "",
                networkSpeedX: 0, networkSpeedY: 0,
                networkTotalFont: "Legacy Total", networkTotalFontSize: 17, networkTotalColor: "#445566",
                networkTotalX: -6, networkTotalY: 7
            }, true)
            Test.same(migratedProfile.networkUploadTextFont, "Legacy Speed", "profile schema folds legacy font into Upload row")
            Test.same(migratedProfile.networkDownloadTextFontSize, 17, "profile schema folds custom legacy size into Download row")
            Test.same(migratedProfile.networkUploadTextColor, "#445566", "profile schema folds legacy total color into Upload row")
            Test.same(migratedProfile.networkDownloadTextX, -6, "profile schema folds legacy total X into Download row")
            Test.same(migratedProfile.networkUploadTextY, 7, "profile schema folds legacy total Y into Upload row")
            Test.same(migratedProfile.networkSpeedFont, undefined, "normalized profile drops obsolete speed style key")
            Test.same(migratedProfile.networkTotalFont, undefined, "normalized profile drops obsolete total style key")

            var migratedIconProfile = Schema.normalizeProfile({
                networkIconSize: 23,
                networkUploadIcon: "upload-old", networkDownloadIcon: "download-old",
                networkUploadIconOffsetY: -7, networkDownloadIconOffsetY: 11
            }, true)
            Test.same(migratedIconProfile.networkUploadIconSize, 23, "legacy shared icon size migrates to Upload")
            Test.same(migratedIconProfile.networkDownloadIconSize, 23, "legacy shared icon size migrates to Download")
            Test.same(migratedIconProfile.networkUploadIconY, -7, "legacy Upload Y migrates to its new field")
            Test.same(migratedIconProfile.networkDownloadIconY, 11, "legacy Download Y migrates to its new field")
            Test.same(migratedIconProfile.networkUploadIconX, undefined, "sparse profile does not create a redundant Upload X override")
            Test.same(migratedIconProfile.networkUploadIconEnabled, undefined, "sparse profile inherits default icon visibility")
            Test.same(migratedIconProfile.networkIconSize, undefined, "legacy shared size is removed from normalized profile")
            Test.same(migratedIconProfile.networkUploadIconOffsetY, undefined, "legacy Upload Y key is removed")
            var modernWinsProfile = Schema.normalizeProfile({
                networkIconSize: 20, networkUploadIconSize: 29,
                networkUploadIconOffsetY: -5, networkUploadIconY: 6
            }, true)
            Test.same(modernWinsProfile.networkUploadIconSize, 29, "explicit Upload size takes precedence over legacy shared size")
            Test.same(modernWinsProfile.networkUploadIconY, 6, "explicit Upload Y takes precedence over legacy offset")
            Test.same(applied.networkShowUpload, false, "upload visibility persists independently")
            Test.same(applied.networkShowDownload, true, "download visibility persists independently")

            Test.same(Profiles.profileSavePathMatches({}, "network", null, ["networkUploadFirst"]), true, "Network subtab saves row order")
            var iconProfileKeys = [
                "networkUploadIcon", "networkUploadIconSize", "networkUploadIconColor", "networkUploadIconX", "networkUploadIconY", "networkUploadIconEnabled",
                "networkDownloadIcon", "networkDownloadIconSize", "networkDownloadIconColor", "networkDownloadIconX", "networkDownloadIconY", "networkDownloadIconEnabled"
            ]
            for (var iconProfileIndex = 0; iconProfileIndex < iconProfileKeys.length; ++iconProfileIndex)
                Test.same(Profiles.profileSavePathMatches({}, "network", null, [iconProfileKeys[iconProfileIndex]]), true,
                          "Network subtab saves full icon style " + iconProfileKeys[iconProfileIndex])
            Test.same(Profiles.profileSavePathMatches({}, "network", null, ["networkUploadTextFont"]), true, "Network subtab saves complete Upload text style")
            Test.same(Profiles.profileSavePathMatches({}, "network", null, ["networkDownloadTextY"]), true, "Network subtab saves complete Download text style")
            Test.same(Profiles.profileSavePathMatches({}, "network", null, ["colors", "networkUpload"]), true, "Network subtab saves upload color")
            Test.same(Profiles.profileSavePathMatches({}, "network", null, ["colors", "networkDownload"]), true, "Network subtab saves download color")
            Test.same(Profiles.profileSavePathMatches({}, "network", null, ["colors", "clockTimeColor"]), false, "Network scope excludes unrelated colors")
            var networkScope = SettingsSubTabScopes.changeSpec("network", 1)
            Test.deepSame(networkScope.nested.colors, ["networkUpload", "networkDownload"],
                          "Network dirty selector includes both direction colors")
            var profiles = { Default: {} }
            var uploadOverride = { resetOverrides: { colors: { networkUpload: "#111111" } } }
            var downloadOverride = { resetOverrides: { colors: { networkDownload: "#222222" } } }
            Test.same(ResetVisibility.hasResetChanges(uploadOverride, "Default", profiles, [], "keys", networkScope), true,
                      "Reset visibility detects the upload direction color override")
            Test.same(ResetVisibility.hasResetChanges(downloadOverride, "Default", profiles, [], "keys", networkScope), true,
                      "Reset visibility detects the download direction color override")

            var profile = {
                activeTheme: "Test", networkShowUpload: true, networkShowDownload: true,
                networkUploadFirst: true,
                networkUploadIcon: "up", networkUploadIconSize: 21, networkUploadIconColor: "#112233", networkUploadIconX: -3, networkUploadIconY: -4, networkUploadIconEnabled: false,
                networkDownloadIcon: "down", networkDownloadIconSize: 17, networkDownloadIconColor: "#334455", networkDownloadIconX: 4, networkDownloadIconY: 6, networkDownloadIconEnabled: true,
                networkSpacing: 2, networkTopPadding: 5,
                networkRightPadding: 5, networkIconLeftPadding: 10,
                networkUploadTextFont: "Upload Font", networkUploadTextFontSize: 16, networkUploadTextColor: "#123456", networkUploadTextX: 3, networkUploadTextY: -2,
                networkDownloadTextFont: "Download Font", networkDownloadTextFontSize: 11, networkDownloadTextColor: "#654321", networkDownloadTextX: -3, networkDownloadTextY: 2,
                networkFont: "", networkUpload: "#aabbcc", networkDownload: "#ddeeff",
                animationNetworkVisibilityStyle: "morph", animationNetworkVisibilityProfile: "ease-out",
                animationNetworkVisibilityDuration: 180, animationNetworkMorphDuration: 200,
                animationNetworkMorphProfile: "ease-in-out",
                colors: { networkUpload: "#aabbcc", networkDownload: "#ddeeff" }
            }
            var resetConfig = {
                systemMonitorInterval: 900, networkShowUpload: false, networkShowDownload: false,
                networkUploadFirst: false,
                networkUploadIcon: "X", networkUploadIconSize: 11, networkUploadIconColor: "#abcdef", networkUploadIconX: 10, networkUploadIconY: 12, networkUploadIconEnabled: true,
                networkDownloadIcon: "Y", networkDownloadIconSize: 13, networkDownloadIconColor: "#fedcba", networkDownloadIconX: -10, networkDownloadIconY: -12, networkDownloadIconEnabled: false,
                networkSpacing: 9, networkTopPadding: 12,
                networkRightPadding: 12, networkIconLeftPadding: 9,
                networkUploadTextFont: "Custom Upload", networkUploadTextFontSize: 20, networkUploadTextColor: "#112233", networkUploadTextX: 6, networkUploadTextY: -4,
                networkDownloadTextFont: "Custom Download", networkDownloadTextFontSize: 15, networkDownloadTextColor: "#445566", networkDownloadTextX: -2, networkDownloadTextY: 1,
                networkFont: "Custom", networkUpload: "#111111", networkDownload: "#222222",
                animationNetworkVisibilityStyle: "fade", animationNetworkVisibilityProfile: "linear",
                animationNetworkVisibilityDuration: 400, animationNetworkMorphDuration: 500,
                animationNetworkMorphProfile: "linear"
            }
            var saveCount = 0
            var owner = {
                activeProfile: "Default", profiles: { Default: profile },
                expandedProfileData: function() { return profile }, save: function() { saveCount++ },
                resetUnavailable: function(message) { throw new Error(message) }, customThemes: {},
                themeDraftRevision: 0, themeStateRevision: 0,
                themeManagedColorNames: ["networkUpload", "networkDownload"]
            }
            var themes = { builtinThemeNames: ["Test"], palette: function() { return { networkUpload: "#aabbcc", networkDownload: "#ddeeff" } } }
            Resets.resetNetworkSettings(owner, resetConfig, themes, ["networkUpload", "networkDownload"])
            for (var resetIndex = 0; resetIndex < keys.length; ++resetIndex)
                Test.same(resetConfig[keys[resetIndex]], profile[keys[resetIndex]], "Network Reset restores " + keys[resetIndex] + " from the active profile")
            var rowStyleKeys = [
                "networkUploadTextFont", "networkUploadTextFontSize", "networkUploadTextColor", "networkUploadTextX", "networkUploadTextY",
                "networkDownloadTextFont", "networkDownloadTextFontSize", "networkDownloadTextColor", "networkDownloadTextX", "networkDownloadTextY"
            ]
            for (var rowStyleIndex = 0; rowStyleIndex < rowStyleKeys.length; ++rowStyleIndex)
                Test.same(resetConfig[rowStyleKeys[rowStyleIndex]], profile[rowStyleKeys[rowStyleIndex]], "Network Reset restores complete row style " + rowStyleKeys[rowStyleIndex])
            Test.same(resetConfig.networkUpload, "#aabbcc", "Network Reset restores upload color")
            Test.same(resetConfig.networkDownload, "#ddeeff", "Network Reset restores download color")
            Test.same(owner.activeTheme, "Test", "Network Reset restores the active profile theme")
            Test.same(saveCount, 1, "Network Reset saves exactly once")
        })

        // Port of test_network_visibility_animation_settings.sh.
        Test.runCase("Network visibility animation defaults, UI, persistence and runtime are wired", function() {
            var configText = configSource.text()
            var defaultsText = defaults.text()
            var persistenceText = persistence.text()
            var sectionText = section.text()
            var widgetText = widget.text()
            var animationScope = SettingsSubTabScopes.changeSpec("network", 2)
            var shellText = shellSource.text()
            Test.includesText(configText, 'animationNetworkVisibilityStyle: "fade"', "Network visibility animation default style")
            Test.includesText(configText, 'animationNetworkVisibilityDuration: 250', "Network visibility duration default")
            Test.includesText(defaultsText, 'animationNetworkVisibilityStyle: "fade"', "Network profile default style")
            Test.includesText(defaultsText, 'animationNetworkVisibilityDuration: 250', "Network profile default duration")
            Test.includesText(persistenceText, 'animationNetworkVisibilityStyle: config.animationNetworkVisibilityStyle', "Network animation style persistence")
            Test.includesText(persistenceText, 'animationNetworkVisibilityDuration: config.animationNetworkVisibilityDuration', "Network animation duration persistence")
            Test.includesText(persistenceText, 'animationNetworkVisibilityProfile: config.animationNetworkVisibilityProfile', "Network animation profile persistence")
            Test.includesText(sectionText, 'heading: "Появление модуля"', "Network animation has its own settings group")
            Test.includesText(sectionText, 'property var values: ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]', "Network UI offers all visibility styles")
            Test.includesText(sectionText, 'targetProperty: "animationNetworkVisibilityDuration"', "Network UI exposes visibility duration")
            Test.includesText(shellText, 'visibilityAnimationStyle: Config.animationNetworkVisibilityStyle', "Network runtime receives the selected style")
            Test.includesText(shellText, 'visibilityAnimationProfile: Config.animationNetworkVisibilityProfile', "Network runtime receives the selected curve")
            Test.includesText(shellText, 'visibilityAnimationDuration: Config.animationNetworkVisibilityDuration', "Network runtime receives the selected duration")
            Test.check(animationScope.keys.indexOf("animationNetworkVisibilityStyle") >= 0
                       && animationScope.keys.indexOf("animationNetworkVisibilityProfile") >= 0
                       && animationScope.keys.indexOf("animationNetworkVisibilityDuration") >= 0,
                       "Network animation settings participate in dirty-state tracking")
            var config = { normalizeAnimationProfile: Curves.normalizeProfile }
            ApplyBehaviour.apply(config, { animationNetworkVisibilityStyle: "slideUp", animationNetworkVisibilityDuration: 777 })
            Test.same(config.animationNetworkVisibilityStyle, "slideUp", "valid Network visibility style loads")
            Test.same(config.animationNetworkVisibilityDuration, 777, "valid Network duration loads")
            ApplyBehaviour.apply(config, { animationNetworkVisibilityStyle: "invalid", animationNetworkVisibilityDuration: 9000 })
            Test.same(config.animationNetworkVisibilityStyle, "slideUp", "invalid Network style preserves last valid value")
            Test.same(config.animationNetworkVisibilityDuration, 5000, "Network visibility duration clamps to 5000ms")
            Test.check(Profiles.profileSavePathMatches({}, "network", null, ["animationNetworkVisibilityStyle"]), "Network profile scope includes visibility style")
            Test.check(Profiles.profileSavePathMatches({}, "network", null, ["animationNetworkVisibilityProfile"]), "Network profile scope includes visibility curve")
            Test.check(Profiles.profileSavePathMatches({}, "network", null, ["animationNetworkVisibilityDuration"]), "Network profile scope includes visibility duration")
        })

        Test.finish("system-monitor-network-settings", 2)
    }
}
