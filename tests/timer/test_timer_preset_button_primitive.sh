#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SURFACE="$ROOT/components/primitives/HoverButtonSurface.qml"
BUTTON="$ROOT/components/TimerPresetButton.qml"
TIMER="$ROOT/components/TimerWidget.qml"

for file in "$SURFACE" "$BUTTON" "$TIMER"; do test -f "$file"; done

grep -Fq 'property int acceptedButtons: Qt.LeftButton' "$SURFACE"
grep -Fq 'property bool wheelEnabled: false' "$SURFACE"
grep -Fq 'signal buttonClicked(int button)' "$SURFACE"
grep -Fq 'signal wheelRequested(var wheelEvent)' "$SURFACE"
grep -Fq 'acceptedButtons: root.acceptedButtons' "$SURFACE"
grep -Fq 'if (!root.wheelEnabled)' "$SURFACE"

grep -Fq 'Primitives.HoverButtonSurface {' "$BUTTON"
grep -Fq 'acceptedButtons: Qt.LeftButton | Qt.MiddleButton' "$BUTTON"
grep -Fq 'cursorShape: Qt.ArrowCursor' "$BUTTON"
grep -Fq 'wheelEnabled: true' "$BUTTON"
grep -Fq 'root.wheelAdjusted(' "$BUTTON"

grep -Fq 'delegate: TimerPresetButton {' "$TIMER"
grep -Fq 'Settings.resetTimerPreset(index)' "$TIMER"
grep -Fq '"/scripts/timer", "add", String(modelData)' "$TIMER"
grep -Fq 'Settings.adjustTimerPreset(index, direction * Config.timerWheelStep * multiplier)' "$TIMER"
if grep -A32 -F 'delegate: TimerPresetButton {' "$TIMER" | grep -Eq 'MouseArea|Rectangle[[:space:]]*\{'; then
    echo 'Timer preset delegate duplicates button surface implementation' >&2
    exit 1
fi


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$SURFACE" "test_timer_preset_button_primitive delimiter balance"
qsw_assert_delimiter_balance "$BUTTON" "test_timer_preset_button_primitive delimiter balance"
qsw_assert_delimiter_balance "$TIMER" "test_timer_preset_button_primitive delimiter balance"
printf 'test_timer_preset_button_primitive: OK\n'
