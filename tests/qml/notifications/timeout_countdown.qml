import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/notifications/NotificationTimeout.js" as Timeout
import "../lib/TestAssertions.js" as Test

ShellRoot {
    id: root
    property int timerTicks: 0
    property double firstTickAt: 0
    FileView { id: notifications; path: Qt.resolvedUrl("../../../components/notifications/Notifications.qml"); blockLoading: true; printErrors: false }

    Timer {
        id: eventLoopTimer
        interval: 12
        repeat: true
        running: false
        onTriggered: {
            var now = Date.now()
            root.timerTicks += 1
            if (root.timerTicks === 1) root.firstTickAt = now
            if (root.timerTicks >= 3) {
                stop()
                watchdog.stop()
                Test.same(root.timerTicks, 3, "QML Timer dispatched three real event-loop callbacks")
                Test.check(root.firstTickAt > 0 && now > 0, "successive Timer callbacks capture real wall-clock timestamps")
                Test.same(Timeout.elapsedDelta(root.firstTickAt, now) >= 0, true, "measured countdown delta never becomes negative")
                Test.same(eventLoopTimer.running, false, "one-shot test sequence stops its repeating Timer")
                Test.finish("notifications-timeout-countdown", 1)
            }
        }
    }

    Timer {
        id: watchdog
        interval: 1500
        repeat: false
        running: false
        onTriggered: {
            Test.check(false, "QML event loop Timer did not deliver its callbacks before watchdog")
            eventLoopTimer.stop()
            Test.finish("notifications-timeout-countdown", 1)
        }
    }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("notification countdown uses measured elapsed deltas and a real QML Timer", function() {
            var cases = [[1000, 1016, 16], [1000, 1033, 33], [1000, 1200, 200], [1000, 1000, 0], [0, 1016, 0], [-1, 1016, 0], [1016, 1000, 0], ["bad", 1016, 0], [1000, NaN, 0], [1000, Infinity, 0]]
            for (var i = 0; i < cases.length; ++i)
                Test.same(Timeout.elapsedDelta(cases[i][0], cases[i][1]), cases[i][2], "elapsed delta case " + i)
            var qml = notifications.text()
            Test.same(qml.indexOf("NotificationTimeout.elapsedDelta(card.visibleTimeoutLastTick, tickNow)") >= 0, true, "notification countdown uses measured wall-clock delta")
            Test.same(qml.indexOf("card.visibleTimeoutElapsed += interval") < 0, true, "countdown does not assume fixed timer intervals")
            Test.same(qml.indexOf("card.pointerHovered") >= 0, true, "hover pauses visible countdown")
            eventLoopTimer.start()
            watchdog.start()
        })
    }
}
