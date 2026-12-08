import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/dashboard/DashboardCards.js" as DashboardCards
import "../../../js/dashboard/DashboardAnimation.js" as DashboardAnimation
import "../../../js/launcher/LauncherGeometry.js" as LauncherGeometry
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: dashboardSource; path: Qt.resolvedUrl("../../../components/Dashboard.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: moduleFrameSource; path: Qt.resolvedUrl("../../../components/primitives/ModuleFrame.qml"); blockLoading: true; printErrors: false }
    FileView { id: widgetWindowSource; path: Qt.resolvedUrl("../../../components/WidgetWindow.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("Dashboard column and drawer breakpoints keep readable dimensions", function() {
            Test.same(DashboardCards.columnsForWidth("one", 900), 1, "one-column mode is stable")
            Test.same(DashboardCards.columnsForWidth("two", 469), 1, "two-column mode rejects sub-minimum width")
            Test.same(DashboardCards.columnsForWidth("two", 470), 2, "explicit two-column mode starts at 470 px")
            Test.same(DashboardCards.columnsForWidth("auto", 499), 1, "auto mode stays conservative below 500 px")
            Test.same(DashboardCards.columnsForWidth("auto", 500), 2, "auto mode starts at 500 px")
            Test.same(DashboardCards.drawerWidthForScreenWidth(1920), 560, "drawer retains maximum width")
            Test.same(DashboardCards.drawerWidthForScreenWidth(400), 368, "small screen retains outer inset")
        })

        Test.runCase("Dashboard layout resolution assigns every card to one active composition", function() {
            var cards = [{ id: "today" }, { id: "system" }, { id: "weather" }]
            var narrow = DashboardCards.resolveDashboardLayout(cards, "two", 470, {}, 8)
            Test.same(narrow.kind, "three-vertical", "narrow two-column region uses vertical three-card layout")
            Test.same(narrow.left.length + narrow.right.length, 3, "all cards remain represented")
            var wide = DashboardCards.resolveDashboardLayout(cards, "two", 720, {}, 8)
            Test.same(wide.kind, "wide-lead-horizontal", "wide region uses lead-and-peers composition")
            Test.same(wide.lead[0].id, "today", "first configured card remains lead")
            Test.same(wide.peers.length, 2, "peer cards remain in their own model")
            Test.same(DashboardCards.resolveDashboardLayout([], "auto", 800, {}, 8).kind, "empty", "empty selection has explicit empty state")
        })

        Test.runCase("Dashboard lead span adapts when the visible card count changes", function() {
            var fiveCards = [
                { id: "today" }, { id: "system" }, { id: "network" },
                { id: "weather" }, { id: "media" }
            ]
            var fiveCardLayout = DashboardCards.resolveDashboardLayout(fiveCards, "two", 560, {}, 8)
            Test.same(fiveCardLayout.kind, "wide-lead-horizontal", "all five cards use the wide lead Bento")
            Test.same(fiveCardLayout.lead.length, 1, "five-card composition has one full-width lead")
            Test.same(fiveCardLayout.peers.length, 4, "five-card peers split evenly into two columns")
            var fivePeerColumns = DashboardCards.wideLeadPeerColumns(fiveCardLayout.peers, {}, 8)
            Test.same(fivePeerColumns.left.length, 2, "five-card Bento keeps two peers in the left stack")
            Test.same(fivePeerColumns.right.length, 2, "five-card Bento keeps two peers in the right stack")

            var fourCards = fiveCards.slice(0, 4)
            var fourCardLayout = DashboardCards.resolveDashboardLayout(fourCards, "two", 560, {}, 8)
            Test.same(fourCardLayout.kind, "balanced", "removing one card removes the full-width lead")
            Test.same(fourCardLayout.left.length + fourCardLayout.right.length, 4, "four visible cards are split across both columns")
            Test.same(fourCardLayout.left.length, 2, "four-card layout fills the left column evenly")
            Test.same(fourCardLayout.right.length, 2, "four-card layout fills the right column evenly")
            Test.same(fourCardLayout.lead.length + fourCardLayout.peers.length, 0, "four-card layout has no stale lead or peer model")
            var fourIds = fourCardLayout.left.concat(fourCardLayout.right).map(function(item) { return item.id }).sort()
            Test.deepSame(fourIds, ["network", "system", "today", "weather"], "four-card layout preserves the exact visible selection")

            var restoredLayout = DashboardCards.resolveDashboardLayout(fiveCards, "two", 560, {}, 8)
            Test.same(restoredLayout.kind, "wide-lead-horizontal", "adding the fifth card restores the Bento lead")
        })

        Test.runCase("Dashboard Media progress remains bounded beside long track metadata", function() {
            var dashboard = dashboardSource.text()
            var compactStart = dashboard.indexOf("// Compact wide Media:")
            var compactEnd = dashboard.indexOf("// Wide System lead:", compactStart)
            var compactMedia = compactStart >= 0 && compactEnd > compactStart
                ? dashboard.slice(compactStart, compactEnd) : ""
            var expandedStart = dashboard.indexOf("// Wide Media lead separates track identity")
            var expandedEnd = dashboard.indexOf("HoverHandler {", expandedStart)
            var expandedMedia = expandedStart >= 0 && expandedEnd > expandedStart
                ? dashboard.slice(expandedStart, expandedEnd) : ""

            Test.check(compactMedia.indexOf("Layout.minimumWidth: 0") >= 0,
                       "compact wide Media grid permits its columns to shrink")
            Test.check(compactMedia.indexOf("Layout.minimumWidth: 36") >= 0,
                       "compact seek track retains a useful minimum hit width")
            Test.check(compactMedia.indexOf("wrapMode: Text.WrapAtWordBoundaryOrAnywhere") >= 0,
                       "compact track metadata wraps even when a title has no spaces")
            Test.check(expandedMedia.indexOf("Layout.minimumWidth: 0") >= 0,
                       "expanded Media columns do not inherit long text as a minimum width")
            Test.check(expandedMedia.indexOf("Layout.minimumWidth: 36") >= 0,
                       "expanded seek track retains a useful minimum hit width")
            Test.check(expandedMedia.indexOf("wrapMode: Text.WrapAtWordBoundaryOrAnywhere") >= 0,
                       "expanded track metadata can break long unspaced titles")
        })

        Test.runCase("Dashboard card sizes and balanced columns preserve all visible IDs", function() {
            var sizes = DashboardCards.normalizeCardSizes({ today: "expanded", media: "expanded", system: "bad" })
            Test.same(DashboardCards.cardHeight("today", sizes), 208, "expanded Today card uses expanded height")
            Test.same(DashboardCards.cardHeight("system", sizes), 164, "invalid mode falls back to compact")
            Test.same(DashboardCards.cardHeight("unknown", sizes), 126, "unknown card uses safe fallback")
            var split = DashboardCards.balancedColumns([{ id: "today" }, { id: "system" }, { id: "network" }, { id: "weather" }], sizes, 8)
            var ids = split.left.concat(split.right).map(function(item) { return item.id }).sort()
            Test.deepSame(ids, ["network", "system", "today", "weather"], "balanced split loses no card")
            Test.check(Math.abs(DashboardCards.stackHeight(split.left, sizes, 8) - DashboardCards.stackHeight(split.right, sizes, 8)) < 300,
                       "balanced columns avoid a gross height imbalance")
        })

        Test.runCase("Dashboard visibility animation resolves edge direction and waits for geometry", function() {
            Test.same(DashboardAnimation.resolveVisibilityStyle("auto", 0, 500, 1920), "slideLeft", "left-aligned drawer enters from left")
            Test.same(DashboardAnimation.resolveVisibilityStyle("auto", 1400, 500, 1920), "slideRight", "right-aligned drawer enters from right")
            Test.same(DashboardAnimation.hiddenX("slideLeft", 100, 500, 1920, 16), -516, "left exit clears the panel width")
            Test.same(DashboardAnimation.hiddenY("slideDown", 100, 400, 1080, 16), 1096, "down exit clears screen height")
            Test.same(DashboardAnimation.geometryReady(1, 800, 500, 700, 1920, 1080), false, "transient geometry is rejected")
            Test.same(DashboardAnimation.geometryReady(1920, 1080, 560, 700, 1920, 1080), true, "resolved monitor geometry is accepted")
        })

        Test.runCase("Launcher scale and position remain inside the selected screen", function() {
            Test.close(LauncherGeometry.fitScale(1.5, 720, 640, 1366, 768), 1.2, 0.000001, "landscape fit uses limiting height")
            Test.close(LauncherGeometry.fitScale(1.5, 720, 640, 640, 480), 0.75, 0.000001, "small display fits both dimensions")
            Test.same(LauncherGeometry.itemPosition(5000, 720, 0.75, 1366), 736, "stored coordinate clamps to visual screen edge")
            Test.same(LauncherGeometry.itemPosition(-500, 720, 0.75, 1366), -90, "scaled item origin compensates center transform")
            var qml = launcherSource.text()
            Test.check(qml.indexOf("LauncherGeometry.fitScale(") >= 0, "Launcher binds effective scale to shared helper")
            var moduleFrame = moduleFrameSource.text()
            var widgetWindow = widgetWindowSource.text()
            Test.check(moduleFrame.indexOf("Config.scaledCornerRadius(Config.frameRadius)") >= 0,
                       "ModuleFrame keeps configurable corner-radius scaling")
            Test.check(widgetWindow.indexOf("Config.moduleUiScale()") >= 0
                       && widgetWindow.indexOf("scale: root.surfaceScale") >= 0,
                       "WidgetWindow applies global module scale to ModuleFrame host content")
            Test.check(dashboardSource.text().indexOf("DashboardCards.resolveDashboardLayout(") >= 0, "Dashboard consumes the shared layout resolver")
        })

        Test.finish("dashboard-layout-geometry", 7)
    }
}
