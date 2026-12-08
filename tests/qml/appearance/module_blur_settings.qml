import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsMetadata.js" as Metadata
import "../../../js/settings/SettingsApplyState.js" as ApplyState
import "../../../js/settings/SettingsResets.js" as Resets
import "../lib/TestAssertions.js" as Test


ShellRoot {
    FileView { id: settingsFile; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: configFile; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: moduleSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: interfaceSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsInterfaceSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsPlayerSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: windowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: widgetWindow; path: Qt.resolvedUrl("../../../components/WidgetWindow.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherFile; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: shellFile; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }
    FileView { id: persistenceFile; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: applyPlayerFile; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyTimerPlayer.js"); blockLoading: true; printErrors: false }
    FileView { id: applyStateFile; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyState.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsFile; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: notificationsFile; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsWidgetFile; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    Component.onCompleted: {
        Test.begin()

        function clone(value) { return JSON.parse(JSON.stringify(value)) }
        function makeOwner() {
            return {
                moduleNames: ["time", "calendar", "player", "notifications"],
                // Mirror Settings.qml's read-only defaults: resetModule reads
                // these owner properties when an older profile lacks an entry.
                defaultModuleFrames: clone(Metadata.defaultModuleFrames),
                defaultModuleBackgrounds: clone(Metadata.defaultModuleBackgrounds),
                defaultModuleBlurEnabled: clone(Metadata.defaultModuleBlurEnabled),
                defaultGeometry: clone(Metadata.defaultGeometry),
                moduleBlurEnabled: clone(Metadata.defaultModuleBlurEnabled),
                moduleFrames: clone(Metadata.defaultModuleFrames),
                moduleBackgrounds: clone(Metadata.defaultModuleBackgrounds),
                moduleMonitors: ({}), geometry: clone(Metadata.defaultGeometry),
                settingsGeometry: clone(Metadata.defaultSettingsGeometry), settingsMonitorName: "",
                profiles: ({}), customThemes: ({}), activeProfile: "", activeTheme: "14 Theme",
                profileDefaults: ({}), profileList: [], profileMigrationPending: false,
                themeStateRevision: 0, loaded: false, changeCount: 0,
                rebuildProfileList: function() { this.profileList = Object.keys(this.profiles || {}).sort() },
                changed: function() { this.changeCount++ }
            }
        }
        function applySaved(saved) {
            var owner = makeOwner()
            var config = { playerBlurEnabled: false, notificationsCardWidth: 380 }
            ApplyState.apply(owner, config, saved, owner.moduleNames,
                            Metadata.defaultModuleFrames, Metadata.defaultModuleBackgrounds,
                            [], Metadata.defaultModuleBlurEnabled)
            return { owner: owner, config: config }
        }

        Test.runCase("per-module blur map loads independently from frame and background defaults", function() {
            var result = applySaved({ moduleBlurEnabled: { time: true, player: true, launcher: true, settings: true } })
            Test.same(result.owner.moduleBlurEnabled.time, true, "Time blur follows its saved module flag")
            Test.same(result.owner.moduleBlurEnabled.player, true, "Player blur follows its saved module flag")
            Test.same(result.owner.moduleBlurEnabled.launcher, true, "Launcher has its own blur flag")
            Test.same(result.owner.moduleBlurEnabled.settings, true, "Settings window has its own blur flag")
            Test.same(result.owner.moduleFrames.notifications, true, "legacy files receive notification frame default")
            Test.same(result.owner.moduleBackgrounds.notifications, true, "legacy files receive notification background default")
            Test.same(result.owner.moduleBlurEnabled.notifications, false, "notification blur remains opt-in")
            Test.same(result.config.playerBlurEnabled, true, "legacy Config mirror follows the Player map")
        })

        Test.runCase("legacy Player blur migrates only when the new module map has no Player value", function() {
            var legacyEnabled = applySaved({ playerBlurEnabled: true })
            Test.same(legacyEnabled.owner.moduleBlurEnabled.player, true, "legacy Player toggle is migrated")
            Test.same(legacyEnabled.owner.moduleBlurEnabled.launcher, false, "legacy Player toggle does not enable Launcher blur")
            Test.same(legacyEnabled.owner.moduleBlurEnabled.settings, false, "legacy Player toggle does not enable Settings blur")
            Test.same(legacyEnabled.config.playerBlurEnabled, true, "Player compatibility property is synchronized")

            var newMapWins = applySaved({ moduleBlurEnabled: { player: false }, playerBlurEnabled: true })
            Test.same(newMapWins.owner.moduleBlurEnabled.player, false, "explicit new map wins over legacy Player flag")
            Test.same(newMapWins.config.playerBlurEnabled, false, "compatibility property follows the explicit new map")
        })

        Test.runCase("module reset restores notification appearance defaults for older profiles", function() {
            var owner = makeOwner()
            owner.activeProfile = "legacy"
            owner.profiles = { legacy: { modules: ({}), moduleFrames: ({}), moduleBackgrounds: ({}), moduleBlurEnabled: ({}), moduleMonitors: ({}), geometry: ({}) } }
            owner.expandedProfileData = function(name) { return this.profiles[name] }
            owner.moduleFrames.notifications = false
            owner.moduleBackgrounds.notifications = false
            owner.moduleBlurEnabled.notifications = true
            owner.geometry.notifications = [50, 70, 460, 250]
            owner.saveCount = 0
            owner.save = function() { this.saveCount++ }
            owner.resetUnavailable = function() {}
            var config = { notificationsCardWidth: 460 }

            Resets.resetModule(owner, config, "notifications")
            Test.same(owner.moduleFrames.notifications, true, "missing legacy frame flag restores built-in default")
            Test.same(owner.moduleBackgrounds.notifications, true, "missing legacy background flag restores built-in default")
            Test.same(owner.moduleBlurEnabled.notifications, false, "missing legacy blur flag restores opt-in default")
            Test.deepSame(owner.geometry.notifications, Metadata.defaultGeometry.notifications,
                          "missing profile geometry restores notification baseline")
            Test.same(owner.saveCount, 1, "module reset persists exactly once")
        })

        Test.runCase("settings and module surfaces share the persisted blur contract", function() {
            var settings = settingsFile.text()
            var config = configFile.text()
            var modules = moduleSection.text()
            var general = interfaceSection.text()
            var player = playerSection.text()
            var window = windowSection.text()
            var widget = widgetWindow.text()
            var launcher = launcherFile.text()
            var shell = shellFile.text()
            var persistence = persistenceFile.text()
            var applyPlayer = applyPlayerFile.text()
            var applyState = applyStateFile.text()
            var resets = resetsFile.text()
            var notifications = notificationsFile.text()
            var settingsWidget = settingsWidgetFile.text()

            Test.check(settings.indexOf("property var moduleBlurEnabled:") >= 0, "Settings owns the per-module blur map")
            Test.check(settings.indexOf("readonly property var defaultModuleBlurEnabled: SettingsMetadata.defaultModuleBlurEnabled") >= 0,
                       "Settings exposes Metadata defaults")
            Test.check(settings.indexOf("function setModuleBlurEnabled(moduleName, enabled)") >= 0,
                       "Settings provides the shared blur setter")
            Test.check(modules.indexOf("settings.moduleBlurEnabled[moduleRow.moduleName] === true") >= 0,
                       "module rows reflect their own blur flag")
            Test.check(modules.indexOf("settings.setModuleBlurEnabled(moduleRow.moduleName, checked)") >= 0,
                       "module rows use the shared setter")
            Test.check(modules.indexOf('settings.setModuleBlurEnabled("launcher", checked)') >= 0,
                       "Launcher row uses the same setter")
            Test.check(window.indexOf('text: "Блюр окна настроек"') >= 0
                       && window.indexOf('settings.setModuleBlurEnabled("settings", checked)') >= 0,
                       "Settings window has a separate blur control")
            Test.check(config.indexOf('property int backgroundBlurRadius: SettingsDefaults.value("backgroundBlurRadius")') >= 0,
                       "shared blur radius keeps its baseline")
            Test.check(general.indexOf('targetProperty: "backgroundBlurRadius"') >= 0
                       && general.indexOf('heading: "Размытие фона"') >= 0,
                       "shared blur radius remains on Appearance settings")
            Test.check(shell.indexOf('moduleName: "settings"') >= 0, "Settings window identifies its own blur module")
            Test.check(widget.indexOf("Settings.moduleBlurEnabled[root.moduleName] === true") >= 0
                       && widget.indexOf("radius: Math.max(0, root.backgroundBlurRadius)") >= 0,
                       "WidgetWindow applies the per-module blur flag and non-negative radius")
            Test.check(notifications.indexOf("item: Settings.moduleBlurEnabled.notifications === true") >= 0
                       && notifications.indexOf("root.layoutEditMode ? layoutEditPreview : null") >= 0,
                       "Notifications blur respects enablement and edit preview")
            Test.check(notifications.indexOf("radius: Math.max(0, Config.backgroundBlurRadius)") >= 0,
                       "Notifications blur clamps shared radius")
            Test.check(notifications.indexOf("Settings.moduleBackgrounds.notifications !== false ? Config.notificationsBackgroundColor : Config.transparent") >= 0
                       && notifications.indexOf("Settings.moduleFrames.notifications !== false") >= 0,
                       "Notifications keeps independent background and frame switches")
            Test.check(launcher.indexOf("Settings.moduleBlurEnabled.launcher === true ? launcherBox : null") >= 0,
                       "Launcher uses its independent blur surface")
            Test.check(persistence.indexOf("moduleBlurEnabled: owner.moduleBlurEnabled") >= 0,
                       "per-module blur map is persisted")
            Test.check(persistence.indexOf("backgroundBlurRadius: config.backgroundBlurRadius") >= 0,
                       "shared blur radius is persisted")
            Test.check(applyPlayer.indexOf("o.backgroundBlurRadius !== undefined ? o.backgroundBlurRadius : o.playerBlurRadius") >= 0,
                       "legacy Player radius migration remains")
            Test.check(applyState.indexOf("savedBlurEnabled.player === undefined && o.playerBlurEnabled !== undefined") >= 0,
                       "legacy Player enabled migration remains")
            Test.check(resets.indexOf("blur.settings = profile.moduleBlurEnabled") >= 0
                       && resets.indexOf("blurValues.settings = (owner.moduleBlurEnabled || {}).settings") >= 0,
                       "Settings window blur participates in reset paths")
            Test.check(!player.includes("playerBlurEnabledBox") && !player.includes("playerBlurRadiusField"),
                       "Player-specific blur controls remain removed")
            Test.check(settingsWidget.indexOf("border.color: Config.settingsBorder") >= 0
                       && window.indexOf('targetProperty: "settingsBorder"') >= 0,
                       "Settings window keeps its independent border control")
            Test.check(Metadata.defaultModuleFrames.notifications === true
                       && Metadata.defaultModuleBackgrounds.notifications === true
                       && Metadata.defaultModuleBlurEnabled.notifications === false,
                       "Notification frame/background defaults stay enabled while blur is opt-in")
        })

        Test.finish("appearance-module-blur-settings", 4)
    }
}
