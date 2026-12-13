import Quickshell
import Quickshell.Io
import QtQml
import "../lib/TestAssertions.js" as Test
import "../../../js/timer/TimerDaemonLifecycle.js" as DaemonLifecycle

ShellRoot {
    FileView {
        id: widgetSource
        path: Qt.resolvedUrl("../../../components/TimerWidget.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("daemon recovery follows settings load and is independent of widget visibility", function() {
            Test.same(DaemonLifecycle.shouldKeepDaemonRunning(true), true,
                      "loaded settings keep the runtime daemon alive")
            Test.same(DaemonLifecycle.shouldKeepDaemonRunning(false), false,
                      "a settings reload does not restart a stopped daemon prematurely")
            Test.same(DaemonLifecycle.shouldKeepDaemonRunning(true, false), true,
                      "hiding the Timer module does not stop scheduled countdowns")
            Test.same(DaemonLifecycle.shouldKeepDaemonRunning(false, false), false,
                      "unloaded settings always stop the runtime daemon")
        })
        Test.runCase("daemon restart backoff grows and stays bounded", function() {
            Test.same(DaemonLifecycle.restartDelayMs(0), 1000, "first recovery waits one second")
            Test.same(DaemonLifecycle.restartDelayMs(1), 2000, "second recovery waits two seconds")
            Test.same(DaemonLifecycle.restartDelayMs(2), 4000, "third recovery waits four seconds")
            Test.same(DaemonLifecycle.restartDelayMs(3), 8000, "fourth recovery waits eight seconds")
            Test.same(DaemonLifecycle.restartDelayMs(4), 15000, "retries cap at fifteen seconds")
            Test.same(DaemonLifecycle.restartDelayMs(99), 15000, "long failure streak remains capped")
            Test.same(DaemonLifecycle.restartDelayMs(-1), 1000, "negative attempts normalize safely")
            Test.same(DaemonLifecycle.restartDelayMs("invalid"), 1000, "invalid attempts normalize safely")
            Test.same(DaemonLifecycle.nextRestartAttempt(0), 1, "attempt counter advances")
            Test.same(DaemonLifecycle.nextRestartAttempt(4), 4, "attempt counter saturates")
        })
        Test.runCase("TimerWidget supervises the Process without a tight restart loop", function() {
            var widget = widgetSource.text()
            Test.includesText(widget, 'running: Settings.loaded && !root.timerDaemonRestartScheduled',
                              "process starts after settings load regardless of Timer widget visibility")
            Test.includesText(widget, 'onRunningChanged:', "unexpected process exits are observed")
            Test.includesText(widget, 'timerDaemonRestartTimer.restart()', "recovery is delayed instead of immediate spinning")
            Test.includesText(widget, 'root.timerDaemonRestartAttempt = 0', "a valid snapshot clears the failure streak")
            Test.includesText(widget, 'root.resetTimerDaemonRecovery()', "settings unload cancels pending runtime recovery")
        })
        Test.finish("timer-daemon-restart", 3)
    }
}
