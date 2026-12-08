#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
FILE="$ROOT/components/mopidy/Mopidy.qml"
fail() { printf 'Mopidy shutdown teardown: FAIL: %s\n' "$*" >&2; exit 1; }

[[ "$(grep -c 'property bool shuttingDown:' "$FILE")" -eq 1 ]] || fail 'shutdown state is missing or duplicated'
grep -Fq 'function stopMopidyProcess(process)' "$FILE" || fail 'shared Process stop helper is missing'
block="$(sed -n '/Component.onDestruction:/,/^    }/p' "$FILE")"
[[ -n "$block" ]] || fail 'Component.onDestruction handler is missing'
grep -Fq 'root.shuttingDown = true' <<< "$block" || fail 'shutdown flag is not set before cancellation'

process_count="$(grep -c '^        id: .*Process$' "$FILE")"
stop_count="$(grep -c 'root.stopMopidyProcess(' <<< "$block")"
[[ "$process_count" -eq 21 ]] || fail "expected 21 owned Mopidy processes, found $process_count"
[[ "$stop_count" -eq "$process_count" ]] || fail "teardown stops $stop_count of $process_count owned processes"
while IFS= read -r process; do
    grep -Fq "root.stopMopidyProcess($process)" <<< "$block" || fail "teardown omits $process"
done < <(sed -n 's/^        id: \(.*Process\)$/\1/p' "$FILE")

for token in \
    'root.resumePollPending = false' \
    'root.queuePollGeneration += 1' \
    'root.queuePositionPollGeneration += 1' \
    'root.statusPollGeneration += 1' \
    'mopidyLaunchCooldownTimer.stop()' \
    'addNoticeTimer.stop()' \
    'mixerPendingRefreshTimer.stop()' \
    'mixerPendingFallbackTimer.stop()'; do
    grep -Fq "$token" <<< "$block" || fail "teardown is missing: $token"
done

# Every Process exit/stream callback is inert after shutdown, and the recurring
# poll timers are explicitly disabled before the component tree is destroyed.
on_exited="$(grep -c 'onExited:' "$FILE")"
[[ "$on_exited" -eq 18 ]] || fail "expected 18 onExited handlers, found $on_exited"
guarded_exited="$(awk '/onExited:/ { if ($0 ~ /root\.shuttingDown/) { count++; next } if (getline > 0 && $0 ~ /root\.shuttingDown/) count++ } END { print count + 0 }' "$FILE")"
[[ "$guarded_exited" -eq "$on_exited" ]] || fail "only $guarded_exited of $on_exited onExited handlers are guarded"
stream_handlers="$(grep -c 'onStreamFinished:' "$FILE")"
stream_guards="$(grep -A 1 'onStreamFinished:' "$FILE" | grep -c 'root.shuttingDown' || true)"
[[ "$stream_handlers" -eq 12 && "$stream_guards" -eq "$stream_handlers" ]] || \
    fail "only $stream_guards of $stream_handlers stdout callbacks are guarded"
[[ "$(grep -c 'running: !root.shuttingDown && Settings.loaded && Settings.mopidy' "$FILE")" -eq 2 ]] || \
    fail 'recurring playback/status timers are not gated during shutdown'

printf 'Mopidy shutdown teardown: all owned processes/timers stopped and completion callbacks gated: PASS\n'
