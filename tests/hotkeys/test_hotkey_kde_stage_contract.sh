#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"; BACKEND="$ROOT/scripts/kde_global_hotkeys.sh"; SIGNAL_PARSER="$ROOT/js/hotkeys/KdeSignalParser.js"; STATUS_PARSER="$ROOT/js/hotkeys/KdeStatusParser.js"; CHECK="$ROOT/CHECK.sh"
teardown_end=$'\n    Shortcut {'
qsw_assert_section_contains "$MANAGER" 'Component.onDestruction:' '    Shortcut {' 'kdeSignalMonitorStopping = true' 'Teardown marks signal monitor stopping'
timers=(kdeRecoveryTimer kdeSyncTimeout kdeSignalMonitorSyncQueueTimer kdeSignalMonitorRecoveryTimer kdeSignalMonitorStartupTimer kdeSignalMonitorHealthyTimer kdeSignalLegacySuppressionTimer)
for timer in "${timers[@]}"; do
    qsw_assert_contains "$MANAGER" "id: $timer" "$timer has a QML Timer owner"
    qsw_assert_section_contains "$MANAGER" 'Component.onDestruction:' '    Shortcut {' "$timer.stop()" "$timer is stopped during teardown"
    qsw_assert_not_contains "$MANAGER" "root.$timer" "$timer is referenced as a local QML id"
done
for process in kdeSyncProcess kdeSignalMonitor; do
    qsw_assert_contains "$MANAGER" "id: $process" "$process is owned by manager"
    qsw_assert_section_contains "$MANAGER" 'Component.onDestruction:' '    Shortcut {' "if ($process.running)" "$process is conditionally stopped on teardown"
    qsw_assert_section_contains "$MANAGER" 'Component.onDestruction:' '    Shortcut {' "$process.running = false" "$process is stopped on teardown"
done
qsw_assert_not_contains "$MANAGER" 'Qt.callLater(' 'Deferred work has explicit cancellable ownership'
qsw_assert_before "$MANAGER" 'function handleKdeSyncTimeout()' 'function deferKdeGlobalBindingsSync(' 'Timeout handler precedes deferral'
qsw_assert_before "$MANAGER" 'function deferKdeGlobalBindingsSync(' 'function setKdeBackendFailure(' 'Deferral precedes failure handler'
qsw_assert_section_before "$MANAGER" 'function handleKdeSyncTimeout()' 'function deferKdeGlobalBindingsSync(' 'kdeSyncRequestId += 1' 'kdeSyncProcess.running = false' 'Timeout invalidates generation before terminating process'
qsw_assert_section_before "$MANAGER" 'function deferKdeGlobalBindingsSync(' 'function setKdeBackendFailure(' 'kdeSyncRequestId += 1' 'kdeSyncProcess.running = false' 'Deferral invalidates generation before terminating process'
qsw_assert_contains "$MANAGER" 'parsed.requestId !== String(kdeSyncRequestId) || !parsed.hasProtocolOutput' 'Late/unrelated helper output is rejected'
qsw_assert_contains "$BACKEND" 'flock -x 9' 'Backend operations are serialized'
qsw_assert_contains "$BACKEND" 'active_token" != "$instance_token"' 'Stale owner suspension is rejected'
qsw_assert_contains "$BACKEND" '"$BUSCTL_BIN" --timeout=2 --user call' 'Individual D-Bus calls are bounded'
qsw_assert_contains "$BACKEND" 'mv -f "$owner_tmp" "$owner_file"' 'Owner token update is atomic'
qsw_assert_contains "$SIGNAL_PARSER" 'sender === "org.freedesktop.DBus"' 'Signal parser validates D-Bus daemon sender'
qsw_assert_contains "$SIGNAL_PARSER" 'member === "NameOwnerChanged"' 'Signal parser validates owner-change member'
qsw_assert_contains "$SIGNAL_PARSER" 'path !== "/component/" + expectedComponent' 'Signal parser validates exact component path'
qsw_assert_contains "$SIGNAL_PARSER" 'iface !== "org.kde.kglobalaccel.Component"' 'Signal parser validates component interface'
qsw_assert_contains "$STATUS_PARSER" 'targetSet[String(targets[targetIndex] || "")] = true' 'Status parser scopes results to requested action IDs'
qsw_assert_contains "$STATUS_PARSER" 'retryableActionIds' 'Retry scope is represented per action'
# Every categorized test file appears exactly once in CHECK.
mapfile -t registered < <(grep -oE 'tests/[A-Za-z0-9_./-]+\.sh' "$CHECK" | sed 's#^tests/##')
mapfile -t test_files < <(find "$ROOT/tests" -type f -name 'test_*.sh' -printf '%P\n' | sort)
registered_sorted="$(printf '%s\n' "${registered[@]}" | sort)"
files_sorted="$(printf '%s\n' "${test_files[@]}" | sort)"
[[ "$(printf '%s\n' "${registered[@]}" | sort -u | wc -l)" -eq "${#registered[@]}" ]] || { echo 'CHECK.sh contains duplicate test registrations' >&2; exit 1; }
[[ "$registered_sorted" == "$files_sorted" ]] || { echo 'CHECK.sh must register every categorized test exactly once' >&2; diff -u <(printf '%s\n' "$files_sorted") <(printf '%s\n' "$registered_sorted") >&2 || true; exit 1; }
[[ "$(grep -Fc 'tests/hotkeys/test_hotkey_kde_stage_contract.sh' "$CHECK")" -eq 1 ]]
echo "KDE hotkey stage contract: PASS (${#test_files[@]} tests registered exactly once)"
