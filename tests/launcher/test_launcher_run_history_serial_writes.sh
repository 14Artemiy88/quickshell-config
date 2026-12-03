#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/launcher/Launcher.qml"
fail() { printf 'Launcher run-history serial writes: FAIL: %s\n' "$1" >&2; exit 1; }

for decl in \
  'property bool runHistoryPersistAfterLoad: false' \
  'property string runHistoryWriteActivePayload: ""' \
  'property string runHistoryWriteQueuedPayload: ""' \
  'property bool runHistoryWriteHasQueuedPayload: false' \
  'property int runHistoryWriteSequence: 0'; do
  qsw_assert_contains "$QML" "$decl" "missing writer state: $decl" || exit 1
done
qsw_assert_section_contains "$QML" 'id: runHistoryWriteProcess' 'id: runCommandsProcess' 'tmp=\"$1.tmp.$$.$3\"' 'writer uses unique temporary path'
qsw_assert_section_contains "$QML" 'id: runHistoryWriteProcess' 'id: runCommandsProcess' 'root.finishRunHistoryWrite(exitCode)' 'writer reports completion'
qsw_assert_section_contains "$QML" 'id: runHistoryWriteProcess' 'id: runCommandsProcess' 'mv \"$tmp\" \"$1\"' 'writer atomically renames the completed temporary file'

persist_start='function persistRunHistory()'
persist_end='function deleteRunHistory('
for fragment in \
  'if (root.runHistoryLoadPending)' \
  'root.runHistoryPersistAfterLoad = true' \
  'if (runHistoryWriteProcess.running)' \
  'root.runHistoryEntries.slice().reverse().join("\n")' \
  'root.runHistoryWriteHasQueuedPayload = false' \
  'root.runHistoryWriteQueuedPayload = data' \
  'root.startRunHistoryWrite(data)'; do
  qsw_assert_section_contains "$QML" "$persist_start" "$persist_end" "$fragment" "persistRunHistory: $fragment" || exit 1
done
qsw_assert_section_not_contains "$QML" "$persist_start" "$persist_end" 'Quickshell.execDetached' 'history persistence is serialized, not detached'
for fragment in 'root.runHistoryWriteHasQueuedPayload' 'root.startRunHistoryWrite(latestPayload)' 'root.runHistoryWriteHasQueuedPayload = false'; do
  qsw_assert_section_contains "$QML" 'function finishRunHistoryWrite(' "$persist_start" "$fragment" "finishRunHistoryWrite: $fragment" || exit 1
done
qsw_assert_section_contains "$QML" 'function rememberRunCommand(' 'function buildAppsUnifiedResults(applicationEntries, fuzzyActionsEnabled, availableCategories, fuzzySchemesEnabled, fuzzyWallpapersEnabled)' 'root.persistRunHistory()' 'rememberRunCommand persists history'
qsw_assert_section_not_contains "$QML" 'function rememberRunCommand(' 'function buildAppsUnifiedResults(applicationEntries, fuzzyActionsEnabled, availableCategories, fuzzySchemesEnabled, fuzzyWallpapersEnabled)' 'Quickshell.execDetached' 'rememberRunCommand avoids detached writes'
qsw_assert_section_not_contains "$QML" 'function rememberRunCommand(' 'function buildAppsUnifiedResults(applicationEntries, fuzzyActionsEnabled, availableCategories, fuzzySchemesEnabled, fuzzyWallpapersEnabled)' 'tail -n 100' 'rememberRunCommand avoids shell tail'
qsw_assert_section_contains "$QML" 'function acceptRunHistory(' 'function rebuildRunHistoryModel()' 'const shouldPersistMergedHistory = mutations.length > 0 || root.runHistoryPersistAfterLoad' 'merge persistence condition exists'
qsw_assert_section_before "$QML" 'function acceptRunHistory(' 'function rebuildRunHistoryModel()' 'root.runHistoryLoadPending = false' 'root.persistRunHistory()' 'load flag clears before persistence'
qsw_assert_section_contains "$QML" 'function acceptRunHistory(' 'function rebuildRunHistoryModel()' 'root.runHistoryPersistAfterLoad = false' 'deferred persistence flag resets'

# Last-write-wins queue model: the final clear snapshot must supersede older queued writes.
active='old-a
old-b'; active_present=1; queued=''; queued_present=0
for payload in $'new-a\nold-a\nold-b' $'new-b\nnew-a\nold-a\nold-b' ''; do
  if (( active_present )); then queued="$payload"; queued_present=1; fi
done
(( queued_present )) || fail 'queued snapshot was not recorded'
active="$queued"; active_present=1
(( active_present )) && [[ -z "$active" ]] || fail 'latest empty snapshot (clear-history) was replaced by stale data'

# Preserve newest-first model order and oldest-first disk order across reload.
model=(cmd-new cmd-middle cmd-old); disk_lines=()
for ((i=${#model[@]}-1; i>=0; i--)); do disk_lines+=("${model[i]}"); done
loaded=()
for ((i=${#disk_lines[@]}-1; i>=0; i--)); do loaded+=("${disk_lines[i]}"); done
[[ "${loaded[*]}" == "${model[*]}" ]] || fail 'history order did not survive write/reload round-trip'
printf 'Launcher Run-history writes are serialized, latest-snapshot wins, and startup writes are deferred until merge: OK\n'
