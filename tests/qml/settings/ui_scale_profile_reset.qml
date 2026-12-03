import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsSchema.js" as Schema
import "../../../js/settings/SettingsApplyCore.js" as ApplyCore
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsResets.js" as Resets
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaultsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: persistenceSource; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: interfaceSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsInterfaceSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsWindowSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()
        var keys = ["uiScale", "fontScale", "settingsUiScale", "settingsFontScale"]

        Test.runCase("all four UI and font scales use neutral defaults and persist in profiles", function() {
            var defaults = defaultsSource.text(), persistence = persistenceSource.text(), resets = resetsSource.text()
            for (var i = 0; i < keys.length; ++i) {
                var key = keys[i]
                Test.check(defaults.indexOf(key + ": 100") >= 0, key + " uses neutral default")
                Test.check(persistence.indexOf(key + ": config." + key) >= 0, key + " is captured in complete profile snapshot")
                Test.check(resets.indexOf('"' + key + '"') >= 0, key + " is restored by profile reset")
                Test.check(configSource.text().indexOf("property int " + key + ": 100") >= 0, key + " is declared by Config")
            }
            Test.check(interfaceSource.text().indexOf('changeKeys: ({ keys: ["uiScale", "fontScale"] })') >= 0, "module scales have their own Interface Save/Reset scope")
            Test.check(settingsWindowSource.text().indexOf('"settingsFontScale", "settingsUiScale"') >= 0, "Settings-window scales use their own Save/Reset scope")
        })

        Test.runCase("profile application restores all four scales and clamps persisted values", function() {
            var config = { uiScale: 100, fontScale: 100, settingsUiScale: 100, settingsFontScale: 100 }
            ApplyCore.apply({}, config, { uiScale: 125, fontScale: 90, settingsUiScale: 110, settingsFontScale: 120 })
            Test.deepSame([config.uiScale, config.fontScale, config.settingsUiScale, config.settingsFontScale], [125, 90, 110, 120], "all scales restore from saved profile")
            ApplyCore.apply({}, config, { uiScale: 1, fontScale: 999, settingsUiScale: 74, settingsFontScale: 151 })
            Test.deepSame([config.uiScale, config.fontScale, config.settingsUiScale, config.settingsFontScale], [75, 150, 75, 150], "persisted scales clamp to supported range")
        })

        Test.runCase("legacy full profiles and sparse profiles keep independent inheritance semantics", function() {
            var legacy = Schema.normalizeProfile({ fontSize: 12 }, false)
            Test.deepSame([legacy.uiScale, legacy.fontScale, legacy.settingsUiScale, legacy.settingsFontScale], [100, 100, 100, 100], "legacy full profile restores neutral values")
            var sparse = Schema.normalizeProfile({}, true)
            for (var i = 0; i < keys.length; ++i)
                Test.same(Object.prototype.hasOwnProperty.call(sparse, keys[i]), false, keys[i] + " stays absent in sparse profile")
            var malformed = Schema.normalizeProfile({ uiScale: 999, fontScale: -10, settingsUiScale: "bad", settingsFontScale: 125 }, false)
            Test.deepSame([malformed.uiScale, malformed.fontScale, malformed.settingsUiScale, malformed.settingsFontScale], [150, 75, 100, 125], "malformed legacy values clamp and use neutral fallback")
        })

        Test.runCase("profile save scopes keep module scales and Settings-window scales separate", function() {
            Test.same(Profiles.profileSavePathMatches({}, "general", null, ["uiScale"]), true, "module UI scale belongs to Interface general scope")
            Test.same(Profiles.profileSavePathMatches({}, "general", null, ["fontScale"]), true, "module font scale belongs to Interface general scope")
            Test.same(Profiles.profileSavePathMatches({}, "settingsWindow", null, ["settingsUiScale"]), true, "Settings UI scale belongs to Settings-window scope")
            Test.same(Profiles.profileSavePathMatches({}, "settingsWindow", null, ["settingsFontScale"]), true, "Settings font scale belongs to Settings-window scope")
            Test.same(Profiles.profileSavePathMatches({}, "general", null, ["settingsUiScale"]), false, "Settings UI scale is not captured by module scope")
            Test.same(Profiles.profileSavePathMatches({}, "settingsWindow", null, ["uiScale"]), false, "module UI scale is not captured by Settings-window scope")
            Test.check(settingsSource.text().indexOf('if (scope === "general")') >= 0 && settingsSource.text().indexOf('"fontScale"') >= 0 && settingsSource.text().indexOf('"uiScale"') >= 0, "General action scope detects module scale overrides")
        })

        Test.runCase("Interface and Settings-window reset restore their own active profile scale values", function() {
            var saveCount = 0
            var profile = { uiScale: 125, fontScale: 90, settingsUiScale: 110, settingsFontScale: 120 }
            var owner = {
                activeProfile: "Work", profiles: { Work: {} },
                expandedProfileData: function() { return profile }, defaultConfig: {
                    settingsSearchHighlightColor: "#ffbf47", settingsSearchHighlightBorderWidth: 2,
                    settingsSearchMatchCountFontSize: 8, settingsSearchVisible: true, settingsShowDescriptions: true,
                    settingsFontScale: 100, settingsUiScale: 100
                },
                defaultModuleBlurEnabled: { settings: true }, moduleBlurEnabled: { settings: false },
                resetUnavailable: function(message) { throw new Error(message) },
                save: function() { saveCount++ }
            }
            var config = { uiScale: 80, fontScale: 80, settingsUiScale: 80, settingsFontScale: 80, monitorName: "DP-1" }
            Resets.resetGeneralSettings(owner, config)
            Test.deepSame([config.uiScale, config.fontScale], [125, 90], "Interface reset restores module scales")
            Test.same(saveCount, 1, "Interface reset saves once")
            Resets.resetSettingsWindow(owner, config)
            Test.deepSame([config.settingsUiScale, config.settingsFontScale], [110, 120], "Settings-window reset restores its independent scales")
            Test.same(saveCount, 2, "Settings-window reset saves once")
        })

        Test.finish("settings-ui-scale-profile-reset", 5)
    }
}
