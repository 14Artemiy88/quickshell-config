import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsGeometry.js" as Geometry
import "../../../js/settings/SettingsApplyState.js" as ApplyState
import "../../../js/settings/SettingsResets.js" as Resets
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../Settings.qml"); blockLoading: true; printErrors: false }
    FileView { id: metadataSource; path: Qt.resolvedUrl("../../../js/settings/SettingsMetadata.js"); blockLoading: true; printErrors: false }
    FileView { id: modulesSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }
    FileView { id: applyStateSource; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyState.js"); blockLoading: true; printErrors: false }
    FileView { id: geometrySource; path: Qt.resolvedUrl("../../../js/settings/SettingsGeometry.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }


    Component.onCompleted: {
        Test.begin()

        // Port of test_launcher_geometry_smart_edit.sh.
        Test.runCase("Launcher smart-edit commits coordinates and monitor, reloads them and resets all profile-owned geometry flags", function() {
            var owner = {
                geometry: { launcher: [-999999, -999999, 720, 640] },
                layoutEditGeometry: {}, moduleMonitors: {}, saves: 0,
                save: function() { this.saves += 1 }
            }
            Geometry.beginGeometryDrag(owner, "launcher")
            Geometry.updateGeometryDrag(owner, "launcher", 205.7, 124.3)
            Test.deepSame(owner.layoutEditGeometry.launcher, [206, 124, 720, 640],
                          "smart-edit preview rounds dragged coordinates")
            Geometry.endGeometryDrag(owner, "launcher", "DP-1", 210, 125)
            Test.deepSame(owner.geometry.launcher, [210, 125, 720, 640], "drag commits final launcher coordinates")
            Test.same(owner.moduleMonitors.launcher, "DP-1", "drag records the selected output by stable name")
            Test.same(owner.saves, 1, "drag commit persists once")
            Test.same(owner.layoutEditGeometry.launcher, undefined, "drag commit clears transient geometry")

            var config = { notificationsCardWidth: 380 }
            var restored = {
                geometry: {}, moduleMonitors: {}, moduleFrames: {}, moduleBackgrounds: {}, moduleBlurEnabled: {},
                profileDefaults: {}, profiles: {}, customThemes: {}, activeProfile: "", activeTheme: "14 Theme",
                themeStateRevision: 0, rebuildProfileList: function() {}, changed: function() {}
            }
            ApplyState.apply(restored, config, {
                moduleMonitors: { launcher: "DP-2" },
                geometry: { launcher: [245, 135, 720, 640] },
                moduleFrames: { launcher: false }, moduleBackgrounds: { launcher: false }
            }, [], {}, {}, [], {})
            Test.deepSame(restored.geometry.launcher, [245, 135, 720, 640], "saved launcher coordinates restore")
            Test.same(restored.moduleMonitors.launcher, "DP-2", "saved monitor selection restores")

            var profileOwner = {
                activeProfile: "work",
                profiles: { work: { geometry: { launcher: [80, 70, 720, 640] }, moduleMonitors: { launcher: "DP-2" }, moduleFrames: { launcher: false }, moduleBackgrounds: { launcher: false } } },
                geometry: { launcher: [500, 400, 720, 640] }, moduleMonitors: { launcher: "DP-1" },
                moduleFrames: { launcher: true }, moduleBackgrounds: { launcher: true },
                defaultGeometry: { launcher: [-999999, -999999, 720, 640] }, saveCount: 0,
                save: function() { this.saveCount += 1 }
            }
            Resets.resetLauncherSettings(profileOwner, { launcherWidth: 720, launcherHeight: 640 })
            Test.deepSame(profileOwner.geometry.launcher, [80, 70, 720, 640], "profile reset restores launcher coordinates")
            Test.same(profileOwner.moduleMonitors.launcher, "DP-2", "profile reset restores launcher monitor")
            Test.same(profileOwner.moduleFrames.launcher, false, "profile reset restores launcher frame setting")
            Test.same(profileOwner.moduleBackgrounds.launcher, false, "profile reset restores launcher background setting")
            Test.same(profileOwner.saveCount, 1, "profile reset saves once")

            var settingsText = settingsSource.text(), metadataText = metadataSource.text()
            var modulesText = modulesSource.text(), launcherText = launcherSource.text()
            var shellText = shellSource.text(), applyText = applyStateSource.text(), geometryText = geometrySource.text()
            var resetText = resetsSource.text()
            Test.includesText(settingsText, "launcher: [-999999,-999999,720,640]", "Settings default launcher geometry")
            Test.includesText(metadataText, '"launcher":[-999999,-999999,720,640]', "metadata default launcher geometry")
            Test.includesText(modulesText, "function launcherDefaultCoordinate(index)", "module coordinate default helper")
            Test.includesText(modulesText, "function writeLauncherCoordinate(index, value)", "module coordinate writer")
            Test.includesText(modulesText, "settings.geometry = geometry", "module coordinate state update")
            Test.includesText(modulesText, "settings.save()", "module coordinate persistence")
            Test.includesText(launcherText, 'Settings.geometryForLayout("launcher")', "Launcher geometry lookup")
            Test.includesText(launcherText, "screen: root.resolveLauncherScreen()", "Launcher monitor selection")
            Test.includesText(launcherText, "function beginLayoutEdit()", "Launcher smart-edit begin")
            Test.includesText(launcherText, "function endLayoutEdit()", "Launcher smart-edit end")
            Test.includesText(launcherText, "function beginLauncherDrag(mouse)", "Launcher drag entry point")
            Test.includesText(launcherText, "Settings.endGeometryDrag(\"launcher\"", "Launcher drag commits to Settings")
            Test.includesText(shellText, "item.layoutEditor = moduleLayoutEditorWindow", "shell injects layout editor")
            Test.includesText(shellText, "item.beginLayoutEdit()", "shell forwards edit begin")
            Test.includesText(applyText, "savedMonitors.launcher", "settings reload migrates launcher monitor")
            Test.includesText(geometryText, "function geometryForLayout(owner, moduleName)", "shared geometry helper")
            Test.includesText(resetText, "geometry.launcher = profile.geometry && profile.geometry.launcher", "profile reset restores geometry")
            Test.includesText(resetText, "delete monitors.launcher", "profile reset clears an inherited monitor override")
        })

        Test.finish("launcher-geometry-smart-edit", 1)
    }
}
