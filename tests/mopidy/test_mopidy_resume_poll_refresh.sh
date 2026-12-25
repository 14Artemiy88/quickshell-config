#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
qml="$ROOT/components/mopidy/Mopidy.qml"
fail() { echo "Mopidy resume poll refresh: FAIL: $*" >&2; exit 1; }

# Only a real system-suspend transition should trigger the wake refresh.
grep -Fq 'property bool applicationWasSuspended: Qt.application.state === Qt.ApplicationSuspended' "$qml" \
    || fail 'initial suspended state is not tracked'
state_block="$(sed -n '/target: Qt.application/,/target: Config/p' "$qml")"
grep -Fq 'Qt.application.state === Qt.ApplicationSuspended' <<< "$state_block" \
    || fail 'suspend transition is not detected'
grep -Fq 'Qt.application.state !== Qt.ApplicationActive || !root.applicationWasSuspended' <<< "$state_block" \
    || fail 'wake refresh is not restricted to suspended-to-active transition'
grep -Fq 'root.refreshAfterSystemResume()' <<< "$state_block" \
    || fail 'wake transition does not refresh Mopidy'

refresh_block="$(sed -n '/function refreshAfterSystemResume()/,/function markMixerCommandPending()/p' "$qml")"
for generation in queuePollGeneration statusPollGeneration; do
    grep -Fq "root.$generation += 1" <<< "$refresh_block" || fail "$generation is not invalidated on resume"
done
grep -Fq 'root.resumePollPending = true' <<< "$refresh_block" || fail 'resume refresh is not queued'
grep -Fq 'if (!root.resumePollPending || !Settings.mopidy' <<< "$refresh_block" \
    || fail 'pending refresh is not gated by module state'
grep -Fq 'if (queueProcess.running || mopidyStatusProcess.running)' <<< "$refresh_block" \
    || fail 'resume refresh does not wait for existing poll processes'
grep -Fq 'root.resumePollPending = false' <<< "$refresh_block" || fail 'resume refresh is not consumed once'
grep -Fq 'root.lastResumeRefreshAt' <<< "$refresh_block" || fail 'duplicate wake notifications are not coalesced'
for signature in 'function refreshQueue()' 'function refreshMopidyStatus()'; do
    function_block="$(sed -n "/$signature/,/^    }/p" "$qml")"
    grep -Fq 'root.resumePollPending' <<< "$function_block" \
        || fail "$signature does not coalesce regular timer ticks with resume refresh"
done
[[ "$(grep -Fc 'onExited: { if (!root.shuttingDown) root.maybeRunResumePolls() }' "$qml")" -eq 1 ]] \
    || fail 'the Mopidy status poll must retain its shutdown-safe resume callback'
queue_exit_block="$(sed -n '/id: queueProcess/,/id: queueReorderProcess/p' "$qml")"
grep -Fq 'root.maybeRunResumePolls()' <<< "$queue_exit_block" \
    || fail 'the queue poll no longer unblocks a pending wake refresh'
grep -Fq 'if (root.queueRefreshPending && !root.externalDropBusy' <<< "$queue_exit_block" \
    || fail 'the queue poll does not drain deferred refreshes after an external drop'


disable_block="$(sed -n '/function onMopidyChanged()/,/function onLoadedChanged()/p' "$qml")"
grep -Fq 'root.resumePollPending = false' <<< "$disable_block" \
    || fail 'disabling Mopidy leaves a wake refresh pending'
grep -Fq 'root.lastPlaybackPollTickAt = Date.now()' <<< "$disable_block" \
    || fail 'enabling Mopidy does not reset the wake-gap baseline'
grep -Fq 'var elapsed = now - root.lastPlaybackPollTickAt' "$qml" \
    || fail 'desktop sleep gap is not detected when Qt emits no suspended state'
grep -Fq 'if (elapsed > 5000)' "$qml" || fail 'short timer jitter triggers a false wake refresh'
grep -Fq -- '--max-time 2' "$ROOT/scripts/mopidy/tracklist.sh" \
    || fail 'queue RPC is not bounded while awaiting stale requests'
grep -Fq -- '--max-time 3' "$ROOT/scripts/mopidy/status.sh" \
    || fail 'status RPC is not bounded while awaiting stale requests'
printf 'Mopidy resume poll refresh: OK\n'
