import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsApplyCore.js" as SettingsApplyCore
import "../../../js/settings/SettingsApplyState.js" as SettingsApplyState
import "../../../js/settings/SettingsProfiles.js" as SettingsProfiles
import "../../../js/settings/SettingsResets.js" as SettingsResets
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: timerOptions; path: Qt.resolvedUrl("../../../components/TimerOptions.qml"); blockLoading: true; printErrors: false }
    FileView { id: timerWidget; path: Qt.resolvedUrl("../../../components/TimerWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: timerSettings; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsTimersSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsNavigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: topAppsSource; path: Qt.resolvedUrl("../../../components/TopApps.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsCpuRam; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsCpuRamSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_timer_color_controls_ui.sh.
        Test.runCase("Timer random color mode and range normalize on load", function() {
            var config = {}
            SettingsApplyCore.apply({}, config, {
                timerRandomColorMode: "custom", timerRandomColorMin: "#123456", timerRandomColorMax: "#ABCDEF"
            })
            Test.same(config.timerRandomColorMode, "custom", "custom range mode is retained")
            Test.same(config.timerRandomColorMin, "#123456", "valid minimum endpoint is retained")
            Test.same(config.timerRandomColorMax, "#abcdef", "maximum endpoint canonicalizes")
            SettingsApplyCore.apply({}, config, { timerRandomColorMode: "bogus", timerRandomColorMin: "red" })
            Test.same(config.timerRandomColorMode, "full", "unknown mode falls back to full spectrum")
            Test.same(config.timerRandomColorMin, "#000000", "invalid minimum endpoint falls back to black")
            Test.check(timerOptions.text().indexOf("function openColorEditor()") >= 0 && timerOptions.text().indexOf('"set_color"') >= 0,
                       "manual color editor is connected to serialized set_color action")
            Test.check(timerSettings.text().indexOf('targetProperty: "timerRandomColorMin"') >= 0 && timerSettings.text().indexOf('targetProperty: "timerRandomColorMax"') >= 0,
                       "Timer settings expose both range endpoints")
        })

        // Port of test_timer_options_action_icon_settings.sh.
        Test.runCase("Timer options icon sizes and order normalize deterministically", function() {
            var config = {}
            SettingsApplyCore.apply({}, config, {
                timerOptionsCommentIcon: "C", timerOptionsCommentIconEnabled: false, timerOptionsCommentIconSize: 77,
                timerOptionsDurationIcon: "D", timerOptionsDurationIconEnabled: true, timerOptionsDurationIconSize: 5,
                timerOptionsRefreshIcon: "R", timerOptionsRefreshIconEnabled: false, timerOptionsRefreshIconSize: 18,
                timerOptionsPauseIcon: "P", timerOptionsPauseIconEnabled: true, timerOptionsPauseIconSize: 24,
                timerOptionsColorIcon: "K", timerOptionsColorIconEnabled: true, timerOptionsColorIconSize: 27,
                timerOptionsActionIconOrder: ["color", "duration", "duration", "unknown"]
            })
            Test.same(config.timerOptionsCommentIcon, "C", "comment glyph restores")
            Test.same(config.timerOptionsCommentIconEnabled, false, "comment visibility restores")
            Test.same(config.timerOptionsCommentIconSize, 40, "comment icon size clamps high")
            Test.same(config.timerOptionsDurationIconSize, 8, "duration icon size clamps low")
            Test.same(config.timerOptionsRefreshIcon, "R", "refresh glyph restores")
            Test.same(config.timerOptionsPauseIcon, "P", "pause glyph restores")
            Test.same(config.timerOptionsColorIconSize, 27, "color icon size remains in range")
            Test.deepSame(config.timerOptionsActionIconOrder, ["color", "duration", "comment", "refresh", "toggle_pause"],
                          "duplicates and unknown IDs are removed; missing actions append in canonical order")
            Test.check(timerOptions.text().indexOf("root.actionIconItems") >= 0 && timerSettings.text().indexOf("timerOptionsActionIconOrderNormalized()") >= 0,
                       "popup rendering and Settings share normalized action order")
        })

        // Port of test_timer_options_animation_schema_migration.sh.
        Test.runCase("legacy Timer popup animation migrates while current values stay independent", function() {
            var owner = { profileDefaults: { animationTimerVisibilityStyle: "fade", animationTimerOptionsVisibilityStyle: "fade", colors: { accent: "#ffffff" } }, colorNames: ["accent"] }
            var oldStored = {
                settingsPersistenceFormat: "profile-overrides-v1", profileStorageFormat: "sparse-v1", activeProfile: "Work",
                profiles: { Work: { animationTimerVisibilityStyle: "slideLeft", colors: { accent: "#ffffff" } } },
                profileOverrides: { animationTimerVisibilityStyle: "slideRight" }
            }
            var migrated = SettingsProfiles.expandStoredSettings(owner, oldStored)
            Test.same(migrated.profiles.Work.animationTimerOptionsVisibilityStyle, "slideLeft", "legacy profile inherits shared Timer style")
            Test.same(migrated.animationTimerOptionsVisibilityStyle, "slideRight", "legacy root override migrates independently")
            var currentStored = {
                settingsPersistenceFormat: "profile-overrides-v1", settingsSchemaVersion: 1, profileStorageFormat: "sparse-v1",
                activeProfile: "Work", profiles: { Work: { animationTimerVisibilityStyle: "slideLeft", colors: { accent: "#ffffff" } } }, profileOverrides: {}
            }
            var current = SettingsProfiles.expandStoredSettings(owner, currentStored)
            Test.same(current.animationTimerOptionsVisibilityStyle, "fade", "current schema keeps independent default")
            Test.same(current.profiles.Work.animationTimerOptionsVisibilityStyle, undefined, "sparse profile omits inherited popup style")
        })

        // Port of test_timer_options_reset_restores_popup_animation.sh.
        Test.runCase("Timer Reset restores popup animation and does not lose ordinary timer options", function() {
            var config = { animationTimerVisibilityStyle: "fade", animationTimerOptionsVisibilityStyle: "slideLeft", animationTimerOptionsDuration: 200, timerWheelStep: 1 }
            var profile = { animationTimerVisibilityStyle: "fade", animationTimerOptionsVisibilityStyle: "fade", animationTimerOptionsDuration: 300, timerWheelStep: 2, timerPresetDefaults: [5, 10] }
            var owner = { activeProfile: "Work", profiles: { Work: profile }, expandedProfileData: function() { return profile }, timerPresetDefaults: [5, 10], timerPresets: [5, 10], saved: false,
                          save: function() { this.saved = true }, resetUnavailable: function(message) { throw new Error(message) } }
            SettingsResets.resetTimerSettings(owner, config)
            Test.same(config.animationTimerOptionsVisibilityStyle, "fade", "popup animation returns to profile value")
            Test.same(config.animationTimerOptionsDuration, 300, "popup duration returns to profile value")
            Test.same(config.timerWheelStep, 2, "ordinary Timer setting also resets")
            Test.deepSame(owner.timerPresets, [5, 10], "Timer presets restore from profile")
            Test.same(owner.saved, true, "reset persists once")
            Test.check(settingsNavigation.text().indexOf('case "timers": settings.resetTimerSettings(); break') >= 0,
                       "Timer page routes to its dedicated reset")
        })

        // Port of test_top_apps_bar_reset_scope.sh.
        Test.runCase("CPU Reset restores only the four Top Apps profile colors", function() {
            var colorKeys = ["topAppsCpuBarColor", "topAppsCpuBarTrackColor", "topAppsRamBarColor", "topAppsRamBarTrackColor"]
            var profile = { colors: { topAppsCpuBarColor: "#111111", topAppsCpuBarTrackColor: "#222222", topAppsRamBarColor: "#333333", topAppsRamBarTrackColor: "#444444" } }
            var config = { topAppsCpuBarColor: "#aaaaaa", topAppsCpuBarTrackColor: "#bbbbbb", topAppsRamBarColor: "#cccccc", topAppsRamBarTrackColor: "#dddddd", text: "#abcdef" }
            var owner = { activeProfile: "main", profiles: { main: profile }, expandedProfileData: function() { return profile }, saveCount: 0,
                          save: function() { this.saveCount++ }, resetUnavailable: function(message) { throw new Error(message) } }
            SettingsResets.resetCpuSettings(owner, config)
            for (var i = 0; i < colorKeys.length; ++i)
                Test.same(config[colorKeys[i]], profile.colors[colorKeys[i]], colorKeys[i] + " restored from sparse profile colors")
            Test.same(config.text, "#abcdef", "unrelated text color is untouched")
            Test.same(owner.saveCount, 1, "CPU reset saves once")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "cpu", undefined, ["colors", "topAppsCpuBarColor"]), true,
                      "Top Apps colors participate in CPU/RAM page Save scope")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "cpu", undefined, ["colors", "text"]), false,
                      "unrelated palette text remains outside CPU/RAM Save scope")
        })

        // Port of test_top_apps_split_modules.sh.
        Test.runCase("legacy combined Top Apps module and geometry split into CPU and RAM", function() {
            Test.deepSame(SettingsApplyState.migrateLegacyTopAppsMap({ topApps: false }), { topAppsCpu: false, topAppsRam: false },
                          "legacy enabled state applies to both new modules")
            Test.deepSame(SettingsApplyState.migrateLegacyTopAppsMap({ topApps: true, topAppsCpu: false }), { topAppsCpu: false, topAppsRam: true },
                          "explicit CPU override wins while RAM inherits legacy state")
            Test.deepSame(SettingsApplyState.splitLegacyTopAppsGeometry([12, 20, 301, 198]), [[12, 20, 301, 96], [12, 121, 301, 96]],
                          "legacy window is split with five-pixel gap")
            var full = SettingsSchema.normalizeProfile({ modules: { topApps: false }, geometry: { topApps: [12, 20, 301, 198] } }, false)
            Test.same(full.geometry.topApps, undefined, "legacy geometry key is removed")
            Test.deepSame(full.geometry.topAppsCpu, [12, 20, 301, 96], "CPU geometry gets first half")
            Test.deepSame(full.geometry.topAppsRam, [12, 121, 301, 96], "RAM geometry gets second half")
            Test.same(full.modules.topAppsCpu, false, "legacy visibility migrates to CPU")
            Test.same(full.modules.topAppsRam, false, "legacy visibility migrates to RAM")
            Test.check(topAppsSource.text().indexOf('sectionModuleName: sectionType === "ram" ? "topAppsRam" : "topAppsCpu"') >= 0,
                       "runtime modules are independent surfaces")
            Test.check(settingsCpuRam.text().indexOf("topAppsCpuBarColor") >= 0 && settingsCpuRam.text().indexOf("topAppsRamBarColor") >= 0,
                       "CPU/RAM settings retain independent bar appearance")
        })

        Test.finish("timer-random-color-settings", 6)
    }
}
