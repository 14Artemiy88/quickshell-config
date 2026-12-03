import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsApplySystemVisual.js" as SystemVisual
import "../../../js/settings/SettingsApplyBehaviour.js" as ApplyBehaviour
import "../../../js/settings/SettingsProfiles.js" as Profiles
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
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }

    function contains(source, token, label) {
        Test.check(String(source).indexOf(token) >= 0, label || token)
    }

    Component.onCompleted: {
        Test.begin()

        // Retains the corresponding legacy shell-test coverage.
        Test.runCase("Network upload/download controls remain independent across settings, runtime, save and reset", function() {
            var sectionText = section.text()
            var widgetText = widget.text()
            var configText = configSource.text()
            var defaultsText = defaults.text()
            var persistenceText = persistence.text()
            var rowText = row.text()
            for (var headingIndex = 0; headingIndex < 3; ++headingIndex)
                contains(sectionText, 'heading: "' + ["Порядок строк", "Upload", "Download"][headingIndex] + '"', "independent Network settings heading")
            var ids = ["network-row-order", "network-upload-icon", "network-upload-icon-y", "network-upload-color", "network-download-icon", "network-download-icon-y", "network-download-color"]
            for (var idIndex = 0; idIndex < ids.length; ++idIndex)
                contains(sectionText, 'settingsSearchId: "' + ids[idIndex] + '"', "Network settings search identity " + ids[idIndex])

            var keys = ["networkUploadFirst", "networkUploadIcon", "networkDownloadIcon", "networkUploadIconOffsetY", "networkDownloadIconOffsetY"]
            for (var keyIndex = 0; keyIndex < keys.length; ++keyIndex) {
                contains(configText, keys[keyIndex], "Config stores " + keys[keyIndex])
                contains(defaultsText, keys[keyIndex], "profile defaults include " + keys[keyIndex])
                contains(persistenceText, keys[keyIndex] + ": config." + keys[keyIndex], "profile snapshot persists " + keys[keyIndex])
                contains(applySource.text(), keys[keyIndex], "settings load normalizes " + keys[keyIndex])
                contains(resetsSource.text(), keys[keyIndex], "reset restores " + keys[keyIndex])
            }
            var runtimeTokens = [
                "glyph: Config.networkUploadIcon", "glyph: Config.networkDownloadIcon",
                "iconOffsetY: Config.networkUploadIconOffsetY", "iconOffsetY: Config.networkDownloadIconOffsetY",
                "accentColor: Config.networkUpload", "accentColor: Config.networkDownload",
                "y: Config.networkUploadFirst ? 0 : downloadRowMorph.geometryHeight + root.networkStatRowGap",
                "y: Config.networkUploadFirst ? uploadRowMorph.geometryHeight + root.networkStatRowGap : 0"
            ]
            for (var tokenIndex = 0; tokenIndex < runtimeTokens.length; ++tokenIndex)
                contains(widgetText, runtimeTokens[tokenIndex], "Network runtime binding " + runtimeTokens[tokenIndex])
            contains(rowText, "anchors.verticalCenterOffset: root.iconOffsetY", "each Network icon uses its independent Y offset")
            contains(rowText, "Math.max(root.effectiveNetworkSpacing, Math.abs(root.iconOffsetY))", "row reserves safe icon-offset padding")
            contains(widgetText, "height: Math.max(55, root.effectiveTopPadding", "Network module expands for offset controls")

            var applied = {}
            SystemVisual.apply(applied, {
                networkUploadFirst: false,
                networkUploadIcon: "  U\nP ",
                networkDownloadIcon: "D\tN",
                networkUploadIconOffsetY: 200,
                networkDownloadIconOffsetY: -200,
                networkShowUpload: false,
                networkShowDownload: true
            })
            Test.same(applied.networkUploadFirst, false, "Download-first direction survives settings apply")
            Test.same(applied.networkUploadIcon, "  U P ", "upload glyph is normalized to one line")
            Test.same(applied.networkDownloadIcon, "D N", "download glyph is normalized to one line")
            Test.same(applied.networkUploadIconOffsetY, 24, "upload icon offset clamps to its positive bound")
            Test.same(applied.networkDownloadIconOffsetY, -24, "download icon offset clamps to its negative bound")
            Test.same(applied.networkShowUpload, false, "upload visibility persists independently")
            Test.same(applied.networkShowDownload, true, "download visibility persists independently")

            Test.same(Profiles.profileSavePathMatches({}, "network", null, ["networkUploadFirst"]), true, "Network subtab saves row order")
            Test.same(Profiles.profileSavePathMatches({}, "network", null, ["networkUploadIcon"]), true, "Network subtab saves upload glyph")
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
                networkUploadFirst: true, networkUploadIcon: "up", networkDownloadIcon: "down",
                networkUploadIconOffsetY: -4, networkDownloadIconOffsetY: 6,
                networkSpacing: 2, networkTopPadding: 5, networkIconSize: 16,
                networkValueFontSize: 13, networkRightPadding: 5, networkIconLeftPadding: 10,
                networkFont: "", networkUpload: "#aabbcc", networkDownload: "#ddeeff",
                animationNetworkVisibilityStyle: "morph", animationNetworkVisibilityProfile: "ease-out",
                animationNetworkVisibilityDuration: 180, animationNetworkMorphDuration: 200,
                animationNetworkMorphProfile: "ease-in-out",
                colors: { networkUpload: "#aabbcc", networkDownload: "#ddeeff" }
            }
            var resetConfig = {
                systemMonitorInterval: 900, networkShowUpload: false, networkShowDownload: false,
                networkUploadFirst: false, networkUploadIcon: "X", networkDownloadIcon: "Y",
                networkUploadIconOffsetY: 12, networkDownloadIconOffsetY: -12,
                networkSpacing: 9, networkTopPadding: 12, networkIconSize: 20,
                networkValueFontSize: 18, networkRightPadding: 12, networkIconLeftPadding: 9,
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
            contains(configText, 'animationNetworkVisibilityStyle: "fade"', "Network visibility animation default style")
            contains(configText, 'animationNetworkVisibilityDuration: 250', "Network visibility duration default")
            contains(defaultsText, 'animationNetworkVisibilityStyle: "fade"', "Network profile default style")
            contains(defaultsText, 'animationNetworkVisibilityDuration: 250', "Network profile default duration")
            contains(persistenceText, 'animationNetworkVisibilityStyle: config.animationNetworkVisibilityStyle', "Network animation style persistence")
            contains(persistenceText, 'animationNetworkVisibilityDuration: config.animationNetworkVisibilityDuration', "Network animation duration persistence")
            contains(persistenceText, 'animationNetworkVisibilityProfile: config.animationNetworkVisibilityProfile', "Network animation profile persistence")
            contains(sectionText, 'heading: "Появление модуля"', "Network animation has its own settings group")
            contains(sectionText, 'property var values: ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]', "Network UI offers all visibility styles")
            contains(sectionText, 'targetProperty: "animationNetworkVisibilityDuration"', "Network UI exposes visibility duration")
            contains(shellText, 'animationStyle: Config.animationNetworkVisibilityStyle', "Network runtime receives the selected style")
            contains(shellText, 'animationProfile: Config.animationNetworkVisibilityProfile', "Network runtime receives the selected curve")
            contains(shellText, 'duration: Config.animationNetworkVisibilityDuration', "Network runtime receives the selected duration")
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
