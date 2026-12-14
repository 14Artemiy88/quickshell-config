import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/timer/TimerOptionsSelection.js" as Selection
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView {
        id: timerWidgetSource
        path: Qt.resolvedUrl("../../../components/TimerWidget.qml")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: timerOptionsSource
        path: Qt.resolvedUrl("../../../components/TimerOptions.qml")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: shellSource
        path: Qt.resolvedUrl("../../../shell.qml")
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("first timer click opens its options directly", function() {
            var state = Selection.requestSelection("", "", false, "timer-a")
            Test.same(state.selectedFile, "timer-a", "the first selected timer opens without a close phase")
            Test.same(state.pendingFile, "", "a direct open has no pending target")
        })

        Test.runCase("clicking the active timer closes its options", function() {
            var state = Selection.requestSelection("timer-a", "", false, "timer-a")
            Test.same(state.selectedFile, "", "repeating the active timer click clears the current selection")
            Test.same(state.pendingFile, "", "closing the active timer does not queue a reopen")
        })

        Test.runCase("clicking another timer closes the current card before switching", function() {
            var state = Selection.requestSelection("timer-a", "", false, "timer-b")
            Test.same(state.selectedFile, "", "the current options card is deselected for its exit transition")
            Test.same(state.pendingFile, "timer-b", "the requested timer waits until close completion")
        })

        Test.runCase("the latest timer clicked during closing replaces the pending target", function() {
            var first = Selection.requestSelection("timer-a", "timer-b", true, "timer-c")
            Test.same(first.selectedFile, "timer-a", "the outgoing selection stays stable during its exit")
            Test.same(first.pendingFile, "timer-c", "the newest click replaces the pending target")
        })

        Test.runCase("repeating a pending timer click cancels the switch", function() {
            var state = Selection.requestSelection("timer-a", "timer-b", true, "timer-b")
            Test.same(state.pendingFile, "", "clicking the queued target again cancels the reopen")
            Test.same(state.selectedFile, "timer-a", "the outgoing card is allowed to finish closing")
        })

        Test.runCase("clicking the still-selected timer during outside dismissal cancels a pending switch", function() {
            var state = Selection.requestSelection("timer-a", "timer-b", true, "timer-a")
            Test.same(state.pendingFile, "", "the outgoing timer click cancels the switch")
            Test.same(state.selectedFile, "timer-a", "the in-flight close remains authoritative")
        })

        Test.runCase("close completion consumes the latest pending file exactly once", function() {
            var pending = Selection.takePendingFile("timer-c")
            Test.same(pending, "timer-c", "the latest queued timer is returned for reopening")
            Test.same(Selection.takePendingFile(""), "", "a second close completion has no duplicate target")
        })

        Test.runCase("outside click closes without opening another timer", function() {
            Test.same(Selection.takePendingFile(""), "", "outside dismissal has no queued selection")
            Test.same(Selection.discardPendingFile("timer-b", "timer-b"), "", "removing the queued timer clears it")
            Test.same(Selection.discardPendingFile("timer-b", "timer-c"), "timer-b", "removing another timer preserves the pending target")
        })

        Test.runCase("outgoing card keeps its original vertical anchor after selection clears", function() {
            Test.same(Selection.resolveAnchorRowCenterY(true, 27, 72), 27,
                "a first-row card keeps its captured anchor instead of jumping to the fallback/second row")
            Test.same(Selection.resolveAnchorRowCenterY(true, 91, 40), 91,
                "a third-row card keeps its captured anchor instead of jumping toward the second row")
            Test.same(Selection.resolveAnchorRowCenterY(false, 91, 40), 40,
                "a newly opened card follows the live selected-row anchor after the close completes")
            Test.same(Selection.resolveAnchorRowCenterY(true, NaN, 40), 40,
                "invalid frozen geometry safely falls back to the live anchor")
        })

        var widget = timerWidgetSource.text()
        var options = timerOptionsSource.text()
        var shell = shellSource.text()
        Test.runCase("production TimerWidget and shell wire the close-then-open lifecycle", function() {
            Test.includesText(widget, 'TimerOptionsSelection.requestSelection(', "TimerWidget delegates click state to the selection helper")
            Test.includesText(widget, 'root.requestOptionsForFile(timerData.file)', "timer row clicks use the selection lifecycle")
            Test.includesText(widget, 'function timerFileAtPoint(localX, localY)', "TimerWidget exposes row hit-testing for the fullscreen overlay")
            Test.includesText(shell, 'function timerFileAtOverlayPoint(x, y)', "the overlay maps its click to TimerWidget logical coordinates")
            Test.includesText(shell, 'timerWidget.requestOptionsForFile(timerFile)', "clicks intercepted by the overlay are routed back to timer selection")
            Test.includesText(shell, 'mouse.button === Qt.LeftButton', "only left-click switches timer options; existing other-button dismissal remains unchanged")
            Test.includesText(shell, 'timerOptionsOverlay.timerFileAtOverlayPoint(mouse.x, mouse.y)', "the overlay does not swallow clicks on another timer row")
            Test.includesText(widget, 'property string pendingOptionsFile:', "TimerWidget stores a pending selection")
            Test.includesText(widget, 'property bool optionsClosing:', "TimerWidget tracks an in-flight close")
            Test.includesText(options, 'closeRequested()', "the existing popup exit lifecycle remains connected")
            Test.includesText(shell, 'timerWidget.takePendingOptionsFile()', "shell consumes the queued timer after close")
            Test.includesText(shell, 'shell.timerOptionsVisible = true', "the stable overlay is re-enabled before the next card opens")
        })

        Test.finish("timer-options-selection", 10)
    }
}
