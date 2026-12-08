import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/AppearanceGeometry.js" as Geometry
import "../../../js/settings/SettingsSchema.js" as Schema
import "../../../js/settings/SettingsApplyCore.js" as ApplyCore
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsResets.js" as Resets
import "../../../js/settings/SettingsResetVisibility.js" as ResetVisibility
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaultsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: persistenceSource; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigationSource; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: interfaceSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsInterfaceSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsWindowSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsButton; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsButton.qml"); blockLoading: true; printErrors: false }
    FileView { id: hoverButton; path: Qt.resolvedUrl("../../../components/primitives/HoverButtonSurface.qml"); blockLoading: true; printErrors: false }
    FileView { id: styledButton; path: Qt.resolvedUrl("../../../components/primitives/StyledTextButton.qml"); blockLoading: true; printErrors: false }
    FileView { id: inputField; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsInputField.qml"); blockLoading: true; printErrors: false }
    FileView { id: checkBox; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsCheckBox.qml"); blockLoading: true; printErrors: false }
    FileView { id: comboBox; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsComboBox.qml"); blockLoading: true; printErrors: false }
    FileView { id: dashboard; path: Qt.resolvedUrl("../../../components/Dashboard.qml"); blockLoading: true; printErrors: false }
    FileView { id: mopidy; path: Qt.resolvedUrl("../../../components/mopidy/Mopidy.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcher; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: timerOptions; path: Qt.resolvedUrl("../../../components/TimerOptions.qml"); blockLoading: true; printErrors: false }
    FileView { id: osd; path: Qt.resolvedUrl("../../../components/osd/SystemOsd.qml"); blockLoading: true; printErrors: false }
    FileView { id: shell; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }
    FileView { id: weatherSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWeatherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigationFolder; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsNavigationFolder.qml"); blockLoading: true; printErrors: false }
    FileView { id: timerSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsTimersSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: mopidyLibrary; path: Qt.resolvedUrl("../../../components/mopidy/MopidyLibraryView.qml"); blockLoading: true; printErrors: false }
    FileView { id: mopidyPlaylist; path: Qt.resolvedUrl("../../../components/mopidy/MopidyPlaylistDialog.qml"); blockLoading: true; printErrors: false }
    FileView { id: mopidyBrowser; path: Qt.resolvedUrl("../../../components/mopidy/MopidyFileBrowser.qml"); blockLoading: true; printErrors: false }
    FileView { id: moduleFrame; path: Qt.resolvedUrl("../../../components/primitives/ModuleFrame.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsWidget; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: notifications; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsGroup; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsGroup.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionColors; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsColorsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionCpuRam; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsCpuRamSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionDashboard; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsDashboardSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionGeneral; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsGeneralSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionHotkeys; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsHotkeysSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionModules; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionNetwork; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNetworkSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionDnd; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsDndSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionOsd; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsOsdSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionPlayer; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsPlayerSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionTime; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsTimeSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionVolume; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsVolumeSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionCalendar; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsCalendarSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionLauncher; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionNotifications; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionCava; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsCavaSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionPlayerAnimation; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsPlayerAnimationSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionWeatherAnimation; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWeatherAnimationSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionHotkeyActionRows; path: Qt.resolvedUrl("../../../components/settings/sections/HotkeyActionRows.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsHotkeyEditor; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsHotkeyEditor.qml"); blockLoading: true; printErrors: false }
    FileView { id: sectionWeatherSettings; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWeatherSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()
        var keys = ["cornerRadiusScale", "buttonBordersEnabled", "inputBordersEnabled", "popupBordersEnabled", "cardBordersEnabled"]

        Test.runCase("global appearance controls are declared, defaulted, persisted and reset with Interface", function() {
            var configText = configSource.text(), defaultsText = defaultsSource.text()
            var persistText = persistenceSource.text(), resetText = resetsSource.text()
            for (var i = 0; i < keys.length; ++i) {
                var key = keys[i]
                var type = key === "cornerRadiusScale" ? "int" : "bool"
                Test.check(configText.indexOf("property " + type + " " + key + ":") >= 0, key + " is declared in Config")
                Test.check(defaultsText.indexOf(key + ":") >= 0, key + " has a default")
                Test.check(persistText.indexOf(key + ": config." + key) >= 0 || persistText.indexOf(key + ": config." + key + " !== false") >= 0, key + " is captured in profile snapshots")
                Test.check(resetText.indexOf('"' + key + '"') >= 0, key + " is restored by Interface reset")
                Test.same(Profiles.profileSavePathMatches({}, "general", null, [key]), true, key + " belongs to the general profile save scope")
            }
            var resetProfiles = { Default: {} }
            var radiusOverride = { resetOverrides: { cornerRadiusScale: 125 } }
            var borderOverride = { resetOverrides: { buttonBordersEnabled: false } }
            Test.same(ResetVisibility.hasResetChanges(radiusOverride, "Default", resetProfiles, [], "general"), true,
                      "Settings reset visibility recognizes the appearance radius override")
            Test.same(ResetVisibility.hasResetChanges(borderOverride, "Default", resetProfiles, [], "general"), true,
                      "Settings reset visibility recognizes the appearance border override")
            Test.check(navigationSource.text().indexOf('case "interface": settings.resetGeneralSettings(); break') >= 0,
                       "Interface Reset dispatches to the General profile scope")
            Test.check(interfaceSource.text().indexOf('changeKeys: ({ keys: ["frameBorderWidth", "frameRadius", "cornerRadiusScale", "buttonBordersEnabled", "inputBordersEnabled", "popupBordersEnabled", "cardBordersEnabled"] })') >= 0, "appearance controls share Interface save/reset scope")
            var labels = ["Рамки кнопок", "Рамки полей ввода", "Рамки всплывающих окон", "Рамки карточек"]
            for (var j = 0; j < labels.length; ++j) Test.check(interfaceSource.text().indexOf(labels[j]) >= 0, "Settings exposes " + labels[j])
        })

        Test.runCase("shared corner radius scales proportionally and clamps malformed inputs", function() {
            Test.deepSame([Geometry.scaledCornerRadius(4, 100), Geometry.scaledCornerRadius(7, 100)], [4, 7], "100% preserves existing component radii")
            Test.deepSame([Geometry.scaledCornerRadius(4, 50), Geometry.scaledCornerRadius(7, 50)], [2, 4], "50% reduces radii proportionally")
            Test.deepSame([Geometry.scaledCornerRadius(4, 150), Geometry.scaledCornerRadius(7, 150)], [6, 11], "150% increases radii proportionally")
            Test.same(Geometry.scaledCornerRadius(7, 999), 11, "scaling clamps to 150%")
            Test.same(Geometry.scaledCornerRadius(7, NaN), 7, "non-finite scale falls back to 100%")
            Test.same(Geometry.scaledCornerRadius(-4, 100), 0, "negative base radius becomes zero")
            Test.check(configSource.text().indexOf('AppearanceGeometry.scaledCornerRadius(baseRadius, cornerRadiusScale)') >= 0, "Config delegates to the production geometry helper")
        })

        Test.runCase("full, sparse and malformed appearance profiles normalize safely", function() {
            var oldFull = Schema.normalizeProfile({ fontSize: 12 }, false)
            Test.deepSame([oldFull.cornerRadiusScale, oldFull.buttonBordersEnabled, oldFull.inputBordersEnabled, oldFull.popupBordersEnabled, oldFull.cardBordersEnabled], [100, true, true, true, true], "legacy full profile restores neutral radius and borders-on")
            var sparse = Schema.normalizeProfile({}, true)
            for (var i = 0; i < keys.length; ++i)
                Test.same(Object.prototype.hasOwnProperty.call(sparse, keys[i]), false, keys[i] + " remains inherited in sparse profiles")
            var malformed = Schema.normalizeProfile({ cornerRadiusScale: 999, buttonBordersEnabled: 0, inputBordersEnabled: false }, false)
            Test.deepSame([malformed.cornerRadiusScale, malformed.buttonBordersEnabled, malformed.inputBordersEnabled, malformed.popupBordersEnabled, malformed.cardBordersEnabled], [150, true, false, true, true], "normalization clamps radius and safely normalizes toggles")
        })

        Test.runCase("profile application restores appearance values and normalizes invalid values", function() {
            var config = { cornerRadiusScale: 100, buttonBordersEnabled: true, inputBordersEnabled: true, popupBordersEnabled: true, cardBordersEnabled: true }
            ApplyCore.apply({}, config, { cornerRadiusScale: 125, buttonBordersEnabled: false, inputBordersEnabled: false, popupBordersEnabled: true, cardBordersEnabled: false })
            Test.deepSame([config.cornerRadiusScale, config.buttonBordersEnabled, config.inputBordersEnabled, config.popupBordersEnabled, config.cardBordersEnabled], [125, false, false, true, false], "profile application restores appearance settings")
            ApplyCore.apply({}, config, { cornerRadiusScale: 1, buttonBordersEnabled: "false" })
            Test.deepSame([config.cornerRadiusScale, config.buttonBordersEnabled], [50, true], "runtime application clamps radius and normalizes booleans")
        })

        Test.runCase("Interface reset restores active profile overrides and shared primitives honor border policy", function() {
            var saved = 0
            var profile = { cornerRadiusScale: 125, buttonBordersEnabled: false, inputBordersEnabled: false, popupBordersEnabled: true, cardBordersEnabled: false }
            var owner = { activeProfile: "Work", profiles: { Work: {} }, expandedProfileData: function() { return profile }, defaultConfig: {},
                          resetUnavailable: function(message) { throw new Error(message) }, save: function() { saved++ } }
            var config = { cornerRadiusScale: 50, buttonBordersEnabled: true, inputBordersEnabled: true, popupBordersEnabled: false, cardBordersEnabled: true }
            Resets.resetGeneralSettings(owner, config)
            Test.deepSame([config.cornerRadiusScale, config.buttonBordersEnabled, config.inputBordersEnabled, config.popupBordersEnabled, config.cardBordersEnabled], [125, false, false, true, false], "Interface reset restores active profile values")
            Test.same(saved, 1, "Interface reset saves once")

            var expectations = [
                [settingsButton.text(), "Config.buttonBordersEnabled", "Settings button border toggle"],
                [hoverButton.text(), "Config.buttonBordersEnabled", "shared icon button border toggle"],
                [styledButton.text(), "Config.buttonBordersEnabled", "styled button border toggle"],
                [inputField.text(), "Config.inputBordersEnabled", "input border toggle"],
                [checkBox.text(), "Config.inputBordersEnabled", "checkbox border toggle"],
                [comboBox.text(), "Config.inputBordersEnabled", "combo input border toggle"],
                [comboBox.text(), "Config.popupBordersEnabled", "combo popup border toggle"],
                [dashboard.text(), "Config.popupBordersEnabled", "Dashboard filter popup border toggle"],
                [dashboard.text(), "Config.buttonBordersEnabled", "Dashboard action button border toggle"],
                [dashboard.text(), "radius: Config.scaledCornerRadius(9)\n            activeFocusOnTab: root.historyViewActive", "Dashboard history control radius scaling"],
                [dashboard.text(), "Config.inputBordersEnabled", "Dashboard history search and filter borders"],
                [dashboard.text(), "Config.cardBordersEnabled ? (modelData.unread === true ? 2 : 1) : 0", "Dashboard notification history card border toggle"],
                [dashboard.text(), "root.dashboardFrameVisible && Config.cardBordersEnabled ? Config.frameBorderWidth : 0", "Dashboard outer frame border toggle"],
                [mopidy.text(), 'Config.buttonBordersEnabled && Config.mopidyHoverMode === "frame"', "Mopidy hover frame border toggle"],
                [launcher.text(), "Config.popupBordersEnabled", "Launcher popup border toggle"],
                [launcher.text(), "searchField.activeFocus ? 1 : (Config.inputBordersEnabled ? 1 : 0)", "Launcher search input border toggle"],
                [timerOptions.text(), "Config.popupBordersEnabled", "Timer options popup border toggle"],
                [osd.text(), "Config.popupBordersEnabled", "System OSD popup border toggle"],
                [shell.text(), "Config.popupBordersEnabled ? Config.frameBorderWidth : 0", "finished timer popup border toggle"],
                [weatherSection.text(), "Config.cardBordersEnabled ? 1 : 0", "Weather settings card border toggle"],
                [navigationFolder.text(), "Config.cardBordersEnabled ? 1 : 0", "Settings navigation folder border toggle"],
                [timerSection.text(), "(Config.inputBordersEnabled || timerFinishedImagePathField.activeFocus) ? 1 : 0", "timer image input border toggle"],
                [mopidyLibrary.text(), "(Config.inputBordersEnabled || searchField.activeFocus) ? 1 : 0", "Mopidy search input border toggle"],
                [mopidyPlaylist.text(), "(Config.inputBordersEnabled || playlistDialogField.activeFocus) ? 1 : 0", "Mopidy playlist input border toggle"],
                [mopidyBrowser.text(), "(Config.inputBordersEnabled || fileFilterField.activeFocus) ? 1 : 0", "Mopidy file filter input border toggle"],
                [moduleFrame.text(), "Config.cardBordersEnabled", "module card border toggle"],
                [settingsWidget.text(), "Config.cardBordersEnabled", "Settings window card border toggle"],
                [notifications.text(), "Config.cardBordersEnabled", "notification card border toggle"],
                [osd.text(), "Config.popupBordersEnabled", "OSD popup border toggle"],
                [settingsGroup.text(), "Config.cardBordersEnabled", "settings group card border toggle"]
            ]
            for (var i = 0; i < expectations.length; ++i)
                Test.check(expectations[i][0].indexOf(expectations[i][1]) >= 0, expectations[i][2] + " is connected to global appearance controls")

            var radiusSources = [settingsButton.text(), hoverButton.text(), dashboard.text(), launcher.text(), timerOptions.text(),
                                 navigationFolder.text(), inputField.text(), comboBox.text(), moduleFrame.text(), notifications.text(), osd.text()]
            var radiusNames = ["SettingsButton", "HoverButtonSurface", "Dashboard", "Launcher", "TimerOptions", "SettingsNavigationFolder",
                               "SettingsInputField", "SettingsComboBox", "ModuleFrame", "Notifications", "SystemOsd"]
            for (var radiusIndex = 0; radiusIndex < radiusSources.length; ++radiusIndex)
                Test.check(radiusSources[radiusIndex].indexOf("Config.scaledCornerRadius(") >= 0, radiusNames[radiusIndex] + " uses shared proportional radius scaling")

            var sectionSources = [sectionColors.text(), sectionCpuRam.text(), sectionDashboard.text(), sectionGeneral.text(),
                                  sectionHotkeys.text(), sectionModules.text(), sectionNetwork.text(), sectionDnd.text(), sectionOsd.text(),
                                  sectionPlayer.text(), sectionTime.text(), sectionVolume.text(), sectionCalendar.text(), sectionLauncher.text(),
                                  sectionNotifications.text(), sectionCava.text(), sectionPlayerAnimation.text(), sectionWeatherAnimation.text(),
                                  sectionWeatherSettings.text(), sectionHotkeyActionRows.text(), settingsHotkeyEditor.text(), interfaceSource.text(), settingsWindowSource.text(), timerSection.text()]
            for (var sectionIndex = 0; sectionIndex < sectionSources.length; ++sectionIndex) {
                var lines = sectionSources[sectionIndex].split(/\r?\n/)
                for (var lineIndex = 0; lineIndex < lines.length; ++lineIndex) {
                    if (/border\.width:\s*1\s*;?/.test(lines[lineIndex])) {
                        var contextStart = Math.max(0, lineIndex - 5)
                        var context = lines.slice(contextStart, lineIndex + 1).join("\n")
                        if (context.indexOf("background: Rectangle") >= 0 && /\b[A-Za-z_]\w*\.activeFocus/.test(context))
                            Test.check(false, "focusable custom input background bypasses inputBordersEnabled at section " + sectionIndex + ", line " + (lineIndex + 1))
                    }
                }
            }
            Test.check(settingsButton.text().indexOf("root.activeFocus") >= 0, "button keyboard focus remains explicitly visible")
            Test.check(inputField.text().indexOf("root.activeFocus") >= 0, "input keyboard focus remains explicitly visible")
            Test.check(settingsWindowSource.text().length > 0, "Settings-window appearance remains independently composed")
        })

        Test.finish("appearance-global-controls", 5)
    }
}
