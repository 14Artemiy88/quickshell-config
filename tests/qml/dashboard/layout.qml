import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/dashboard/DashboardCards.js" as DashboardCards
import "../../../js/dashboard/DashboardAnimation.js" as DashboardAnimation
import "../../../js/player/PlayerImage.js" as PlayerImage
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: dashboardSource; path: Qt.resolvedUrl("../../../components/Dashboard.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerSource; path: Qt.resolvedUrl("../../../components/Player.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_dashboard_card_sizes.sh.
        Test.runCase("Dashboard card size normalization and geometry", function() {
            var normalized = DashboardCards.normalizeCardSizes({ today: "expanded", system: "broken", media: "expanded", unknown: "expanded" })
            Test.same(normalized.today, "expanded", "Today expanded size is retained")
            Test.same(normalized.system, "compact", "invalid size falls back to compact")
            Test.same(normalized.media, "expanded", "Media expanded size is retained")
            Test.same(Object.keys(normalized).length, 5, "only canonical card IDs are persisted")
            Test.same(DashboardCards.cardHeight("today", normalized), 208, "expanded cards share 208 px height")
            Test.same(DashboardCards.cardHeight("system", normalized), 164, "compact cards share 164 px height")
            Test.same(DashboardCards.cardHeight("unknown", normalized), 126, "unknown card uses safe fallback height")
            Test.same(DashboardCards.cardSizeModeIndex(normalized, "media"), 1, "expanded mode has stable selection index")
            Test.same(DashboardCards.setCardSize(normalized, "network", "expanded").network, "expanded", "single card size can be changed")
        })

        // Port of test_dashboard_columns_setting.sh.
        Test.runCase("Dashboard column mode follows readable width thresholds", function() {
            Test.same(DashboardCards.normalizeColumnsMode("two"), "two", "explicit two-column mode is retained")
            Test.same(DashboardCards.normalizeColumnsMode("broken"), "auto", "invalid column mode falls back to auto")
            Test.same(DashboardCards.columnsForWidth("one", 900), 1, "one-column mode remains single column")
            Test.same(DashboardCards.columnsForWidth("two", 469), 1, "explicit two-column mode rejects width below 470 px")
            Test.same(DashboardCards.columnsForWidth("two", 470), 2, "explicit two-column mode begins at 470 px")
            Test.same(DashboardCards.columnsForWidth("auto", 499), 1, "auto mode is more conservative below 500 px")
            Test.same(DashboardCards.columnsForWidth("auto", 500), 2, "auto mode begins at 500 px")
            Test.same(DashboardCards.drawerWidthForScreenWidth(1920), 560, "drawer keeps established maximum width")
            Test.same(DashboardCards.drawerWidthForScreenWidth(800), 560, "medium screen retains maximum width")
            Test.same(DashboardCards.drawerWidthForScreenWidth(400), 368, "narrow screen preserves 32 px outer inset")
        })

        // Port of test_dashboard_independent_cards.sh.
        Test.runCase("Dashboard visibility and card order remain independent", function() {
            var visible = DashboardCards.normalize(["system", "media", "system", "unknown"])
            Test.deepSame(visible, ["system", "media"], "visibility removes duplicates and unknown IDs")
            var enabled = DashboardCards.setEnabled(visible, "today", true)
            Test.deepSame(enabled, ["system", "media", "today"], "enabling a card does not rewrite order")
            var order = DashboardCards.normalizeOrder(["media", "today", "media", "unknown"])
            Test.deepSame(order, ["media", "today", "system", "network", "weather"], "order contains each known card exactly once")
            Test.same(DashboardCards.contains(enabled, "today"), true, "visibility lookup uses normalized selection")
            Test.same(DashboardCards.indexOf(order, "weather"), 4, "order index resolves appended defaults")
            Test.deepSame(DashboardCards.move(order, "media", 1), ["today", "media", "system", "network", "weather"],
                          "move changes order without changing enabled selection")
        })

        // Port of test_dashboard_modules_toggle.sh.
        Test.runCase("Dashboard card toggles preserve independent module state", function() {
            var start = ["today", "system", "network", "weather", "media"]
            var withoutWeather = DashboardCards.setEnabled(start, "weather", false)
            Test.deepSame(withoutWeather, ["today", "system", "network", "media"], "disabling Weather only removes Weather")
            Test.deepSame(DashboardCards.normalizeOrder(start), ["today", "system", "network", "weather", "media"],
                          "disabled state does not delete configured order")
            Test.deepSame(DashboardCards.setEnabled(withoutWeather, "weather", true),
                          ["today", "system", "network", "media", "weather"],
                          "re-enabling appends the card to visibility selection")
            Test.deepSame(DashboardCards.normalizeOrder(start), start,
                          "visibility changes leave configured card order independent")
            Test.deepSame(DashboardCards.setEnabled(start, "not-a-card", false), start, "unknown card ID cannot alter selection")
            Test.same(DashboardCards.setEnabled(start, "today", false).indexOf("today"), -1, "Today can be hidden independently")
        })

        // Port of test_dashboard_today_card.sh.
        Test.runCase("Today card remains a first-class ordered Dashboard card", function() {
            Test.deepSame(DashboardCards.DEFAULT_IDS, ["today", "system", "network", "weather", "media"], "Today is in canonical card catalog")
            Test.same(DashboardCards.defaults().indexOf("today"), 0, "Today is part of default enabled selection")
            var legacy = DashboardCards.normalize(["system", "network", "weather", "media"])
            Test.deepSame(legacy, ["system", "network", "weather", "media"], "four-card user selection is not silently expanded")
            var visible = DashboardCards.orderedVisible(["media", "today", "system"], ["today", "system", "media"])
            Test.deepSame(visible.map(function(card) { return card.id }), ["media", "today", "system"], "visible card list follows independent configured order")
        })

        // Port of test_dashboard_visibility_animation.sh.
        Test.runCase("Dashboard visibility animation styles resolve against panel geometry", function() {
            Test.same(DashboardAnimation.normalizeVisibilityStyle("slideLeft"), "slideLeft", "explicit style retained")
            Test.same(DashboardAnimation.normalizeVisibilityStyle("invalid"), "auto", "invalid style falls back to auto")
            Test.same(DashboardAnimation.resolveVisibilityStyle("auto", 0, 560, 1920), "slideLeft", "left-aligned Dashboard exits left")
            Test.same(DashboardAnimation.resolveVisibilityStyle("auto", 1360, 560, 1920), "slideRight", "right-aligned Dashboard exits right")
            Test.same(DashboardAnimation.hiddenX("slideLeft", 100, 560, 1920, 16), -576, "left hidden position includes margin")
            Test.same(DashboardAnimation.hiddenX("slideRight", 100, 560, 1920, 16), 1936, "right hidden position uses screen edge")
            Test.same(DashboardAnimation.hiddenY("slideUp", 100, 300, 1080, 16), -316, "up hidden position includes panel height")
            Test.same(DashboardAnimation.hiddenY("slideDown", 100, 300, 1080, 16), 1096, "down hidden position uses screen edge")
            Test.same(DashboardAnimation.geometryReady(560, 700, 560, 700, 560, 700), true, "matching resolved geometry is ready")
            Test.same(DashboardAnimation.geometryReady(1, 1, 1, 1, 560, 700), false, "transient 1x1 geometry is rejected")
            Test.same(DashboardAnimation.normalizeDuration(6000), 5000, "animation duration is capped")
            Test.same(DashboardAnimation.transitionDuration("none", 240), 0, "none transition has zero duration")
            Test.same(DashboardAnimation.usesFade("fade"), true, "fade style uses opacity transition")
        })

        // Port of test_dashboard_wide_compact_media_artwork.sh.
        Test.runCase("Player and Dashboard share safe artwork URL normalization", function() {
            var shellDir = "/home/test/.config/quickshell"
            Test.same(PlayerImage.imageSourceForPath("", shellDir), "", "empty artwork has no source")
            Test.same(PlayerImage.imageSourceForPath(shellDir + "/assets/1px.png", shellDir), "", "transparent sentinel has no source")
            Test.same(PlayerImage.isPlaceholderImage(shellDir + "/assets/album_cover.png", shellDir), true, "fallback cover is not counted as artwork")
            Test.same(PlayerImage.imageSourceForPath("https://cdn.example.test/cover.jpg?size=256", shellDir),
                      "https://cdn.example.test/cover.jpg?size=256", "HTTP URLs remain unchanged")
            Test.same(PlayerImage.imageSourceForPath("image://icons/music", shellDir), "image://icons/music", "image provider URL remains unchanged")
            Test.same(PlayerImage.imageSourceForPath("qrc:/icons/music.svg", shellDir), "qrc:/icons/music.svg", "qrc URL remains unchanged")
            Test.same(PlayerImage.imageSourceForPath("/home/test/Music/cover one.jpg", shellDir),
                      "file:///home/test/Music/cover%20one.jpg", "local path with spaces is encoded once")
            Test.same(PlayerImage.imageSourceForPath("file:///home/test/Music/cover%20one%23two.jpg", shellDir),
                      "file:///home/test/Music/cover%20one%23two.jpg", "existing file URL encoding is normalized once")
            Test.same(PlayerImage.imageSourceForPath("file://localhost/home/test/cover%20one.jpg", shellDir),
                      "file:///home/test/cover%20one.jpg", "localhost file URL normalizes to local file URL")
            Test.check(dashboardSource.text().indexOf('import "../js/player/PlayerImage.js" as PlayerImage') >= 0,
                       "Dashboard imports shared PlayerImage helper")
            Test.check(playerSource.text().indexOf('import "../js/player/PlayerImage.js" as PlayerImage') >= 0,
                       "Player imports shared PlayerImage helper")
        })

        Test.finish("dashboard-layout", 7)
    }
}
