import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/networks/NetworkLayout.js" as Layout
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/Networks.qml"); blockLoading: true; printErrors: false }
    FileView { id: row; path: Qt.resolvedUrl("../../../components/NetworkConnectionButton.qml"); blockLoading: true; printErrors: false }
    FileView { id: shell; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()
        // Port of test_networks_compact_content_layout.sh.
        Test.runCase("Networks content sizing is compact, content-driven and respects the saved maximum", function() {
            Test.same(Layout.naturalHeight(0, 32, 4, 8, 32), 48, "empty state uses its compact placeholder height")
            Test.same(Layout.naturalHeight(1, 32, 4, 8, 32), 48, "one connection fits its row and padding")
            Test.same(Layout.naturalHeight(2, 32, 4, 8, 32), 84, "two rows do not reserve unused panel height")
            Test.same(Layout.naturalHeight(3, 32, 4, 8, 32), 120, "three rows add one row and spacing")
            Test.same(Layout.naturalHeight(4, 32, 4, 8, 32), 156, "four rows fit default maximum")
            Test.same(Layout.naturalHeight(5, 32, 4, 8, 32), 192, "natural height accounts for all rows")
            Test.same(Layout.panelHeight(5, 171, 32, 4, 8, 32), 171, "many rows are capped by saved maximum")
            Test.same(Layout.panelHeight(2, 70, 32, 4, 8, 32), 70, "custom maximum height is respected")
            Test.same(Layout.panelHeight(2, 0, 32, 4, 8, 32), 84, "invalid maximum uses the default cap")

            var widgetText = widget.text()
            var shellText = shell.text()
            var rowText = row.text()
            Test.check(shellText.indexOf("contentHeight: networksContent.implicitHeight") >= 0, "shell forwards content-driven Networks height")
            Test.check(shellText.indexOf("maxContentHeight: Settings.geometry.networks[3]") >= 0, "saved module height is the Networks maximum")
            Test.check(widgetText.indexOf("implicitHeight: root.contentDrivenHeight") >= 0, "Networks root uses computed natural height")
            Test.check(widgetText.indexOf("ScrollBar.vertical.policy:") >= 0 && widgetText.indexOf("ScrollBar.AsNeeded") >= 0, "overflow enables an as-needed vertical scrollbar")
            Test.check(widgetText.indexOf("Нет сохранённых подключений") >= 0, "empty state remains explicit")
            Test.check(widgetText.indexOf("leftPadding: root.effectiveHorizontalPadding") >= 0 && widgetText.indexOf("rightPadding: root.effectiveHorizontalPadding") >= 0, "horizontal padding is applied symmetrically")
            Test.check(widgetText.indexOf("topPadding: root.effectiveVerticalPadding") >= 0 && widgetText.indexOf("bottomPadding: root.effectiveVerticalPadding") >= 0, "vertical padding is applied symmetrically")
            Test.check(rowText.indexOf("implicitHeight: 32") >= 0, "connection row uses the compact baseline")
            Test.check(widgetText.indexOf("height: 180") < 0, "fixed 180px panel height is removed")
        })
        Test.finish("system-monitor-network-layout", 1)
    }
}
