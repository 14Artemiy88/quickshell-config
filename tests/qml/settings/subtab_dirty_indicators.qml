import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsResetVisibility.js" as ResetVisibility
import "../../../js/settings/SettingsSubTabScopes.js" as SubTabScopes
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: group; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsGroup.qml"); blockLoading: true; printErrors: false }
    FileView { id: pageHost; path: Qt.resolvedUrl("../../../components/settings/SettingsPageHost.qml"); blockLoading: true; printErrors: false }
    FileView { id: pageHeading; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsPageHeading.qml"); blockLoading: true; printErrors: false }
    FileView { id: savePrimitive; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsSaveButton.qml"); blockLoading: true; printErrors: false }
    FileView { id: cpuSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsCpuRamSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: weatherSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWeatherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: timersSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsTimersSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: calendarSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsCalendarSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: windowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: modulesSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: colorsSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsColorsSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()
        var owner = { activeProfile: "Work", profiles: { Work: {} }, resetOverrides: {},
                      colorNames: ["accent", "settingsBackground", "settingsBorder"] }
        function has(scope, argument) {
            return ResetVisibility.hasResetChanges(owner, owner.activeProfile, owner.profiles,
                                                   owner.colorNames, scope, argument)
        }
        function spec(page, sub) { return SubTabScopes.changeSpec(page, sub) }
        function overrides(value) { owner.resetOverrides = value }

        Test.runCase("subtab dirty markers consume narrow sparse selectors", function() {
            Test.check(settingsSource.text().indexOf("SettingsResetVisibility.hasResetChanges(root, activeProfile, profiles, colorNames, scope, argument)") >= 0,
                       "Settings delegates reset visibility to the production helper")
            Test.check(navigation.text().indexOf("return SettingsSubTabScopes.changeSpec(pageId, sub)") >= 0,
                       "navigation delegates subtab mapping to the production helper")
            overrides({ weatherIconSize: 48 })
            Test.same(has("keys", spec("weather", 1)), true, "Weather Now sees its changed icon setting")
            Test.same(has("keys", spec("weather", 2)), false, "Weather Hourly ignores a Now-only change")
            overrides({ weatherHourlyIntervalMinutes: 90 })
            Test.same(has("keys", spec("weather", 2)), false, "hourly refresh interval belongs to General")
            overrides({ weatherHourlyCount: 8 })
            Test.same(has("keys", spec("weather", 2)), true, "Hourly layout sees its own keys")
            overrides({ animationTimerOptionsDuration: 500 })
            Test.same(has("keys", spec("timers", 5)), true, "Timer Options sees options-popup animation changes")
            overrides({ timerOptionsDurationIconSize: 28 })
            Test.same(has("keys", spec("timers", 5)), true, "Timer Options sees action icon appearance changes")
            Test.same(has("keys", spec("timers", 4)), false, "Options animation does not light Timer Animations")
            overrides({ topAppsCpuBarColor: "#123456" })
            Test.same(has("keys", spec("cpuRam", 2)), true, "Top Apps subtab detects colors in nested palette map")
            overrides({ settingsTabLabels: { weather: "Forecast" } })
            Test.same(has("keys", spec("settingsWindow", 2)), true, "Settings Window Tabs detects custom labels")
            Test.same(has("keys", spec("settingsWindow", 1)), false, "custom labels do not light Window subtab")
            overrides({ colors: { settingsBackground: "#202020" } })
            Test.same(has("keys", spec("settingsWindow", 1)), true, "nested Settings background marks Window subtab")
            overrides({ moduleBlurEnabled: { settings: true } })
            Test.same(has("keys", spec("settingsWindow", 1)), true, "nested Settings blur marks Window subtab")
        })

        Test.runCase("Launcher shared arrays light only their owning subtab", function() {
            overrides({ launcherDisabledBuiltinActions: ["tab.apps"] })
            Test.same(has("keys", spec("launcherActions", 0)), true, "Transitions sees its disabled tab action")
            Test.same(has("keys", spec("launcherActions", 1)), false, "Tools ignores a transitions-only change")
            overrides({ launcherDisabledBuiltinActions: ["tool.emoji"] })
            Test.same(has("keys", spec("launcherActions", 0)), false, "Transitions ignores a tools-only change")
            Test.same(has("keys", spec("launcherActions", 1)), true, "Tools sees its disabled tool")
            overrides({ launcherDisabledBuiltinActions: ["tab.network", "tool.wallpapers"] })
            Test.same(has("keys", spec("launcherActions", 0)), true, "Transitions detects its entries in mixed override")
            Test.same(has("keys", spec("launcherActions", 1)), true, "Tools detects its entries in mixed override")
            overrides({ launcherDisabledBuiltinActions: [] })
            Test.same(has("keys", spec("launcherActions", 0)), false, "empty disabled-action array does not mark Transitions")
            Test.same(has("keys", spec("launcherActions", 1)), false, "empty disabled-action array does not mark Tools")
            overrides({ colors: { topAppsCpuBarColor: "#123456" } })
            Test.check(cpuSection.text().indexOf('changeKeys: ({ nested: { colors: ["topAppsCpuBarColor"') >= 0,
                       "Top Apps color frame watches nested color keys")
            Test.same((launcherSection.text().match(/changeKeys: \(\{ arrayContains: \{ launcherDisabledBuiltinActions:/g) || []).length,
                      2, "Launcher built-in frames use separate array selectors")
        })

        Test.runCase("frame markers are optional, precise and tied to visible headings", function() {
            Test.check(group.text().indexOf("property var changeKeys: null") >= 0, "SettingsGroup exposes optional selector")
            Test.check(group.text().indexOf('root.settings.hasResetChanges("keys", root.changeKeys)') >= 0,
                       "frame marker reuses cached sparse overrides")
            Test.check(group.text().indexOf("visible: root.hasHeading && root.modified") >= 0,
                       "frame marker only displays beside a visible heading")
            var checks = [
                [weatherSection.text(), 'heading: "Температура комфорта"'],
                [weatherSection.text(), 'heading: "Стрелка ветра"'],
                [timersSection.text(), 'heading: "Анимация окна опций"'],
                [timersSection.text(), 'heading: "Иконки окна опций"'],
                [calendarSection.text(), 'heading: "Показ"']
            ]
            for (var i = 0; i < checks.length; ++i)
                Test.check(checks[i][0].indexOf(checks[i][1] + "\n        changeKeys:") >= 0,
                           checks[i][1] + " has a frame-level change selector")
            Test.check(windowSection.text().indexOf('settingsWindowColumn.settings.hasResetChanges("keys", ({ keys: ["settingsNavigationOrder", "settingsTabLabels"] }))') >= 0,
                       "tab editor keeps one shared dirty marker for the grouped editor")
        })

        Test.runCase("shared page headings retain compact Save All actions", function() {
            Test.same(pageHeading.text().indexOf('text: "Всё"') < 0, true, "Save All no longer renders its text label")
            Test.check(pageHeading.text().indexOf('iconText: "󰆔"') >= 0, "Save All keeps paired-diskette glyph")
            Test.check(modulesSection.text().indexOf("SettingsPageHeading {") >= 0
                       && colorsSection.text().indexOf("SettingsPageHeading {") >= 0,
                       "Modules and Themes use the common page heading")
            Test.check(pageHost.text().indexOf("modified: root.host && root.host.settingsSubTabHasChanges(root.host.currentPageId, index)") >= 0,
                       "subtabs bind modified state to exact scope")
            Test.check(pageHost.text().indexOf("SettingsPageHeading {") >= 0, "common pages use reusable heading")
            Test.check(pageHeading.text().indexOf("SettingsSaveButton {") >= 0
                       && pageHeading.text().indexOf("actionAvailable: root.canSaveAll") >= 0,
                       "Save All uses shared action primitive")
            Test.check(savePrimitive.text().indexOf("width: 30\n    height: 30") >= 0,
                       "shared Save action keeps compact icon-button dimensions")
            Test.check(widget.text().indexOf("settingsSubTabHasChanges(pageId, sub)") >= 0,
                       "SettingsWidget preserves its subtab dirty-state host API")
        })

        Test.finish("settings-subtab-dirty-indicators", 4)
    }
}
