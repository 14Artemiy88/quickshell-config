#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"
OPTIONS="$ROOT/components/TimerOptions.qml"
start=$'PanelWindow {\n            id: timerOptionsOverlay'
end=$'PanelWindow {\n            id: timerFinishedPopup'
for needle in \
  'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(timerWindow.screen) && Settings.timer' 'TimerOptions {' 'MouseArea {' \
  'onClicked: mouse => {' \
  'timerOptionsOverlay.timerFileAtOverlayPoint(mouse.x, mouse.y)' \
  'timerWidget.performTimerMouseAction(mouse.button, timerFile)' \
  'timerOptionsOverlay.closeForOptions()' \
  'mask: Region { item: timerOptionsInputRegion }' \
  'width: shell.timerOptionsVisible ? parent.width : 0' \
  'height: shell.timerOptionsVisible ? parent.height : 0' \
  'focusable: timerOptionsPopup.commentMode'; do
  qsw_assert_section_contains "$SHELL_QML" "$start" "$end" "$needle" "TimerOptions persistent surface: $needle"
done
for forbidden in PopupWindow grabFocus 'visible: shell.timerOptionsVisible'; do
  qsw_assert_section_not_contains "$SHELL_QML" "$start" "$end" "$forbidden" "TimerOptions obsolete surface pattern: $forbidden"
done
for needle in \
  'var targetOpacity = hidden && (fadeEnabled || style === "none") ? 0 : 1' \
  'showOpacityAnimation.duration = fadeEnabled ? duration : 0' \
  'Translate {' 'clip: true' \
  'slideXAnimation.duration = slideX ? duration : 0' \
  'slideYAnimation.duration = slideY ? duration : 0'; do
  qsw_assert_contains "$OPTIONS" "$needle" "TimerOptions animation wiring: $needle"
done
qsw_assert_not_contains "$OPTIONS" 'popupCollapseScale' 'obsolete popup collapse scale is removed'
qsw_assert_section_contains "$OPTIONS" 'if (!animationsActive())' 'var baseDuration' 'opacity = targetOpacity' 'none mode applies target opacity immediately'
qsw_assert_section_contains "$OPTIONS" 'if (!animationsActive())' 'var baseDuration' 'finishCloseOnce()' 'none mode finishes close immediately'
printf 'Timer options stays on a persistent surface; fade/none and true clipped slide are QML-driven: OK\n'
