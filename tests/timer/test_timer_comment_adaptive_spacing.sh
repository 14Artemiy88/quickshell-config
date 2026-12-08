#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "Timer comment adaptive spacing: FAIL: $*" >&2; exit 1; }
qml="$ROOT/components/TimerWidget.qml"
[[ -f "$qml" ]] || fail "TimerWidget.qml missing"

# The countdown width must be derived from the real rendered string, so comments
# stay at a steady visual distance for values with different digit counts.
grep -Fq ': Math.ceil(textMetrics.advanceWidth) + 2' "$qml" || \
  fail "default countdown width is not based on measured text width"
grep -Fq 'id: textMetrics' "$qml" || fail "TextMetrics instance missing"
grep -Fq 'font.family: Config.timerElapsedFont' "$qml" || fail "metrics do not use the countdown font"
grep -Fq 'font.pixelSize: timerDisplay.displaySize' "$qml" || fail "metrics do not follow responsive countdown font size"
grep -Fq 'text: timerDisplay.displayText' "$qml" || fail "metrics do not measure the current countdown/sign text"
grep -Fq 'readonly property int effectiveTimerCommentGap' "$qml" || fail "adaptive comment gap is missing"
grep -Fq 'Config.timerCommentGap' "$qml" || fail "user-configurable comment spacing was removed"
# Config references the one canonical default; reset reads that same table.
grep -Fq 'property int timerCommentGap: SettingsDefaults.value("timerCommentGap")' "$ROOT/Config.qml" || \
  fail "Config does not use the canonical timerCommentGap default"
default_gap=$(sed -nE 's/^[[:space:]]*timerCommentGap:[[:space:]]*([0-9]+),?[[:space:]]*$/\1/p' "$ROOT/js/settings/SettingsDefaults.js")
[[ "$default_gap" == "18" ]] || fail "canonical timerCommentGap default is $default_gap, expected 18"
grep -Fq 'spacing: root.effectiveTimerCommentGap' "$qml" || fail "timer rows do not use the adaptive comment gap"
if grep -Fq 'width: 100' "$qml"; then
  fail "fixed-width countdown column still present"
fi

echo "Timer comment adaptive spacing: OK"
