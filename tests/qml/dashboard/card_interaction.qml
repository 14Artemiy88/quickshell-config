import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/dashboard/DashboardCards.js" as DashboardCards
import "../../../js/launcher/LauncherSelection.js" as LauncherSelection
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: dashboardSource; path: Qt.resolvedUrl("../../../components/Dashboard.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerSource; path: Qt.resolvedUrl("../../../components/Player.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: hotkeySource; path: Qt.resolvedUrl("../../../components/hotkeys/HotkeyManager.qml"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("Dashboard card order, visibility and drag operations remain independent", function() {
            var order = DashboardCards.normalizeOrder(["media", "today", "media", "unknown"])
            Test.deepSame(order, ["media", "today", "system", "network", "weather"], "order retains each canonical ID exactly once")
            Test.deepSame(DashboardCards.normalize(["system", "media", "system", "unknown"]), ["system", "media"], "visibility has its own normalized list")
            Test.deepSame(DashboardCards.move(order, "media", 1), ["today", "media", "system", "network", "weather"], "step move reorders only the order list")
            Test.deepSame(DashboardCards.moveBefore(order, "weather", "today"), ["media", "weather", "today", "system", "network"], "moveBefore supports upward drag")
            Test.deepSame(DashboardCards.moveByDrop(order, "media", "system"), ["today", "system", "media", "network", "weather"], "downward drop inserts after target")
            Test.deepSame(DashboardCards.moveByDrop(order, "unknown", "today"), order, "unknown drop source is ignored")
        })

        Test.runCase("Dashboard drop target scoring accepts card interior and bounded slop", function() {
            var rect = { left: 200, right: 400, top: 120, bottom: 280 }
            Test.same(DashboardCards.cardDropTargetScore({ x: 300, y: 180 }, rect, 88, 72), 0, "point inside target scores zero")
            Test.same(DashboardCards.cardDropTargetScore({ x: 415, y: 180 }, rect, 88, 72), 225, "nearby point uses squared distance")
            Test.same(DashboardCards.cardDropTargetScore({ x: 489, y: 180 }, rect, 88, 72), Infinity, "point beyond horizontal slop is rejected")
            Test.same(DashboardCards.cardDropTargetScore({ x: 300, y: 353 }, rect, 88, 72), Infinity, "point beyond vertical slop is rejected")
            Test.same(DashboardCards.cardDropTargetScore(null, rect, 88, 72), Infinity, "missing point is not a target")
        })

        Test.runCase("Dashboard wheel scrolling consumes pixel and wheel deltas within bounds", function() {
            Test.same(DashboardCards.wheelScrollPosition(100, 1000, 400, -32, 0), 132, "touchpad pixels map directly to content movement")
            Test.same(DashboardCards.wheelScrollPosition(100, 1000, 400, 0, -120), 164, "wheel notch uses 64 px fallback")
            Test.same(DashboardCards.wheelScrollPosition(100, 1000, 400, 32, 120), 68, "pixel delta takes precedence")
            Test.same(DashboardCards.wheelScrollPosition(0, 1000, 400, 0, 120), 0, "scroll clamps at top")
            Test.same(DashboardCards.wheelScrollPosition(600, 1000, 400, 0, -120), 600, "scroll clamps at bottom")
            Test.same(DashboardCards.wheelScrollPosition(100, 1000, 400, 0, 0), null, "zero movement remains unhandled")
        })

        Test.runCase("Dashboard exposes accessible edit, keyboard reorder and focus restoration", function() {
            var qml = dashboardSource.text()
            Test.check(qml.indexOf("Accessible.role: Accessible.Button") >= 0, "interactive cards expose button role")
            Test.check(qml.indexOf("Accessible.onPressAction") >= 0, "accessible press actions are connected")
            Test.check(qml.indexOf("function toggleDashboardCardEditMode()") >= 0, "card editing has explicit toggle")
            Test.check(qml.indexOf("function beginDashboardCardDrag(cardId") >= 0, "pointer drag has explicit begin lifecycle")
            Test.check(qml.indexOf("DashboardCards.moveByDrop(Config.dashboardCardOrder") >= 0, "drop uses canonical order helper")
            Test.check(qml.indexOf("function restoreNavigationCardFocus()") >= 0, "focus restoration is implemented")
            Test.check(qml.indexOf("keyboardReorderCardId") >= 0, "keyboard reorder has its own selected card state")
            Test.same(LauncherSelection.moveLinearIndex(2, 1, 3), 0, "linear keyboard selection wraps across result edge")
            var launcher = launcherSource.text()
            var hotkeys = hotkeySource.text()
            Test.check(launcher.indexOf("LauncherSelection.moveLinearIndex") >= 0 || launcher.indexOf("moveLinearIndex") >= 0,
                       "Launcher uses canonical linear selection helper")
            var shell = shellSource.text()
            Test.check(launcher.indexOf("readonly property int modeCalculator: 9") >= 0
                       && launcher.indexOf('label: "Calculator"') >= 0
                       && shell.indexOf("function openCalculator(): void") >= 0,
                       "Calculator remains an accessible Launcher mode")
            Test.check(hotkeys.indexOf("dashboard.toggleCardEditMode") >= 0, "Dashboard edit mode has a named hotkey action")
        })

        Test.runCase("Dashboard media source switch remains scoped to the Media card", function() {
            var qml = dashboardSource.text()
            Test.check(qml.indexOf("mediaSourceSwitchSupported") >= 0, "source switching has an explicit capability gate")
            Test.check(qml.indexOf("root.mediaSourcePickerExpanded") >= 0, "picker expansion is tracked")
            Test.check(qml.indexOf('infoCard.cardId === "media" && root.mediaSourceSwitchSupported') >= 0,
                       "source button is visible only in Media card")
            Test.check(qml.indexOf("mediaSourceAlternativesFlow") >= 0, "alternative players have a separate picker flow")
            Test.check(playerSource.text().indexOf("playerSource") >= 0 || playerSource.text().indexOf("source") >= 0,
                       "Player component exposes source-aware state")
        })

        Test.finish("dashboard-card-interaction", 5)
    }
}
