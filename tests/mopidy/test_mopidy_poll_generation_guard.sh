#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
qml="$ROOT/components/mopidy/Mopidy.qml"
fail() { echo "Mopidy poll generation guard: FAIL: $*" >&2; exit 1; }

for generation in queuePollGeneration statusPollGeneration; do
    [[ "$(grep -c "property int $generation:" "$qml")" -eq 1 ]] || fail "missing or duplicate $generation"
    [[ "$(grep -c "root\.$generation += 1" "$qml")" -ge 2 ]] || fail "$generation is not advanced on request and invalidation"
done
for process in queueProcess mopidyStatusProcess; do
    [[ "$(grep -c "id: $process" "$qml")" -eq 1 ]] || fail "$process missing or duplicated"
    [[ "$(grep -c "$process.requestGeneration !== root\." "$qml")" -eq 1 ]] || fail "$process does not reject stale response generations"
done
if grep -qE 'queuePositionProcess|queuePositionPollGeneration' "$qml"; then
    fail 'legacy independent position poller remains'
fi
grep -Fq 'queueProcess.requestGeneration = root.queuePollGeneration' "$qml" || fail 'queue generation not captured'
grep -Fq 'mopidyStatusProcess.requestGeneration = root.statusPollGeneration' "$qml" || fail 'combined status generation not captured'
grep -Fq 'root.applyPlaybackPositionSnapshot(position)' "$qml" || fail 'combined status does not apply the position snapshot'
# Every poll stores its generation before starting, and module disable invalidates
# both poll generations before terminating the in-flight processes.
disable_block="$(sed -n '/function onMopidyChanged()/,/function onLoadedChanged()/p' "$qml")"
for generation in queuePollGeneration statusPollGeneration; do
    grep -Fq "root.$generation += 1" <<< "$disable_block" || fail "$generation is not invalidated on module disable"
done
printf 'Mopidy poll generation guard: OK
'
