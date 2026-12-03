#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
OPTIONS="$ROOT/components/TimerOptions.qml"
SHELL="$ROOT/shell.qml"
source "$ROOT/tests/lib/assertions.sh"
options="$OPTIONS"
shell="$SHELL"
for token in 'ParallelAnimation {
        id: visualTransition' 'visualTransition.start()' 'visualTransition.stop()' 'slideXAnimation' 'slideYAnimation' 'property: "slideOffsetX"' 'property: "slideOffsetY"' 'onFinished: root.finishCloseOnce()' 'function finishCloseOnce()' 'closeSignalSent = true' 'function startClose()' 'closeSignalSent = false' 'closing = true' 'syncVisualState()' 'function onAnimationTimerOptionsVisibilityStyleChanged() { root.syncVisualState() }' 'Config.animationTimerOptionsVisibilityStyle !== "none"'; do
    qsw_assert_contains "$options" "$token" 'TimerOptions lifecycle contract'
done
qsw_assert_not_contains "$options" 'showOpacityAnimation.start()' 'legacy opacity animation starter'
qsw_assert_not_contains "$options" 'showScaleAnimation.start()' 'legacy scale animation starter'
qsw_assert_section_contains "$options" 'function finishCloseOnce()' 'function startClose()' 'if (!closing || closeSignalSent) return' 'close completion guard'
qsw_assert_not_contains "$options" 'closeTimer' 'legacy close timer'
for token in 'closeSignalSent = false' 'closing = true' 'syncVisualState()'; do qsw_assert_section_contains "$options" 'function startClose()' 'function updateSelected()' "$token" 'TimerOptions close start'; done
qsw_assert_contains "$shell" 'onCloseFinished: {' 'shell close-finished handler'
qsw_assert_contains "$shell" 'shell.timerOptionsVisible = false' 'shell closes TimerOptions surface'
