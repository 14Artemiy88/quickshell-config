#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
qml="$ROOT/services/SystemMonitor.qml"
fail() { printf 'System Monitor poll generation guard: FAIL: %s\n' "$*" >&2; exit 1; }

[[ "$(grep -c 'property int pollGeneration:' "$qml")" -eq 1 ]] || fail 'missing or duplicate poll generation'
[[ "$(grep -c 'property bool stopPending:' "$qml")" -eq 1 ]] || fail 'missing or duplicate stop-pending guard'
grep -Fq 'proc.requestGeneration === root.pollGeneration && root.enabled' "$qml" \
    || fail 'stale/disabled collector output is not discarded'
grep -Fq 'proc.requestGeneration = root.pollGeneration' "$qml" \
    || fail 'request generation is not captured before process start'
grep -Fq '!root.enabled || proc.running || root.stopPending' "$qml" \
    || fail 'new collection can start before cancelled process closes its stream'
grep -Fq 'root.stopPending = true' "$qml" || fail 'disable does not gate process reuse'
grep -Fq 'root.pollGeneration += 1' "$qml" || fail 'disable does not invalidate old output'
grep -Fq 'if (root.enabled) root.startProcess()' "$qml" \
    || fail 'pending restart is not resumed after old process output closes'

printf 'System Monitor poll generation guard: OK\n'
