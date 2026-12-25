import Quickshell
import Quickshell.Io
import QtQuick
import QtQml
import "../../../js/settings/SettingsBottomOrder.js" as BottomOrder
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: bottomWidgetSource; path: Qt.resolvedUrl("../../../components/BottomWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("normalize filters invalid entries and preserves the requested order", function() {
            var defaults = ["time", "cpu", "player", "networks"]
            Test.deepSame(
                BottomOrder.normalize(["player", "unknown", "player", "time"], defaults),
                ["player", "time", "cpu", "networks"],
                "known unique requested entries remain first and omitted defaults are appended"
            )
            Test.deepSame(BottomOrder.normalize(null, defaults), defaults,
                          "a missing persisted order falls back to every default module")
        })

        Test.runCase("top-first list positions map to descending visual z values", function() {
            var order = ["player", "cava", "time"]
            Test.same(BottomOrder.zValue(order, "player"), 3,
                      "first list entry is painted above the rest")
            Test.same(BottomOrder.zValue(order, "cava"), 2,
                      "middle entry receives an intermediate z value")
            Test.same(BottomOrder.zValue(order, "time"), 1,
                      "last list entry is painted below earlier entries")
            Test.same(BottomOrder.zValue(order, "not-in-list"), 0,
                      "unknown module receives a neutral fallback priority")
        })

        Test.runCase("shared Bottom Item keeps geometry, scale, input and blur contracts", function() {
            var source = bottomWidgetSource.text()
            var tokens = [
                'parent: root.surfaceHost',
                'x: root.offsetX - root.visibilityOverscanPhysicalX',
                'y: root.offsetY - root.visibilityOverscanPhysicalY',
                'scale: root.surfaceScale',
                'readonly property Item surfaceInputItem:',
                'readonly property Item surfaceBlurItem:',
                'z: root.stackOrder',
                'z: 10000 + root.stackOrder'
            ]
            for (var i = 0; i < tokens.length; ++i)
                Test.check(source.indexOf(tokens[i]) >= 0, "BottomWidget host token: " + tokens[i])
        })

        Test.runCase("shell creates one monitor-bound surface and filters module regions", function() {
            var source = shellSource.text()
            Test.check(source.indexOf('id: bottomLayerSurfaces') >= 0, "shared per-monitor surface collection exists")
            Test.check(source.indexOf('model: Quickshell.screens') >= 0, "surface collection follows connected monitors")
            Test.check(source.indexOf('screen: modelData') >= 0, "each PanelWindow is assigned its monitor")
            Test.check(source.indexOf('backgroundBlurItem: networksVisibility.blurRegionItem') >= 0, "Networks uses a dedicated blur region for its animated content")
            Test.check(source.indexOf('surfaceHost: shell.bottomSurfaceContentForScreen(networksWindow.screen)') < 0, "Networks is no longer attached to the shared Bottom surface")
            var calendarStart = source.indexOf('WidgetWindow {\n        id: calendarWindow')
            var calendarEnd = source.indexOf('id: volumesWindow', calendarStart)
            var calendarBlock = calendarStart >= 0 && calendarEnd > calendarStart
                ? source.slice(calendarStart, calendarEnd) : ""
            Test.check(calendarBlock.indexOf('Primitives.AnimatedVisibility {') >= 0, "Calendar visibility moves within its dedicated WidgetWindow")
            Test.check(calendarBlock.indexOf('backgroundBlurItem: calendarVisibility.blurRegionItem') >= 0, "Calendar blur follows the locally animated content")
            Test.check(calendarBlock.indexOf('normalWlrLayer: WlrLayer.Bottom') >= 0, "Calendar remains below normal applications")
            Test.check(source.indexOf('calendarWindow.screen === modelData') < 0, "Calendar no longer exports stale shared-surface input/blur regions")
            Test.check(source.indexOf('WlrLayer.Top : WlrLayer.Bottom') >= 0, "shared surface keeps the Bottom layer outside edit mode")
        })

        Test.finish("bottom-module-z-order", 4)
    }
}
