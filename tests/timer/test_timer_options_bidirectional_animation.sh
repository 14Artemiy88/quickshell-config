#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
OPTIONS="$ROOT/components/TimerOptions.qml"
SHELL="$ROOT/shell.qml"
source "$ROOT/tests/lib/assertions.sh"
options="$OPTIONS"
shell="$SHELL"
for token in 'property bool popupHasBeenShown: false' 'if (!closing && selectedFile === "" && !popupHasBeenShown)' 'visualTransition.start()' 'visualTransition.stop()'; do qsw_assert_contains "$options" "$token" 'TimerOptions bidirectional state'; done
for token in 'popupHasBeenShown = true' 'else if (!closing && popupHasBeenShown)' 'closeRequested()' 'slideOffsetX = slideTargetX(true, style)' 'slideOffsetY = slideTargetY(true, style)'; do
    qsw_assert_section_contains "$options" 'onSelectedFileChanged: {' 'onTimersChanged:' "$token" 'TimerOptions selection close/open path'
done
for token in 'popupHasBeenShown = false' 'closeFinished()'; do
    qsw_assert_section_contains "$options" 'function finishCloseOnce()' 'function startClose()' "$token" 'TimerOptions finish close state'
done
for token in 'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(timerWindow.screen) && Settings.timer' 'function closeForOptions()' 'timerOptionsPopup.startClose()' 'timerOptionsOverlay.hideAfterClose()' 'TimerOptions {' 'z: 1'; do
    qsw_assert_section_contains "$shell" $'PanelWindow {\n            id: timerOptionsOverlay' $'\n        PanelWindow {' "$token" 'TimerOptions persistent shell surface'
done
qsw_assert_not_contains "$shell" 'PopupWindow' 'TimerOptions must not use PopupWindow'
qsw_assert_not_contains "$shell" 'timerOptionsOverlay.openForOptions()' 'no explicit surface reopen path'
qsw_assert_contains "$shell" 'timerOptionsOverlay.closeForOptions()' 'close request path'
for token in 'Translate {' 'popupTranslation' 'slideXAnimation.duration = slideX ? duration : 0' 'slideYAnimation.duration = slideY ? duration : 0'; do qsw_assert_contains "$options" "$token" 'TimerOptions translated animation'; done
