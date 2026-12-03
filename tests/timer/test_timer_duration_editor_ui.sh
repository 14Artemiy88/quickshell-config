#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OPTIONS="$ROOT/components/TimerOptions.qml"
WIDGET="$ROOT/components/TimerWidget.qml"
SHELL="$ROOT/shell.qml"
SCRIPT="$ROOT/scripts/timer"
DAEMON="$ROOT/scripts/timer.d/daemon.sh"

for file in "$OPTIONS" "$WIDGET" "$SHELL" "$SCRIPT" "$DAEMON"; do
    [[ -f "$file" ]] || { echo "Missing timer duration editor file: $file" >&2; exit 1; }
done

grep -Fq 'duration: { id: "duration", icon: Config.timerOptionsDurationIcon' "$OPTIONS" || { echo 'Timer options popup has no configurable duration-edit action' >&2; exit 1; }
grep -Fq 'modelData.id === "duration"' "$OPTIONS" || { echo 'Timer options duration edit action is not routed' >&2; exit 1; }
grep -Fq 'property bool durationMode: false' "$OPTIONS" || { echo 'Timer duration editor mode is missing' >&2; exit 1; }
grep -Fq 'validator: IntValidator { bottom: 1; top: 10080 }' "$OPTIONS" || { echo 'Timer duration field is not range-validated' >&2; exit 1; }
grep -Fq 'function openDurationEditor()' "$OPTIONS" || { echo 'Duration editor open action is missing' >&2; exit 1; }
grep -Fq 'function saveDuration()' "$OPTIONS" || { echo 'Duration editor save action is missing' >&2; exit 1; }
grep -Fq '"set_duration"' "$OPTIONS" || { echo 'Duration editor does not call the duration update action' >&2; exit 1; }
grep -Fq 'focusable: timerOptionsPopup.commentMode || timerOptionsPopup.durationMode' "$SHELL" || { echo 'Timer overlay does not enable keyboard focus for duration input' >&2; exit 1; }
grep -Fq '"duration_minutes"' "$WIDGET" || { echo 'Timer widget does not sync target duration from daemon data' >&2; exit 1; }
grep -Fq '"duration_minutes":%s' "$DAEMON" || { echo 'Timer daemon does not expose target duration' >&2; exit 1; }
grep -Fq 'set_duration)  timer_set_duration "$2" "$3";;' "$SCRIPT" || { echo 'Timer CLI does not expose set_duration' >&2; exit 1; }


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$OPTIONS" "test_timer_duration_editor_ui delimiter balance"
qsw_assert_delimiter_balance "$SHELL" "test_timer_duration_editor_ui delimiter balance"
printf 'test_timer_duration_editor_ui: OK\n'
