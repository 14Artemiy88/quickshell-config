import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/AnimationCurves.js" as AnimationCurves
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../../../js/settings/SettingsProfiles.js" as SettingsProfiles
import "../../../js/settings/SettingsApplyCore.js" as SettingsApplyCore
import "../../../js/settings/SettingsResets.js" as SettingsResets
import "../../../js/settings/SettingsResetVisibility.js" as SettingsResetVisibility
import "../../../js/settings/SettingsPageRegistry.js" as SettingsPageRegistry
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: timeWidget; path: Qt.resolvedUrl("../../../components/TimeWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: timeSettings; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsTimeSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: widgetWindow; path: Qt.resolvedUrl("../../../components/WidgetWindow.qml"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }
    FileView { id: animatedVisibility; path: Qt.resolvedUrl("../../../components/primitives/AnimatedVisibility.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_clock_settings_integration.sh.
        Test.runCase("Clock font fields restore, stay page-scoped and reset together", function() {
            var config = {}
            SettingsApplyCore.apply({}, config, {
                clockFont: "  Clock\nFont  ", clockDateFont: "  Date\tFont ", clockFontSize: 999, clockDateFontSize: 1,
                clockWeekdayFont: "  Week\tFont ", clockWeekdayFontSize: 100,
                clockTimeOffsetX: -999, clockTimeOffsetY: 999,
                clockDateOffsetX: 35, clockDateOffsetY: -45,
                clockWeekdayOffsetX: 999, clockWeekdayOffsetY: -999
            })
            Test.same(config.clockFont, "Clock Font", "clock font strips controls")
            Test.same(config.clockDateFont, "Date Font", "date font strips controls")
            Test.same(config.clockFontSize, 72, "clock size clamps high")
            Test.same(config.clockDateFontSize, 12, "date size clamps low")
            Test.same(config.clockWeekdayFont, "Week Font", "weekday font strips controls")
            Test.same(config.clockWeekdayFontSize, 24, "weekday size clamps high")
            Test.same(config.clockTimeOffsetX, -100, "time X offset clamps low")
            Test.same(config.clockTimeOffsetY, 100, "time Y offset clamps high")
            Test.same(config.clockDateOffsetX, 35, "date X offset is stored")
            Test.same(config.clockDateOffsetY, -45, "date Y offset is stored")
            Test.same(config.clockWeekdayOffsetX, 100, "weekday X offset clamps high")
            Test.same(config.clockWeekdayOffsetY, -100, "weekday Y offset clamps low")
            var profile = { clockFont: "", clockDateFont: "", clockFontSize: 55, clockDateFontSize: 25,
                            clockWeekdayFont: "Ubuntu", clockWeekdayFontSize: 15,
                            clockTimeOffsetX: 4, clockTimeOffsetY: -6,
                            clockDateOffsetX: -8, clockDateOffsetY: 9,
                            clockWeekdayOffsetX: 12, clockWeekdayOffsetY: -13 }
            var owner = { activeProfile: "Default", profiles: { Default: profile }, expandedProfileData: function() { return profile }, saved: false,
                          save: function() { this.saved = true }, resetUnavailable: function(message) { throw new Error(message) } }
            SettingsResets.resetClockSettings(owner, config)
            Test.same(config.clockFont, "", "Clock reset restores inherited family")
            Test.same(config.clockFontSize, 55, "Clock reset restores profile size")
            Test.same(config.clockWeekdayFont, "Ubuntu", "Clock reset restores weekday family")
            Test.same(config.clockTimeOffsetX, 4, "Clock reset restores time X")
            Test.same(config.clockTimeOffsetY, -6, "Clock reset restores time Y")
            Test.same(config.clockDateOffsetX, -8, "Clock reset restores date X")
            Test.same(config.clockDateOffsetY, 9, "Clock reset restores date Y")
            Test.same(config.clockWeekdayOffsetX, 12, "Clock reset restores weekday X")
            Test.same(config.clockWeekdayOffsetY, -13, "Clock reset restores weekday Y")
            Test.same(owner.saved, true, "Clock reset persists once")
            Test.same(SettingsProfiles.modulePathMatches(["clockDateFont"], "time"), true, "date font belongs to Clock module")
            Test.same(SettingsProfiles.modulePathMatches(["timerFont"], "time"), false, "Timer font stays outside Clock scope")
            Test.check(timeWidget.text().indexOf("Config.clockFont || Config.ledFont") >= 0 &&
                       timeSettings.text().indexOf('searchPrefix: "clock-time-text"') >= 0,
                       "Clock runtime and searchable settings expose the font override")
            Test.check(timeWidget.text().indexOf("Config.clockTimeOffsetX") >= 0 &&
                       timeWidget.text().indexOf("Config.clockDateOffsetY") >= 0 &&
                       timeWidget.text().indexOf("Config.clockWeekdayOffsetX") >= 0,
                       "all clock text roles have independent X/Y positioning")
        })

        Test.runCase("Clock typography remains connected to shared profile Save/Reset actions", function() {
            var clockKeys = ["clockFont", "clockFontSize", "clockTimeColor", "clockTimeOffsetX", "clockTimeOffsetY",
                             "clockDateFont", "clockDateFontSize", "clockDateColor", "clockDateOffsetX", "clockDateOffsetY",
                             "clockWeekdayFont", "clockWeekdayFontSize", "clockWeekdayColor", "clockWeekdayOffsetX", "clockWeekdayOffsetY"]
            Test.same(SettingsPageRegistry.saveScopeForPageId("time", 0), "clock",
                      "Clock page resolves its shared profile action scope")
            for (var i = 0; i < clockKeys.length; ++i) {
                var overrides = {}
                overrides[clockKeys[i]] = (clockKeys[i].indexOf("Font") >= 0 && clockKeys[i].indexOf("Size") < 0) ? "Custom" : 7
                var owner = { activeProfile: "Work", profiles: { Work: {} }, resetOverrides: overrides, colorNames: [] }
                Test.same(SettingsResetVisibility.hasResetChanges(owner, "Work", owner.profiles, [], "clock"), true,
                          clockKeys[i] + " enables the Clock page Save/Reset actions")
                Test.same(SettingsResetVisibility.hasResetChanges(owner, "Work", owner.profiles, [], "all"), true,
                          clockKeys[i] + " enables Save All")
                Test.same(SettingsResetVisibility.hasResetChanges(owner, "Work", owner.profiles, [], "module", "time"), true,
                          clockKeys[i] + " enables the Clock module Save/Reset actions")
                Test.same(SettingsProfiles.profileSavePathMatches(owner, "clock", null, [clockKeys[i]]), true,
                          clockKeys[i] + " is captured by a scoped Clock profile save")
            }
        })

        // Port of test_visibility_animation_easing_profiles.sh.
        Test.runCase("visibility easing profiles normalize legacy full and sparse data", function() {
            var keys = ["animationDashboardVisibilityProfile", "animationCalendarVisibilityProfile", "animationMopidyVisibilityProfile",
                        "animationNetworkVisibilityProfile", "animationTimerVisibilityProfile", "animationTimerOptionsVisibilityProfile",
                        "animationSettingsVisibilityProfile", "animationVolumeStreamsVisibilityProfile", "animationNotificationsVisibilityProfile"]
            var full = SettingsSchema.normalizeProfile({ animationCalendarVisibilityStyle: "slideUp" }, false)
            for (var i = 0; i < keys.length; ++i)
                Test.same(full[keys[i]], "ease-out", "full profile receives curve default " + keys[i])
            var sparse = SettingsSchema.normalizeProfile({ animationCalendarVisibilityStyle: "slideUp" }, true)
            for (var j = 0; j < keys.length; ++j)
                Test.same(sparse[keys[j]], undefined, "sparse profile omits inherited curve " + keys[j])
            Test.same(AnimationCurves.normalizeProfile("spatial"), "ease-out", "legacy spatial maps to ease-out")
            Test.same(AnimationCurves.normalizeProfile("expressive"), "ease-in-out", "legacy expressive maps to ease-in-out")
            Test.same(AnimationCurves.normalizeProfile("cubic-bezier(0.34, 1.56, 0.64, 1)"),
                      "cubic-bezier(0.34, 1.56, 0.64, 1)", "custom overshoot curve remains canonical")
            Test.check(animatedVisibility.text().indexOf("Config.animationBezierCurve(root.activeAnimationProfile, \"enter\")") >= 0,
                       "entrance transition consumes selected profile curve")
        })

        // Port of test_widget_window_animation_overscan.sh.
        Test.runCase("WidgetWindow overscan tracks true curve overshoot", function() {
            Test.same(AnimationCurves.overshootFactor("linear"), 0, "linear easing needs no overscan")
            Test.same(AnimationCurves.overshootFactor("ease-out"), 0, "standard ease-out remains in unit interval")
            Test.close(AnimationCurves.overshootFactor("cubic-bezier(0.34, 1.56, 0.64, 1)"), 0.098, 0.002,
                       "spring curve measures its actual CSS overshoot")
            Test.check(AnimationCurves.overshootFactor("cubic-bezier(0.34, -0.4, 0.64, 1)") > 0.05,
                       "negative undershoot is measured")
            var qml = widgetWindow.text()
            Test.check(qml.indexOf("AnimationCurves.overshootFactor(root.visibilityAnimationProfile)") >= 0,
                       "WidgetWindow derives overscan from the selected profile")
            Test.check(qml.indexOf("readonly property real visibilityOverscanY:") >= 0 &&
                       qml.indexOf("root.visibilityOverscanPhysicalY * 2") >= 0 &&
                       qml.indexOf("margins.top: root.offsetY - root.visibilityOverscanPhysicalY") >= 0,
                       "WidgetWindow retains the known-good v2326 symmetric profile-only overscan and saved anchor")
            Test.check(qml.indexOf("visibilitySlideDistanceY") < 0,
                       "no per-window full-travel reservation can perturb other slide animations")
            var shellQml = shellSource.text()
            var calendarStart = shellQml.indexOf("id: calendarWindow")
            var calendarEnd = shellQml.indexOf("id: volumesWindow", calendarStart)
            var calendarBlock = calendarStart >= 0 && calendarEnd > calendarStart
                ? shellQml.slice(calendarStart, calendarEnd) : ""
            Test.check(calendarBlock.indexOf("slideDistanceY: calendarWindow.animatedContentHeight") >= 0,
                       "Calendar slides by its full height rather than revealing only the final 64px")
            Test.check(shellSource.text().indexOf("visibilityAnimationProfile: Config.animationCalendarVisibilityProfile") >= 0,
                       "module window passes its per-module visibility curve")
        })

        Test.finish("settings-clock-widget-animation", 4)
    }
}
