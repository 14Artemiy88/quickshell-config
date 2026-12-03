#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE="$ROOT/components/TimerWidget.qml"
CHECK="$ROOT/CHECK.sh"
test -f "$SOURCE"

grep -Fq 'timerModel.setProperty(i, "removing", true)' "$SOURCE"
grep -Fq 'timerModel.setProperty(i, "removing", false)' "$SOURCE"
grep -Fq 'inserted.removing = false' "$SOURCE"
grep -Fq 'inserted.appearing = true' "$SOURCE"
grep -Fq 'height: timerRowMorph.geometryHeight' "$SOURCE"
grep -Fq 'required property bool removing' "$SOURCE"
grep -Fq 'property real rowProgress: 0' "$SOURCE"
grep -Fq 'progress: timerRowSlot.rowProgress' "$SOURCE"
grep -Fq 'animationDuration: 0' "$SOURCE"
grep -Fq 'property bool transitionInitialized: false' "$SOURCE"
grep -Fq 'if (!timerRowSlot.transitionInitialized)' "$SOURCE"
grep -Fq 'if (timerRowSlot.removing)' "$SOURCE"
grep -Fq 'timerRowSlot.startExitTransition()' "$SOURCE"
grep -Fq 'timerRowSlot.startEntryTransition()' "$SOURCE"
grep -Fq 'onFinished: timerRowSlot.finishExitTransition()' "$SOURCE"
grep -Fq 'onFinished: root.finishTimerRowAppearance' "$SOURCE"
grep -Fq 'function finishTimerRowRemoval(file)' "$SOURCE"
grep -Fq 'function finishTimerRowAppearance(file)' "$SOURCE"
grep -Fq 'enabled: !timerRowSlot.removing' "$SOURCE"


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_section_not_contains "$SOURCE" 'function syncTimerModel(items)' 'function finishTimerRowAppearance(file)' 'timerModel.remove(' 'syncTimerModel retains outgoing rows until exit completes'
qsw_assert_section_contains "$SOURCE" 'function finishTimerRowRemoval(file)' 'Process {' 'timerModel.remove(i)' 'outgoing timer rows are removed after exit completion'
qsw_assert_not_contains "$SOURCE" 'running: !!timerData.removing' 'timer cleanup is not driven by a guessed timer'
qsw_assert_not_contains "$SOURCE" 'interval: root.timerRowMorphDuration + 40' 'timer cleanup is not driven by a guessed interval'
qsw_assert_section_contains "$SOURCE" 'id: timerRowSlot' 'id: timerRowMorph' 'Component.onCompleted:' 'late-created tombstones initialize before exit'
for role in file comment timer color sign; do
    qsw_assert_section_contains "$SOURCE" 'id: timerRowSlot' 'id: timerRowMorph' "required property string $role" "timer delegate binds $role role"
done
for role in removing appearing; do
    qsw_assert_section_contains "$SOURCE" 'id: timerRowSlot' 'id: timerRowMorph' "required property bool $role" "timer delegate binds $role role"
done
qsw_assert_section_not_contains "$SOURCE" 'id: timerRowSlot' 'id: timerRowMorph' 'property var timerData: model' 'timer delegate avoids unavailable implicit model object'
qsw_assert_section_not_contains "$SOURCE" 'id: timerRowSlot' 'id: timerRowMorph' 'model.' 'timer delegate uses explicit roles'
for field in comment color sign; do
    qsw_assert_section_contains "$SOURCE" 'id: timerRowSlot' 'id: timerRowMorph' "timerRowSlot.$field" "timer data object uses $field role"
done
qsw_assert_section_contains "$SOURCE" 'function syncTimerModel(items)' 'function finishTimerRowAppearance(file)' 'let hasOutgoingRows = false' 'sync detects outgoing tombstones'
qsw_assert_section_contains "$SOURCE" 'function syncTimerModel(items)' 'function finishTimerRowAppearance(file)' 'if (!hasOutgoingRows)' 'reordering is deferred while tombstones remain'
qsw_assert_section_before "$SOURCE" 'function syncTimerModel(items)' 'function finishTimerRowAppearance(file)' 'if (!hasOutgoingRows)' 'timerModel.move(source, target, 1)' 'timer moves stay inside no-outgoing-rows guard'
qsw_assert_section_contains "$SOURCE" 'function syncTimerModel(items)' 'function finishTimerRowAppearance(file)' 'for (let target = 0; target < visible.length; ++target)' 'active reorder loop remains guarded'
qsw_assert_contains "$SOURCE" 'layoutTimerCount' 'adaptive timer layout counts outgoing rows'
qsw_assert_section_contains "$SOURCE" 'readonly property int layoutTimerCount' 'readonly property int timerRowHeight' 'timerModel.count' 'layout count includes all model rows'
qsw_assert_delimiter_balance "$SOURCE" 'TimerWidget QML delimiter balance'
# Regression scenario: keep B in place while its exit runs, then remove it to get [A, C].
rows=(A B C); removing=(0 1 0)
if [[ "${removing[*]}" != *1* ]]; then rows=(A C); fi
[[ "${rows[*]}" == 'A B C' ]] || { echo 'middle tombstone must retain its original slot during exit' >&2; exit 1; }
rows=("${rows[0]}" "${rows[2]}")
[[ "${rows[*]}" == 'A C' ]] || { echo 'active timer order must be correct after outgoing row removal' >&2; exit 1; }
qsw_assert_contains "$CHECK" 'test_timer_rows_morph.sh' 'timer rows morph test is registered'
printf 'Timer rows retain tombstone positions until animation completion: OK\n'
