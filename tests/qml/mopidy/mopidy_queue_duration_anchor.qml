import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/mopidy/QueueDurationGeometry.js" as QueueDurationGeometry
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: helperFile; path: Qt.resolvedUrl("../../../js/mopidy/QueueDurationGeometry.js"); blockLoading: true; printErrors: false }
    FileView { id: panelFile; path: Qt.resolvedUrl("../../../components/mopidy/MopidyTopPanel.qml"); blockLoading: true; printErrors: false }
    FileView { id: applyFile; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyTimerPlayer.js"); blockLoading: true; printErrors: false }
    FileView { id: settingsFile; path: Qt.resolvedUrl("../../../components/settings/sections/mopidy/SettingsMopidyTimeSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("left alignment uses a non-negative inset from the panel edge", function() {
            Test.same(QueueDurationGeometry.slotX("left", 0, 420, 60), 0,
                      "left mode X=0 anchors at the panel left edge")
            Test.same(QueueDurationGeometry.slotX("left", 14, 420, 60), 14,
                      "positive left X is an inset from the panel edge")
            Test.same(QueueDurationGeometry.slotX("left", -1250, 420, 60), 0,
                      "legacy large negative left X normalizes to the left edge")
        })

        Test.runCase("right alignment remains attached to the icon-cluster edge", function() {
            Test.same(QueueDurationGeometry.slotX("right", 0, 420, 60), 360,
                      "right mode stays immediately before the icon cluster")
            Test.same(QueueDurationGeometry.slotX("right", -8, 420, 60), 352,
                      "negative right offset preserves legacy adjustment")
            Test.same(QueueDurationGeometry.slotX("right", 8, 420, 60), 368,
                      "positive right offset preserves legacy adjustment")
        })

        Test.runCase("invalid offsets and panel geometry recover safely", function() {
            Test.same(QueueDurationGeometry.slotX("left", Number.NaN, 420, 60), 0,
                      "invalid left offset falls back to zero")
            Test.same(QueueDurationGeometry.slotX("right", 0, Number.NaN, 60), -60,
                      "invalid right edge falls back to zero before subtracting slot width")
        })

        Test.runCase("top panel, legacy apply and Settings controls share the anchor contract", function() {
            var helper = helperFile.text()
            var panel = panelFile.text()
            var apply = applyFile.text()
            var settings = settingsFile.text()

            Test.check(helper.indexOf("function slotX(alignment, offset, rightEdge, slotWidth)") >= 0,
                       "the imported production helper exposes the expected slotX API")
            Test.check(panel.indexOf("x: QueueDurationGeometry.slotX(Config.mopidyQueueDurationAlignment") >= 0,
                       "MopidyTopPanel uses the production edge-anchor helper")
            var queueStart = panel.indexOf("id: queueDurationSlot")
            var queueEnd = panel.indexOf("Widgets.MopidyHoverIcon", queueStart)
            var slot = panel.slice(queueStart, queueEnd)
            Test.check(slot.indexOf("x: 0\n                        y: Config.mopidyQueueDurationY") >= 0,
                       "queue duration Text starts at the slot origin")
            Test.check(slot.indexOf("x: Config.mopidyQueueDurationX") < 0,
                       "inner Text does not apply X a second time")
            Test.check(apply.indexOf('if (Config.mopidyQueueDurationAlignment === "left" && Config.mopidyQueueDurationX < 0)') >= 0,
                       "legacy negative-left X is normalized during Settings apply")
            Test.check(settings.indexOf('minimum: Config.mopidyQueueDurationAlignment === "left" ? 0 : -2000') >= 0,
                       "left alignment prevents negative X in the Settings control")
            Test.check(settings.indexOf("X — отступ от левого края панели (0 — у самого края).") >= 0,
                       "Settings explains the left-edge inset semantics")
        })

        Test.finish("audio-mopidy-queue-duration-anchor", 4)
    }
}
