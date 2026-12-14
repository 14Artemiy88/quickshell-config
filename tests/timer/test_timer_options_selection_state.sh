#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
HELPER="$ROOT/js/timer/TimerOptionsSelection.js"
WIDGET="$ROOT/components/TimerWidget.qml"
SHELL="$ROOT/shell.qml"
OPTIONS="$ROOT/components/TimerOptions.qml"

for token in 'function requestSelection(currentFile, pendingFile, closing, requestedFile)' 'if (current === requested)' 'if (current !== "")' 'if (requested === current || requested === pending)' 'function takePendingFile(pendingFile)' 'function discardPendingFile(pendingFile, removedFile)'; do
    qsw_assert_contains "$HELPER" "$token" 'Timer options selection state helper'
done
for token in 'TimerOptionsSelection.js' 'property string pendingOptionsFile: ""' 'property bool optionsClosing: false' 'function requestOptionsForFile(file)' 'function takePendingOptionsFile()' 'function captureOptionsClosingAnchor()' 'function clearOptionsClosingAnchor()' 'property bool optionsClosingRowCenterYValid: false' 'TimerOptionsSelection.resolveAnchorRowCenterY(' 'root.requestOptionsForFile(timerData.file)'; do
    qsw_assert_contains "$WIDGET" "$token" 'TimerWidget options selection lifecycle'
done
request_selection_body="$(sed -n '/function requestOptionsForFile(file)/,/^    }/p' "$WIDGET")"
capture_line="$(printf '%s\n' "$request_selection_body" | grep -nF 'root.captureOptionsClosingAnchor()' | head -n 1 | cut -d: -f1)"
selection_line="$(printf '%s\n' "$request_selection_body" | grep -nF 'TimerOptionsSelection.requestSelection(' | head -n 1 | cut -d: -f1)"
[[ -n "$capture_line" && -n "$selection_line" && "$capture_line" -lt "$selection_line" ]] || {
    echo 'TimerWidget must capture the outgoing row anchor before selection can be cleared' >&2
    exit 1
}
qsw_assert_contains "$SHELL" 'timerWidget.captureOptionsClosingAnchor()'  'popup closes with a frozen selected-row anchor'
qsw_assert_contains "$SHELL" 'timerWidget.clearOptionsClosingAnchor()' 'frozen row anchor is cleared only after close/open handoff'
qsw_assert_contains "$SHELL" 'timerWidget.optionsClosingRowCenterYValid' 'popup anchor uses the frozen row while the card exits'
qsw_assert_contains "$SHELL" 'timerWidget.optionsAnchorRowCenterY' 'popup anchor uses the stable row center resolver'
qsw_assert_contains "$SHELL" 'timerWidget.optionsClosing = true' 'outside dismissal marks the options transition as closing'
qsw_assert_contains "$SHELL" 'var nextFile = timerWidget.takePendingOptionsFile()' 'close completion consumes the latest pending timer'
qsw_assert_contains "$SHELL" 'function timerFileAtOverlayPoint(x, y)' 'fullscreen overlay maps pointer coordinates to timer rows'
qsw_assert_contains "$SHELL" 'timerWidget.requestOptionsForFile(timerFile)' 'fullscreen outside-click catcher routes timer-row clicks instead of swallowing them'
qsw_assert_contains "$SHELL" 'timerFile !== "" && mouse.button === Qt.LeftButton' 'only left-clicks on timer rows switch options; other buttons keep outside dismissal'
qsw_assert_contains "$WIDGET" 'function timerFileAtPoint(localX, localY)' 'TimerWidget identifies a timer row from logical coordinates'
qsw_assert_contains "$SHELL" 'if (nextFile !== "") {' 'a pending timer opens only after the old card exits'
qsw_assert_contains "$SHELL" 'timerWidget.pendingOptionsFile = ""' 'full dismissal clears pending selection'
qsw_assert_contains "$OPTIONS" 'function finishCloseOnce()' 'existing popup animation completion remains authoritative'
qsw_assert_not_contains "$WIDGET" 'root.selectedFile = root.selectedFile === timerData.file ? "" : timerData.file' 'row clicks no longer replace selectedFile without the close phase'
qsw_assert_section_contains "$WIDGET" 'else if (mouse.button === Qt.MiddleButton)' 'else if (mouse.button === Qt.RightButton)' 'discardPendingFile(root.pendingOptionsFile, timerData.file)' 'deleting a queued target cancels it immediately'
qsw_assert_delimiter_balance "$HELPER" 'Timer options selection helper delimiters'
qsw_assert_delimiter_balance "$WIDGET" 'TimerWidget selection lifecycle delimiters'
qsw_assert_delimiter_balance "$SHELL" 'shell TimerOptions lifecycle delimiters'
qsw_assert_contains "$ROOT/CHECK.sh" 'test_timer_options_selection_state.sh' 'Timer options selection state test is registered'
echo 'Timer options selection: same-click toggle, close-before-switch, latest pending target, outside close and deletion cleanup: OK'
