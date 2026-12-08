#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
qml="$ROOT/components/Player.qml"
fail() { printf 'Player poll generation guard: FAIL: %s\n' "$*" >&2; exit 1; }

for generation in playerPollGeneration dashboardPollGeneration; do
    [[ "$(grep -c "property int $generation:" "$qml")" -eq 1 ]] || fail "missing or duplicate $generation"
done
for pending in playerPollStopPending dashboardPollStopPending; do
    [[ "$(grep -c "property bool $pending:" "$qml")" -eq 1 ]] || fail "missing or duplicate $pending"
    grep -Fq "root.$pending" "$qml" || fail "$pending is not used to gate process reuse"
done

for process in proc dashboardPlayersProc; do
    [[ "$(grep -c "id: $process" "$qml")" -eq 1 ]] || fail "$process missing or duplicated"
    grep -Fq "$process.requestGeneration === root." "$qml" || fail "$process does not reject stale output"
    grep -Fq "$process.requestGeneration = root." "$qml" || fail "$process does not capture the activation generation"
done

scheduler="$(sed -n '/function schedulePlayerPolls()/,/readonly property var dashboardPlayer:/p' "$qml")"
grep -Fq 'root.playerPollStopPending || root.dashboardPollStopPending' <<< "$scheduler" \
    || fail 'shared scheduler can restart during process cancellation'
[[ "$(grep -c 'proc.requestGeneration = root.playerPollGeneration' <<< "$scheduler")" -ge 2 ]] \
    || fail 'primary process generation is not captured in both scheduler paths'
[[ "$(grep -c 'dashboardPlayersProc.requestGeneration = root.dashboardPollGeneration' <<< "$scheduler")" -ge 2 ]] \
    || fail 'Dashboard process generation is not captured in both scheduler paths'

hide_block="$(sed -n '/onDashboardMediaActiveChanged:/,/Connections {/p' "$qml")"
grep -Fq 'root.dashboardPollGeneration += 1' <<< "$hide_block" || fail 'hiding Dashboard Media does not invalidate its request'
grep -Fq 'root.dashboardPollStopPending = true' <<< "$hide_block" || fail 'hiding Dashboard Media does not wait for process exit'

disable_block="$(sed -n '/function onPlayerChanged()/,/function onLoadedChanged()/p' "$qml")"
for generation in playerPollGeneration dashboardPollGeneration; do
    grep -Fq "root.$generation += 1" <<< "$disable_block" || fail "$generation is not invalidated when Player is disabled"
done
for pending in playerPollStopPending dashboardPollStopPending; do
    grep -Fq "root.$pending = true" <<< "$disable_block" || fail "$pending is not set during Player shutdown"
done

printf 'Player poll generation guard: OK\n'
