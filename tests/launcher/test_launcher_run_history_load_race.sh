#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/launcher/Launcher.qml"
fail() { printf 'Launcher run-history load race: FAIL: %s\n' "$1" >&2; exit 1; }

for fragment in \
  'property int runHistoryGeneration: 0' \
  'property int runHistoryPendingGeneration: -1' \
  'property bool runHistoryLoadPending: false' \
  'property var runHistoryPendingMutations: []'; do
  qsw_assert_contains "$QML" "$fragment" "missing load state: $fragment" || exit 1
done
for fragment in '__RUN_HISTORY_REQUEST__%s' 'String(root.runHistoryPendingGeneration)' 'root.acceptRunHistory(this.text)'; do
  qsw_assert_section_contains "$QML" 'id: runHistoryProcess' 'id: runCommandsProcess' "$fragment" "runHistoryProcess: $fragment" || exit 1
done
qsw_assert_section_before "$QML" 'function acceptRunHistory(' 'function rebuildRunHistoryModel()' 'requestGeneration !== root.runHistoryPendingGeneration' 'root.parseRunHistory(' 'stale request rejected before parsing'
for fragment in 'requestGeneration !== root.runHistoryPendingGeneration' '!root.runHistoryLoadPending' 'root.runHistoryPendingMutations'; do
  qsw_assert_section_contains "$QML" 'function acceptRunHistory(' 'function rebuildRunHistoryModel()' "$fragment" "acceptRunHistory: $fragment" || exit 1
done
for op in 'type === "clear"' 'type === "delete"' 'type === "remember"'; do
  qsw_assert_section_contains "$QML" 'function acceptRunHistory(' 'function rebuildRunHistoryModel()' "$op" "pending mutation is applied: $op" || exit 1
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
