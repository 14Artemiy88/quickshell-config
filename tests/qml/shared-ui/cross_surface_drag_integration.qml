import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsGeometry.js" as Geometry
import "../lib/TestAssertions.js" as Test


ShellRoot {
    FileView { id: shellFile; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }
    FileView { id: editorFile; path: Qt.resolvedUrl("../../../components/ModuleLayoutEditorWindow.qml"); blockLoading: true; printErrors: false }
    FileView { id: proxyFile; path: Qt.resolvedUrl("../../../components/LayoutEditorProxyWindow.qml"); blockLoading: true; printErrors: false }
    FileView { id: notificationsFile; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherFile; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: dashboardFile; path: Qt.resolvedUrl("../../../components/Dashboard.qml"); blockLoading: true; printErrors: false }
    Component.onCompleted: {
        Test.begin()

        Test.runCase("shared geometry helper keeps drag state transient until save", function() {
            var modules = [
                ["notifications", [10, 20, 420, 260], [110, 120, 420, 260], "DP-1"],
                ["launcher", [30, 40, 720, 640], [230, 240, 720, 640], "DP-2"],
                ["dashboard", [50, 60, 900, 700], [350, 360, 900, 700], "DP-3"]
            ]
            for (var i = 0; i < modules.length; ++i) {
                var entry = modules[i]
                var name = entry[0]
                var initial = entry[1]
                var final = entry[2]
                var monitor = entry[3]
                var saves = 0
                var owner = {
                    geometry: ({}), layoutEditGeometry: ({}), moduleMonitors: ({}),
                    save: function() { saves++ }
                }
                owner.geometry[name] = initial.slice()
                Geometry.beginGeometryDrag(owner, name)
                Test.deepSame(Geometry.geometryForLayout(owner, name), initial, name + " starts with persisted geometry")
                Geometry.updateGeometryDrag(owner, name, final[0], final[1])
                Test.deepSame(Geometry.geometryForLayout(owner, name), final, name + " exposes live drag geometry")
                Test.deepSame(owner.geometry[name], initial, name + " does not persist before release")
                Geometry.endGeometryDrag(owner, name, monitor, final[0], final[1])
                Test.deepSame(owner.geometry[name], final, name + " persists the final position")
                Test.same(owner.moduleMonitors[name], monitor, name + " persists selected monitor")
                Test.same(owner.layoutEditGeometry[name], undefined, name + " clears transient geometry")
                Test.same(saves, 1, name + " saves exactly once")

                Geometry.beginGeometryDrag(owner, name)
                Geometry.updateGeometryDrag(owner, name, 999, 999)
                Geometry.cancelGeometryDrag(owner, name)
                Test.deepSame(owner.geometry[name], final, name + " cancel preserves last saved position")
                Test.same(owner.layoutEditGeometry[name], undefined, name + " cancel clears transient geometry")
                Test.same(saves, 1, name + " cancel does not write settings")
            }
        })

        Test.runCase("shared layout editor and proxy expose the cross-surface drag contract", function() {
            var shell = shellFile.text()
            var editor = editorFile.text()
            var proxy = proxyFile.text()
            var shellTokens = [
                'id: moduleLayoutEditorWindow', 'layoutEditor: moduleLayoutEditorWindow',
                'item.layoutEditor = moduleLayoutEditorWindow',
                'layoutEditMode: Settings.dashboard && shell.layoutEditMode',
                'item.layoutEditMode = shell.layoutEditMode', 'function onLayoutEditModeChanged()',
                'active: shell.layoutEditMode', 'onExitRequested:', 'shell.layoutEditMode = false',
                'if (notificationsModuleLoader.item)'
            ]
            for (var i = 0; i < shellTokens.length; ++i)
                Test.check(shell.indexOf(shellTokens[i]) >= 0, "shell editor wiring: " + shellTokens[i])
            Test.same((shell.match(/layoutEditor: moduleLayoutEditorWindow/g) || []).length >= 2, true,
                      "shared editor is attached to Dashboard and ordinary widget surfaces")
            var editorTokens = [
                'function beginProxyDrag(moduleName, globalX, globalY, width, height)',
                'function updateProxyDrag(globalX, globalY, width, height)',
                'function endProxyDrag()', 'root.updateProxyScreen()',
                'function findScreenForGlobalPoint(globalX, globalY)',
                'WlrLayershell.keyboardFocus: root.active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None'
            ]
            for (var e = 0; e < editorTokens.length; ++e)
                Test.check(editor.indexOf(editorTokens[e]) >= 0, "layout editor API: " + editorTokens[e])
            Test.check(proxy.indexOf('editor.proxyModuleName !== "settings"') >= 0,
                       "proxy excludes the Settings window")
            Test.check(proxy.indexOf("editor.proxyGlobalX") >= 0 && proxy.indexOf("editor.proxyWidth") >= 0,
                       "proxy uses resolved global geometry")
            Test.check(proxy.indexOf("editor.proxyTargetScreen") < 0,
                       "proxy does not retain the removed target-screen field")
        })

        Test.runCase("Dashboard Notifications and Launcher wire begin update end and cancel", function() {
            var notifications = notificationsFile.text()
            var launcher = launcherFile.text()
            var dashboard = dashboardFile.text()
            var sources = [
                ["Notifications", notifications, 'Settings.beginGeometryDrag("notifications")', 'Settings.endGeometryDrag("notifications", root.screenStorageName(targetScreen), localX, localY)', 'Settings.cancelGeometryDrag("notifications")'],
                ["Launcher", launcher, 'Settings.beginGeometryDrag("launcher")', 'Settings.endGeometryDrag("launcher", root.screenStorageName(targetScreen), localX, localY)', 'Settings.cancelGeometryDrag("launcher")'],
                ["Dashboard", dashboard, 'Settings.beginGeometryDrag("dashboard")', 'Settings.endGeometryDrag("dashboard", root.screenStorageName(targetScreen), localX, localY)', 'Settings.cancelGeometryDrag("dashboard")']
            ]
            for (var i = 0; i < sources.length; ++i) {
                var entry = sources[i]
                var label = entry[0]
                var source = entry[1]
                Test.check(source.indexOf(entry[2]) >= 0, label + " begins shared geometry drag")
                Test.check(source.indexOf("beginProxyDrag(") >= 0 && source.indexOf("updateProxyDrag(") >= 0,
                           label + " updates the proxy drag")
                Test.check(source.indexOf("endProxyDrag()") >= 0, label + " completes proxy drag")
                Test.check(source.indexOf(entry[3]) >= 0, label + " commits geometry and monitor")
                Test.check(source.indexOf(entry[4]) >= 0, label + " cancels the shared geometry drag")
                Test.check(source.indexOf("function screenStorageName(screen)") >= 0,
                           label + " resolves a stable screen storage name")
            }
            Test.check(dashboard.indexOf("focusable: root.open && !root.layoutEditMode") >= 0,
                       "Dashboard surrenders focus while editing")
            Test.check(dashboard.indexOf("WlrLayershell.keyboardFocus: root.open && !root.layoutEditMode ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None") >= 0,
                       "Dashboard keyboard focus follows edit mode")
            Test.check(launcher.indexOf("focusable: !root.layoutEditMode") >= 0,
                       "Launcher surrenders focus while editing")
        })

        Test.finish("shared-ui-cross-surface-drag-integration", 3)
    }
}
