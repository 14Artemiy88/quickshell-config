import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsResetVisibility.js" as ResetVisibility
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()
        var owner = {
            activeProfile: "Work",
            profiles: { Work: {} },
            resetOverrides: {},
            colorNames: ["accent", "settingsBackground", "settingsBorder"]
        }
        function has(scope, argument) {
            return ResetVisibility.hasResetChanges(owner, owner.activeProfile, owner.profiles,
                                                   owner.colorNames, scope, argument)
        }
        function withOverrides(value) { owner.resetOverrides = value }

        Test.runCase("Settings delegates reset visibility to the production helper", function() {
            Test.check(settingsSource.text().indexOf(
                "SettingsResetVisibility.hasResetChanges(root, activeProfile, profiles, colorNames, scope, argument)") >= 0,
                "Settings.qml delegates to the tested reset visibility implementation")
        })

        Test.runCase("module and Settings-window reset scopes stay independent", function() {
            withOverrides({ moduleBlurEnabled: { settings: true } })
            Test.same(has("modules"), false, "module-list reset stays hidden for Settings-window blur alone")
            Test.same(has("settingsWindow"), true, "Settings-window reset detects its blur override")
            Test.same(has("all"), true, "reset-all includes Settings-window blur")
            withOverrides({ moduleBlurEnabled: { launcher: true } })
            Test.same(has("modules"), true, "module-list reset includes launcher module blur")
            Test.same(has("module", "launcher"), true, "launcher module reset detects launcher blur")
            withOverrides({ modules: { time: false }, moduleBlurEnabled: { settings: true } })
            Test.same(has("modules"), true, "a resettable module override keeps module-list Reset visible")
        })

        Test.runCase("nested palette colors and theme identity use the correct page scopes", function() {
            withOverrides({ colors: { settingsBackground: "#111111" } })
            Test.same(has("settingsWindow"), true, "Settings-window reset detects nested background color")
            Test.same(has("all"), true, "reset-all includes nested Settings-window background color")
            withOverrides({ colors: { settingsBorder: "#222222" } })
            Test.same(has("settingsWindow"), true, "Settings-window reset detects nested border color")
            withOverrides({ colors: { accent: "#123456" } })
            Test.same(has("settingsWindow"), false, "unrelated palette color does not enable Settings-window Reset")
            withOverrides({ colors: { topAppsCpuBarColor: "#123456" } })
            Test.same(has("cpu"), true, "CPU/RAM reset detects nested Top Apps CPU bar color")
            Test.same(has("module", "cpu"), false, "Top Apps palette does not mark CPU widget row")
            Test.same(has("all"), true, "reset-all includes Top Apps palette overrides")
            withOverrides({ colors: { topAppsRamBarTrackColor: "#654321" } })
            Test.same(has("cpu"), true, "CPU/RAM reset detects inactive RAM track color")
            withOverrides({ colors: { accent: "#abcdef" } })
            Test.same(has("cpu"), false, "unrelated theme color does not enable CPU/RAM Reset")
            withOverrides({ activeTheme: "Alternate Theme" })
            Test.same(has("themes"), true, "theme scope detects activeTheme identity changes")
            Test.same(has("all"), true, "reset-all detects activeTheme identity changes")
            withOverrides({ colors: { accent: "#123456" } })
            Test.same(has("themes"), true, "theme-level reset detects any palette color override")
        })

        Test.runCase("module rows exclude settings owned by sibling reset scopes", function() {
            withOverrides({ timerWheelStep: 3 })
            Test.same(has("module", "time"), false, "clock row does not claim timer settings")
            Test.same(has("module", "timer"), true, "timer row detects timer-prefixed settings")
            withOverrides({ animationTimerVisibilityStyle: "slide" })
            Test.same(has("module", "timer"), false, "timer row excludes timer animation settings it does not reset")
            Test.same(has("timer"), true, "Timer page reset includes animationTimer settings")
            withOverrides({ animationTimerOptionsVisibilityStyle: "slideUp" })
            Test.same(has("module", "timer"), false, "timer row excludes options-popup animation")
            Test.same(has("timer"), true, "Timer page reset includes options-popup animation")
            withOverrides({ topAppsFontSize: 13 })
            Test.same(has("module", "cpu"), false, "CPU row excludes Top Apps-only settings")
            Test.same(has("module", "topAppsCpu"), true, "Top Apps CPU row detects its configuration")
            Test.same(has("cpu"), true, "CPU/RAM page reset includes Top Apps subsettings")
            withOverrides({ cpuGraphMode: "bars" })
            Test.same(has("module", "cpu"), false, "CPU row excludes graph-mode-only setting")
            Test.same(has("module", "cpuGraph"), true, "CPU Graph row detects graph mode")
            Test.same(has("cpu"), true, "CPU/RAM page reset detects graph mode")
            withOverrides({ cpuGraphBarWidth: 4 })
            Test.same(has("module", "cpu"), true, "CPU row also restores shared graph bar width")
            Test.same(has("module", "cpuGraph"), true, "CPU Graph row restores shared graph bar width")
        })

        Test.runCase("representative page scopes and empty states stay consistent", function() {
            var scopeSamples = [
                ["general", { fontSize: 15 }], ["timer", { timerWheelStep: 3 }],
                ["player", { playerFont: "Custom Font" }], ["weather", { weatherIconSize: 34 }],
                ["cava", { cavaBars: 32 }], ["cpu", { topAppsFontSize: 12 }],
                ["network", { networkTopPadding: 9 }], ["volume", { volumeMainRowHeight: 22 }],
                ["calendar", { calendarDayFontSize: 12 }], ["mopidy", { mopidyHideTopPanel: true }],
                ["launcher", { launcherTitleText: "Run" }],
                ["settingsWindow", { settingsNavigationOrder: { groupOrder: ["general"], pagesByGroup: { general: ["general"] } } }],
                ["notifications", { notificationsCardWidth: 420 }], ["modules", { modules: { time: false } }]
            ]
            for (var i = 0; i < scopeSamples.length; ++i) {
                withOverrides(scopeSamples[i][1])
                Test.same(has(scopeSamples[i][0]), true, scopeSamples[i][0] + " detects a representative override")
                Test.same(has("all"), true, "reset-all includes " + scopeSamples[i][0] + " override")
            }
            withOverrides({ settingsTabLabels: { general: "Workspace" } })
            Test.same(has("settingsWindow"), true, "Settings-window Reset includes custom tab labels")
            withOverrides({})
            Test.same(has("settingsWindow"), false, "Settings-window Reset stays hidden with no relevant overrides")
            Test.same(has("all"), false, "reset-all stays hidden when sparse overrides are empty")
        })

        Test.finish("settings-reset-visibility", 5)
    }
}
