#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
shell="$ROOT/shell.qml"; options="$ROOT/components/TimerOptions.qml"
panel_start='id: timerOptionsOverlay'
panel_end='id: timerFinishedPopup'
for token in \
    'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(timerWindow.screen) && Settings.timer' 'screen: timerWindow.screen' \
    'anchors.top: true' 'anchors.left: true' 'anchors.right: true' 'anchors.bottom: true' \
    'focusable: timerOptionsPopup.commentMode || timerOptionsPopup.durationMode || timerOptionsPopup.colorMode' \
    'WlrLayershell.layer: WlrLayer.Overlay' 'mask: Region { item: timerOptionsInputRegion }' \
    'width: shell.timerOptionsVisible ? parent.width : 0' \
    'height: shell.timerOptionsVisible ? parent.height : 0' \
    'TimerOptions {' 'x: Settings.geometry.timerOptions[0]' \
    'y: timerOptionsOverlay.timerOptionsAnchoredY()' 'function timerOptionsAnchoredY()' 'z: 1' \
    'onCloseFinished: {' 'timerOptionsOverlay.hideAfterClose()'; do
    qsw_assert_section_contains "$shell" "$panel_start" "$panel_end" "$token" 'timer options layer-shell surface and popup remain in the overlay block'
done
qsw_assert_section_contains "$shell" "$panel_start" "$panel_end" 'MouseArea {' 'outside-click catcher remains in overlay'
qsw_assert_section_contains "$shell" "$panel_start" "$panel_end" 'MouseArea {' 'anchors.fill: parent'
qsw_assert_section_contains "$shell" "$panel_start" "$panel_end" 'MouseArea {' 'enabled: shell.timerOptionsVisible && !timerOptionsPopup.closing'
qsw_assert_section_contains "$shell" "$panel_start" "$panel_end" 'MouseArea {' 'onClicked: mouse => {'
qsw_assert_section_contains "$shell" "$panel_start" "$panel_end" 'MouseArea {' 'timerWidget.performTimerMouseAction(mouse.button, timerFile)'
qsw_assert_section_contains "$shell" "$panel_start" "$panel_end" 'MouseArea {' 'timerOptionsOverlay.closeForOptions()' 
for token in 'shell.timerOptionsVisible = false' 'timerOptionsPopup.commentMode = false' 'timerOptionsPopup.closeColorEditor()' 'timerOptionsPopup.startClose()'; do
    qsw_assert_section_contains "$shell" 'function closeForOptions()' 'function hideAfterClose()' "$token" 'close action resets editing and starts popup close'
done
qsw_assert_section_not_contains "$shell" "$panel_start" "$panel_end" 'setSurfaceVisible'
qsw_assert_section_not_contains "$shell" "$panel_start" "$panel_end" 'grabFocus'
qsw_assert_section_not_contains "$shell" 'id: timerWindow' 'TimerWidget { id: timerWidget' 'keyboardEnabled: timerOptionsPopup.commentMode'
qsw_assert_section_contains "$options" $'TextInput {\n                id: commentInput' $'\n            }' 'focus: root.commentMode'
for token in 'activeFocusOnPress: true' 'activeFocusOnTab: true' 'selectByMouse: true' 'onActiveFocusChanged:'; do qsw_assert_section_contains "$options" $'TextInput {\n                id: commentInput' $'\n            }' "$token"; done
qsw_assert_section_count "$options" 'function focusCommentInput()' 'onCommentModeChanged:' 'Qt.callLater(function() {' 2
for token in 'commentInput.forceActiveFocus(Qt.OtherFocusReason)' 'commentInput.cursorPosition = commentInput.text.length' 'commentInput.selectAll()' 'if (!root.commentMode || root.closing || !root.enabled) return'; do
    qsw_assert_section_contains "$options" 'function focusCommentInput()' 'onCommentModeChanged:' "$token"
done
qsw_assert_contains "$options" 'if (commentMode) focusCommentInput()'
qsw_assert_contains "$options" 'if (colorMode) focusColorInput()'
qsw_assert_contains "$options" 'colorInput.forceActiveFocus(Qt.OtherFocusReason)'
printf 'Timer options persistent input surface, outside-click dismissal, and comment/duration/color keyboard focus: OK\n'
