import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/timer/TimerOptionsSelection.js" as Selection
import "../../../js/timer/TimerMouseActions.js" as MouseActions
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

    function widgetSourceForActionStart() {
        return timerWidgetSource.text().indexOf("function updateTimerColorFromRightClick(file)")
    }

    function rightClickActionBody() {
        var source = timerWidgetSource.text()
        var start = source.indexOf("function updateTimerColorFromRightClick(file)")
        var end = source.indexOf("function finishTimerRowAppearance(file)", start)
        return start >= 0 && end > start ? source.slice(start, end) : ""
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

        Test.runCase("middle click deletes another timer without closing the current options card", function() {
            Test.same(Selection.shouldCloseOptionsForMiddleClick("timer-a", "timer-b"), false,
                "a different timer is deleted while the current options card remains open")
            Test.same(Selection.shouldCloseOptionsForMiddleClick("timer-a", "timer-a"), true,
                "middle-clicking the timer whose options are open closes both timer and options")
            Test.same(Selection.shouldCloseOptionsForMiddleClick("", "timer-b"), false,
                "deleting a timer without an open selection does not request popup dismissal")
            Test.same(Selection.shouldCloseOptionsForMiddleClick("timer-a", ""), false,
                "an empty target never closes the options card")
        })

        Test.runCase("right-clicking another timer changes its color without closing the current options card", function() {
            var actionStart = widgetSourceForActionStart()
            Test.check(actionStart >= 0, "the shared TimerWidget right-click action exists")
            Test.includesText(rightClickActionBody(), 'Quickshell.execDetached(', "right-click still dispatches the established timer color command")
            Test.includesText(rightClickActionBody(), '"update_color"', "right-click retains the normal color action")
            Test.check(rightClickActionBody().indexOf("root.selectedFile =") < 0,
                "right-clicking another timer never changes the currently selected options target")
            Test.check(rightClickActionBody().indexOf("captureOptionsClosingAnchor") < 0,
                "right-clicking another timer never starts the options close animation")
        })

        Test.runCase("right-clicking the timer with open options changes its color and keeps the card open", function() {
            Test.includesText(rightClickActionBody(), '"update_color"', "the selected timer still receives its normal color action")
            Test.check(rightClickActionBody().indexOf("root.selectedFile =") < 0,
                "right-clicking the selected timer does not clear its selection")
            Test.check(rightClickActionBody().indexOf("captureOptionsClosingAnchor") < 0,
                "right-clicking the selected timer does not request popup dismissal")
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

        Test.runCase("outgoing card keeps the selected timer color during its close animation", function() {
            var selected = { file: "timer-a", color: "#d46a8b", time_passed: "00:12" }
            var closing = Selection.captureClosingSelection(selected, "")
            Test.same(closing, selected, "clearing the selected file snapshots its current timer data")
            Test.same(closing.color, "#d46a8b", "the outgoing options label keeps the timer's configured color")
            Test.same(Selection.captureClosingSelection(selected, "timer-b"), null,
                "switching to another timer does not retain the old selection after close completion")
            Test.same(Selection.captureClosingSelection(null, ""), null,
                "closing without a selected timer leaves no stale display snapshot")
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
            Test.includesText(widget, 'root.performTimerMouseAction(mouse.button, timerData.file)', "timer row clicks use the configurable action dispatcher")
            Test.includesText(widget, 'case "options":', "the options action remains routed to the selection lifecycle")
            Test.includesText(widget, 'root.requestOptionsForFile(targetFile)', "the options dispatcher opens the selected timer")
            Test.includesText(widget, 'function timerFileAtPoint(localX, localY)', "TimerWidget exposes row hit-testing for the fullscreen overlay")
            Test.includesText(widget, 'function removeTimerFromMiddleClick(file)', "TimerWidget centralizes middle-click deletion for both direct and overlay-routed clicks")
            Test.includesText(widget, 'TimerOptionsSelection.shouldCloseOptionsForMiddleClick(root.selectedFile, targetFile)', "only deleting the selected timer requests options dismissal")
            Test.includesText(widget, 'function updateTimerColorFromRightClick(file)', "TimerWidget retains the established random-color action")
            Test.includesText(widget, 'function performTimerMouseAction(button, file)', "all pointer buttons use a single configurable dispatcher")
            Test.includesText(widget, 'TimerMouseActions.actionForButton(', "the dispatcher resolves the selected button through the action helper")
            Test.includesText(widget, 'case "none":', "Nothing consumes the row click without performing an action")
            Test.includesText(widget, 'case "increase_time":', "configured increase action uses the timer up command")
            Test.includesText(widget, 'case "decrease_time":', "configured decrease action uses the timer down command")
            Test.check(widget.indexOf('TimerOptionsSelection.shouldCloseOptionsForRightClick') < 0, "right-click no longer routes through an options-dismissal predicate")
            Test.includesText(widget, 'root.performTimerMouseAction(mouse.button, timerData.file)', "direct row clicks use the configurable dispatcher")
            Test.includesText(shell, 'function timerFileAtOverlayPoint(x, y)', "the overlay maps its click to TimerWidget logical coordinates")
            Test.includesText(shell, 'timerWidget.performTimerMouseAction(mouse.button, timerFile)', "all overlay-routed row clicks use the same configurable dispatcher")
            Test.includesText(shell, 'timerOptionsOverlay.timerFileAtOverlayPoint(mouse.x, mouse.y)', "the overlay does not swallow clicks on another timer row")
            Test.includesText(widget, 'property string pendingOptionsFile:', "TimerWidget stores a pending selection")
            Test.includesText(widget, 'property bool optionsClosing:', "TimerWidget tracks an in-flight close")
            Test.includesText(options, 'closeRequested()', "the existing popup exit lifecycle remains connected")
            Test.includesText(options, 'closingSelection = TimerOptionsSelection.captureClosingSelection(selected, selectedFile)', "the outgoing timer snapshot is captured before selection is refreshed")
            Test.includesText(options, 'readonly property var displaySelection: root.selected || root.closingSelection', "the popup keeps the selected timer text and color during exit")
            Test.includesText(options, 'closingSelection = null', "the outgoing timer snapshot is released after the exit animation")
            Test.includesText(shell, 'timerWidget.takePendingOptionsFile()', "shell consumes the queued timer after close")
            Test.includesText(shell, 'shell.timerOptionsVisible = true', "the stable overlay is re-enabled before the next card opens")
        })

        Test.runCase("mouse action catalog includes Nothing and all supported timer actions", function() {
            var ids = MouseActions.actionIds()
            var labels = MouseActions.actionLabels()
            Test.same(ids.length, 8, "the action catalog exposes eight stable action IDs")
            Test.same(ids[0], "none", "Nothing is a first-class action ID")
            Test.same(labels[0], "Ничего", "Nothing has an explicit Russian Settings label")
            Test.same(ids[1], "options", "the options toggle remains configurable")
            Test.same(ids[2], "delete", "timer deletion remains configurable")
            Test.same(ids[3], "toggle_pause", "pause/continue remains configurable")
            Test.same(ids[4], "random_color", "random color remains configurable")
            Test.same(ids[5], "restart", "countdown restart remains configurable")
            Test.same(ids[6], "increase_time", "time increase remains configurable")
            Test.same(ids[7], "decrease_time", "time decrease remains configurable")
        })

        Test.runCase("left middle and right mouse actions are resolved independently", function() {
            Test.same(MouseActions.actionForButton("left", "toggle_pause", "delete", "random_color"), "toggle_pause",
                "left click uses its own configured action")
            Test.same(MouseActions.actionForButton("middle", "toggle_pause", "none", "random_color"), "none",
                "middle click can be explicitly disabled")
            Test.same(MouseActions.actionForButton("right", "toggle_pause", "delete", "increase_time"), "increase_time",
                "right click can increase the timer")
            Test.same(MouseActions.actionForButton("unknown", "options", "delete", "random_color"), "none",
                "unknown buttons never inherit another button's action")
        })

        Test.runCase("invalid persisted mouse actions fall back safely", function() {
            Test.same(MouseActions.normalizeAction("not-an-action", "options"), "options",
                "invalid saved values use the documented per-button default")
            Test.same(MouseActions.normalizeAction("none", "options"), "none",
                "the explicit Nothing action is not replaced by a default")
            Test.same(MouseActions.normalizeAction("delete", "options"), "delete",
                "valid action IDs survive normalization")
            Test.same(MouseActions.actionFromIndex(-1), "none",
                "invalid UI indices resolve to the safe no-op action")
        })

        Test.runCase("mouse time-adjust step is limited to one five or ten minutes", function() {
            Test.same(MouseActions.normalizeAdjustStep(1), 1, "one-minute step is retained")
            Test.same(MouseActions.normalizeAdjustStep(5), 5, "five-minute step is retained")
            Test.same(MouseActions.normalizeAdjustStep(10), 10, "ten-minute step is retained")
            Test.same(MouseActions.normalizeAdjustStep(7), 1, "unsupported steps fall back to one minute")
            Test.same(MouseActions.adjustStepFromIndex(2), 10, "the final Settings choice maps to ten minutes")
            Test.same(MouseActions.usesAdjustStep("none", "increase_time", "random_color"), true,
                "step control is relevant when any button adjusts time")
            Test.same(MouseActions.usesAdjustStep("options", "delete", "random_color"), false,
                "step control is unnecessary when no button adjusts time")
        })

        Test.finish("timer-options-selection", 18)
    }
}
