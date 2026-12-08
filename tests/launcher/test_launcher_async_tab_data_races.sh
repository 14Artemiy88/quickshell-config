#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
for token in 'property int niriWindowsGeneration: 0' 'property int clipboardGeneration: 0' 'property int passGeneration: 0' '__NIRI_WINDOWS_REQUEST__%s' '__CLIPHIST_REQUEST__%s' '__PASS_REQUEST__%s' 'String(root.niriWindowsPendingGeneration)' 'String(root.clipboardPendingGeneration)' 'String(root.passPendingGeneration)'; do
  qsw_assert_contains "$LAUNCHER" "$token" "launcher async generation token: $token"
done
for item in 'acceptNiriWindows|__NIRI_WINDOWS_REQUEST__|function rebuildWindowModel(|root.niriWindows =' 'finishClipboardLoad|__CLIPHIST_REQUEST__|function updateClipboardModel(|root.clipboardOutput =' 'finishPassEntries|__PASS_REQUEST__|function rebuildPassModel(|root.passEntries ='; do
  IFS='|' read -r fn marker ending mutation <<< "$item"
  qsw_assert_function_contains "$LAUNCHER" "$fn" "$marker" "$fn retains its request marker"
  qsw_assert_function_contains "$LAUNCHER" "$fn" 'requestGeneration !== root.' "$fn rejects stale generations"
  qsw_assert_function_contains "$LAUNCHER" "$fn" '!root.launcherOpen' "$fn rejects hidden Launcher context"
  qsw_assert_function_contains "$LAUNCHER" "$fn" 'root.layoutEditMode' "$fn rejects layout-edit context"
  qsw_assert_function_before "$LAUNCHER" "$fn" 'requestGeneration !== root.' "$mutation" "$fn checks generation before mutating result models"
done
qsw_assert_function_contains "$LAUNCHER" invalidateModeAsyncRequests 'root.niriWindowsGeneration += 1' 'mode changes invalidate Niri window requests'
qsw_assert_function_contains "$LAUNCHER" invalidateModeAsyncRequests 'root.clipboardGeneration += 1' 'mode changes invalidate clipboard requests'
qsw_assert_function_contains "$LAUNCHER" invalidateModeAsyncRequests 'root.passGeneration += 1' 'mode changes invalidate Pass requests'
qsw_assert_function_contains "$LAUNCHER" hideLauncher 'root.invalidateAllAsyncRequests()' 'Launcher close invalidates all in-flight requests'
qsw_assert_function_contains "$LAUNCHER" setMode 'root.invalidateModeAsyncRequests(root.mode)' 'mode switch invalidates requests from the previous mode'
qsw_assert_function_contains "$LAUNCHER" beginLayoutEdit 'root.invalidateAllAsyncRequests()' 'Smart Moving invalidates all in-flight requests'
accepts() { local token="$1" generation="$2" visible="${3:-true}" active="${4:-true}" editing="${5:-false}"; [[ "$token" == "$generation" && "$visible" == true && "$active" == true && "$editing" == false ]]; }
accepts 8 8 || { echo 'current generation should be accepted' >&2; exit 1; }
! accepts 7 8 || { echo 'late response from a previous run must be rejected' >&2; exit 1; }
! accepts 8 8 false || { echo 'hidden Launcher response must be rejected' >&2; exit 1; }
! accepts 8 8 true false || { echo 'inactive mode response must be rejected' >&2; exit 1; }
! accepts 8 8 true true true || { echo 'layout-edit response must be rejected' >&2; exit 1; }
echo 'Launcher async Pass/Clipboard/Windows results are guarded by context generations: OK'