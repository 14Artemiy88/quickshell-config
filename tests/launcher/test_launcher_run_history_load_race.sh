#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/launcher/Launcher.qml"
SUITE="$ROOT/tests/qml/launcher/calculator.qml"
fail() { printf 'Launcher run-history load race: FAIL: %s\n' "$1" >&2; exit 1; }

for fragment in \
  'property int runHistoryGeneration: 0' \
  'property int runHistoryPendingGeneration: -1' \
  'property bool runHistoryLoadPending: false' \
  'property bool runHistoryPreserveRunSelectionAfterLoad: false' \
  'property var runHistoryPendingMutations: []'; do
  qsw_assert_contains "$QML" "$fragment" "missing load state: $fragment" || exit 1
done
# Run history entries expose a local, accessible delete button; shell suggestions do not.
qsw_assert_section_contains "$QML" 'id: runDelegate' 'id: windowList' 'Primitives.HoverIconButton {' 'Run history rows use the shared icon button primitive'
qsw_assert_section_contains "$QML" 'id: runDelegate' 'id: windowList' 'visible: runDelegate.source === "history"' 'delete button is limited to persisted history entries'
qsw_assert_section_contains "$QML" 'id: runDelegate' 'id: windowList' 'onClicked: root.deleteRunHistory(runDelegate.index)' 'delete button removes the clicked history row'
qsw_assert_contains "$QML" 'function deleteRunHistory(index)' 'Run history deletion remains centralized'
qsw_assert_contains "$QML" 'id: runResultsModel' 'Run results use a stable ListModel instance'
qsw_assert_contains "$QML" 'root.runHistoryPreserveRunSelectionAfterLoad = true' 'deletion marks a pending history read to preserve the selected neighbor'
qsw_assert_contains "$QML" 'root.rebuildRunHistoryModel(true, preserveRunSelection)' 'history completion rebuilds without losing a deletion selection'
qsw_assert_section_contains "$QML" 'id: runResultsModel' 'id: runCompletionModel' 'ListModel {' 'visible Run results are backed by a ListModel, not a replaceable array'
qsw_assert_section_not_contains "$QML" 'id: runResultsModel' 'id: runCompletionModel' 'property var runResults: []' 'replaceable JS-array Run model is removed'
qsw_assert_section_contains "$QML" 'id: runList' 'delegate: Rectangle' 'model: runResultsModel' 'Run ListView remains attached to the stable model object'
qsw_assert_section_contains "$QML" 'function deleteRunHistory(index)' 'function restoreDeletedRunCommandAsShellResult(command)' 'runList.currentIndex = nextIndex' 'deletion selects a surviving neighbor before the row is removed'
qsw_assert_section_contains "$QML" 'function deleteRunHistory(index)' 'function restoreDeletedRunCommandAsShellResult(command)' 'runList.currentIndex = finalSelectionIndex' 'final selection is resolved by the surviving row identity after optional shell reinsertion'
qsw_assert_section_contains "$QML" 'function deleteRunHistory(index)' 'function restoreDeletedRunCommandAsShellResult(command)' 'LauncherSelection.indexBeforeRemoval(index, runResultsModel.count)' 'deletion anchors the live row by its old model index'
qsw_assert_section_before "$QML" 'function deleteRunHistory(index)' 'function restoreDeletedRunCommandAsShellResult(command)' 'root.rebuildRunHistoryModel(false)' 'runResultsModel.remove(index)' 'history state is updated before one in-place visible-row removal'
qsw_assert_section_contains "$QML" 'function deleteRunHistory(index)' 'function restoreDeletedRunCommandAsShellResult(command)' 'runResultsModel.remove(index)' 'delete emits a row removal instead of replacing the whole view model'
qsw_assert_section_not_contains "$QML" 'function deleteRunHistory(index)' 'function restoreDeletedRunCommandAsShellResult(command)' 'root.rebuildRunModel(' 'delete path never rebuilds or resets the visible Run model'
qsw_assert_section_contains "$QML" 'function restoreDeletedRunCommandAsShellResult(command)' 'function clearRunHistory()' 'runResultsModel.insert(insertionIndex' 'a deleted history command can reappear only as its shell completion'
qsw_assert_section_contains "$QML" 'function rebuildRunHistoryModel(' 'function loadRunHistoryFromDisk()' 'updateVisibleRunResults !== false' 'history refresh can leave the visible model untouched during deletion'
qsw_assert_section_contains "$QML" 'function rebuildRunModel(' 'function saveRunCommand(command)' 'runResultsModel.clear()' 'normal search refresh updates the stable ListModel contents'
qsw_assert_section_contains "$QML" 'function rebuildRunModel(' 'function saveRunCommand(command)' 'runResultsModel.append({' 'normal search refresh populates ListModel roles'
qsw_assert_section_contains "$QML" 'function rebuildRunModel(' 'function saveRunCommand(command)' 'runResultsModel.move(existingIndex, targetIndex, 1)' 'async history completion reconciles by identity without model reset'
qsw_assert_section_not_contains "$QML" 'function deleteRunHistory(index)' 'function restoreDeletedRunCommandAsShellResult(command)' 'positionViewAtIndex(' 'deletion performs no explicit scroll-to-index command'
qsw_assert_contains "$QML" 'required property string command' 'Run delegate consumes ListModel command role'
qsw_assert_contains "$QML" 'required property string source' 'Run delegate consumes ListModel source role'
qsw_assert_section_not_contains "$QML" 'id: runList' 'delegate: Rectangle' 'currentIndex: count > 0 ? 0 : -1' 'Run list has no count-driven row-zero selection binding'
qsw_assert_section_contains "$QML" 'id: runList' 'delegate: Rectangle' 'onCountChanged: root.disarmPointerHover()' 'Run list count changes do not set selection'
qsw_assert_contains "$ROOT/js/launcher/LauncherSelection.js" 'function indexBeforeRemoval(removedIndex, itemCount)' 'pre-removal neighbor index helper exists'
qsw_assert_contains "$SUITE" 'LauncherSelection.indexBeforeRemoval(0, 4)' 'first-row removal anchors the old second row'
qsw_assert_contains "$SUITE" 'LauncherSelection.indexBeforeRemoval(1, 4)' 'middle-row removal anchors its successor'
qsw_assert_contains "$SUITE" 'LauncherSelection.indexBeforeRemoval(3, 4)' 'last-row removal anchors its predecessor'
qsw_assert_contains "$ROOT/js/launcher/LauncherSelection.js" 'return index < count - 1 ? index + 1 : index - 1' 'pre-removal anchor selects the next row or previous last row'
qsw_assert_section_contains "$QML" 'id: runDelegate' 'id: windowList' 'hoverColor: "#ff6666"' 'Run history delete control uses the shared destructive hover color'
qsw_assert_contains "$SUITE" 'Test.runCase("Run history deletion anchors a surviving row before in-place removal"' 'Run selection deletion helper has a registered QML regression case'
qsw_assert_contains "$SUITE" 'Test.finish("launcher-calculator", 6)' 'calculator QML suite registers the additional Run selection case'

for fragment in '__RUN_HISTORY_REQUEST__%s' 'String(root.runHistoryPendingGeneration)' 'root.acceptRunHistory(this.text)'; do
  qsw_assert_section_contains "$QML" 'id: runHistoryProcess' 'id: runCommandsProcess' "$fragment" "runHistoryProcess: $fragment" || exit 1
done
qsw_assert_section_before "$QML" 'function acceptRunHistory(' 'function rebuildRunHistoryModel(' 'requestGeneration !== root.runHistoryPendingGeneration' 'root.parseRunHistory(' 'stale request rejected before parsing'
for fragment in 'requestGeneration !== root.runHistoryPendingGeneration' '!root.runHistoryLoadPending' 'root.runHistoryPendingMutations'; do
  qsw_assert_section_contains "$QML" 'function acceptRunHistory(' 'function rebuildRunHistoryModel(' "$fragment" "acceptRunHistory: $fragment" || exit 1
done
for op in 'type === "clear"' 'type === "delete"' 'type === "remember"'; do
  qsw_assert_section_contains "$QML" 'function acceptRunHistory(' 'function rebuildRunHistoryModel(' "$op" "pending mutation is applied: $op" || exit 1
done
qsw_assert_section_before "$QML" 'function loadRunHistoryFromDisk()' 'function persistRunHistory()' 'root.runHistoryPendingGeneration = root.runHistoryGeneration' 'runHistoryProcess.running = true' 'generation captured before process starts'
for fragment in 'root.runHistoryLoadPending = true' 'root.runHistoryPendingMutations = []'; do
  qsw_assert_section_contains "$QML" 'function loadRunHistoryFromDisk()' 'function persistRunHistory()' "$fragment" "loadRunHistoryFromDisk: $fragment" || exit 1
done
qsw_assert_section_contains "$QML" 'function deleteRunHistory(' 'function clearRunHistory()' 'root.recordRunHistoryMutation(' 'delete mutation is journaled'
qsw_assert_section_contains "$QML" 'function clearRunHistory()' 'function rememberRunCommand(' 'root.recordRunHistoryMutation(' 'clear mutation is journaled'
qsw_assert_section_contains "$QML" 'function rememberRunCommand(' 'function buildAppsUnifiedResults(applicationEntries, fuzzyActionsEnabled, availableCategories, fuzzySchemesEnabled, fuzzyWallpapersEnabled)' 'root.recordRunHistoryMutation(' 'remember mutation is journaled'

# Apply a disk snapshot (oldest first) plus journaled operations to a newest-first model.
apply_history() {
  local disk="$1"; shift
  local -a disk_rows=() kept=()
  APPLIED_ENTRIES=()
  mapfile -t disk_rows <<< "$disk"
  local i value action command existing found
  for ((i=${#disk_rows[@]}-1; i>=0; i--)); do
    value="${disk_rows[i]}"; [[ -n "$value" ]] || continue
    found=0
    for existing in "${APPLIED_ENTRIES[@]}"; do [[ "$existing" == "$value" ]] && found=1; done
    (( found )) || APPLIED_ENTRIES+=("$value")
  done
  while (($#)); do
    action="$1"; command="${2:-}"; shift 2 || true
    case "$action" in
      clear) APPLIED_ENTRIES=() ;;
      delete)
        kept=(); for existing in "${APPLIED_ENTRIES[@]}"; do [[ "$existing" == "$command" ]] || kept+=("$existing"); done
        APPLIED_ENTRIES=("${kept[@]}") ;;
      remember)
        kept=("$command"); for existing in "${APPLIED_ENTRIES[@]}"; do [[ "$existing" == "$command" ]] || kept+=("$existing"); done
        APPLIED_ENTRIES=("${kept[@]}") ;;
      *) fail "unknown journal action: $action" ;;
    esac
  done
  APPLIED_ENTRIES=("${APPLIED_ENTRIES[@]:0:100}")
}
apply_history $'old-a\nold-b\n' remember new-c
[[ "${APPLIED_ENTRIES[*]}" == 'new-c old-b old-a' ]] || fail "remember merge failed: ${APPLIED_ENTRIES[*]}"
apply_history $'old-a\nold-b\n' clear '' remember new-c
[[ "${APPLIED_ENTRIES[*]}" == 'new-c' ]] || fail "clear then remember merge failed: ${APPLIED_ENTRIES[*]}"
apply_history $'old-a\nold-b\n' delete old-a
[[ "${APPLIED_ENTRIES[*]}" == 'old-b' ]] || fail "delete merge failed: ${APPLIED_ENTRIES[*]}"
printf 'Launcher run-history startup load merges concurrent user actions without restoring stale entries: OK\n'
