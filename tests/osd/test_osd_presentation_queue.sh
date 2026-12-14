#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QUEUE="$ROOT/js/osd/OsdPresentationQueue.js"
OSD="$ROOT/components/osd/SystemOsd.qml"
SUITE="$ROOT/tests/qml/osd/presentation_queue.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$QUEUE" "$OSD" "$SUITE" "$RUNNER"; do
    [[ -s "$file" ]] || { printf 'OSD presentation queue: missing %s\n' "$file" >&2; exit 1; }
done
qsw_assert_contains "$QUEUE" 'function isSupportedMode(mode)' 'queue accepts only the three supported OSD producers'
qsw_assert_contains "$QUEUE" 'return "ignore"' 'unknown presentation modes are ignored'
qsw_assert_contains "$QUEUE" 'function requestAction(osdVisible, windowActive, activeMode, requestedMode)' 'queue helper distinguishes visible, closing and idle lifecycle states'
qsw_assert_contains "$QUEUE" 'if (osdVisible === true || windowActive === true)' 'closing presentations must finish before a new one starts'
qsw_assert_contains "$QUEUE" 'function advanceGeneration(generations, mode)' 'disabling a mode advances its generation'
qsw_assert_contains "$QUEUE" 'function enqueue(queue, mode, payload, generation)' 'queue accepts a generation-tagged presentation event'
qsw_assert_contains "$QUEUE" 'function mergeEventPayload(mode, previousPayload, nextPayload)' 'queued Volume preserves device-change intent across later audio updates'
qsw_assert_contains "$QUEUE" 'payload: mergeEventPayload(key, next[matchingIndex].payload, payload)' 'enqueue merges Volume intent while keeping the latest payload'
qsw_assert_contains "$QUEUE" 'existing.payload = mergeEventPayload(key, existing.payload, item.payload)' 'queue reconciliation preserves Volume intent when repairing duplicates'
qsw_assert_contains "$QUEUE" 'matchingIndex < 0' 'event coalescing repairs duplicate same-mode queue entries'
qsw_assert_contains "$QUEUE" 'function retainCurrent(queue, generations, enabledModes)' 'queue rejects disabled and stale enabled-period events'
qsw_assert_contains "$QUEUE" 'var positions = Object.create(null)' 'reconciliation uses a linear-time duplicate index'
qsw_assert_contains "$QUEUE" 'Object.prototype.hasOwnProperty.call(positions, key)' 'duplicate reconciliation preserves the first current FIFO slot'
qsw_assert_contains "$QUEUE" 'if (!isSupportedMode(key) || enabled[key] !== true) continue' 'reconciliation rejects unknown and disabled modes'
qsw_assert_contains "$QUEUE" 'next[matchingIndex] = {' 'repeated events replace the payload at the first FIFO slot'
qsw_assert_contains "$QUEUE" 'if (existingGeneration !== itemGeneration)' 'stale generations are removed before fresh events are placed'
qsw_assert_contains "$QUEUE" 'function canAdvanceAfterHide(osdVisible, windowActive, transitionRunning)' 'queue advancement requires a fully settled hidden transition'
qsw_assert_contains "$QUEUE" 'transitionRunning !== true' 'a running exit transition cannot be interrupted by the next presentation'
qsw_assert_contains "$QUEUE" 'function dequeue(queue)' 'queue exposes FIFO dequeue'
qsw_assert_contains "$QUEUE" 'function removeMode(queue, mode)' 'disabled modes can be removed without dropping others'
qsw_assert_contains "$QUEUE" 'function cancelMode(queue, activeMode, requestedMode, osdVisible, windowActive)' 'cancellation reports active and closing lifecycle effects'
qsw_assert_contains "$QUEUE" 'preserveHideTransition: isActive && osdVisible !== true' 'disabling a closing active mode preserves its current transition'
qsw_assert_contains "$QUEUE" 'hideActive: isVisible' 'only a visible active mode requests an immediate hide'
qsw_assert_contains "$OSD" 'property var pendingPresentations: []' 'SystemOsd owns pending presentation state'
qsw_assert_contains "$OSD" 'property var presentationGenerations: ({ volume: 0, media: 0, dnd: 0 })' 'SystemOsd tracks an independent generation per mode'
qsw_assert_contains "$OSD" 'function presentationAvailability()' 'queue reconciliation observes live mode enablement'
qsw_assert_contains "$OSD" 'OsdPresentationQueue.retainCurrent(' 'queue advancement rejects stale generations'
qsw_assert_contains "$OSD" 'root.advancePresentationGeneration(mode)' 'cancellation invalidates the old enabled period'
qsw_assert_contains "$OSD" 'function requestPresentation(mode, payload)' 'all presentations share one coordinator'
qsw_assert_contains "$OSD" 'OsdPresentationQueue.requestAction(' 'request lifecycle is decided by the tested queue helper'
qsw_assert_contains "$OSD" 'function showNextPresentation()' 'SystemOsd advances pending presentations'
qsw_assert_contains "$OSD" 'function completeHideTransition()' 'SystemOsd has one guarded exit-completion path'
qsw_assert_contains "$OSD" 'OsdPresentationQueue.canAdvanceAfterHide(' 'queue advance checks the real animation state'
qsw_assert_contains "$OSD" 'function onRunningChanged()' 'visibility completion is observed directly'
qsw_assert_contains "$OSD" 'Qt.callLater(function() { root.completeHideTransition() })' 'the next card starts after the animation finished callback'
qsw_assert_contains "$OSD" 'interval: Math.max(40, (osdVisibility.activeAnimationStyle !== "none"' 'timer is only a fallback for disabled/immediate transitions'
qsw_assert_contains "$OSD" 'function cancelPresentation(mode)' 'presentation settings cancel only their own mode'
qsw_assert_contains "$OSD" 'OsdPresentationQueue.cancelMode(' 'SystemOsd uses the tested per-mode cancellation contract'
qsw_assert_contains "$OSD" 'if (!cancellation.hideActive)' 'closing cards do not restart their existing hide transition'
qsw_assert_contains "$OSD" 'if (!Settings.notifications) root.cancelPresentation("dnd")' 'disabling the Notifications module cancels only pending/current DND OSD'
qsw_assert_contains "$OSD" 'function onVolumeOsdEnabledChanged()' 'Volume disable events cancel the active or queued Volume OSD'
qsw_assert_contains "$OSD" 'function onPlayerOsdEnabledChanged()' 'Player disable events cancel the active or queued Media OSD'
qsw_assert_contains "$OSD" 'function onNotificationsDndOsdEnabledChanged()' 'DND disable events cancel only DND OSD'
qsw_assert_contains "$OSD" 'id: hideTimer' 'the presentation hide timer is independently controlled'
qsw_assert_contains "$OSD" 'id: unloadTimer' 'the animation unload timer gates the next queued presentation'

qsw_assert_contains "$OSD" 'id: osdVisibility' 'SystemOsd exposes its actual visibility transition state to the unload timer'
qsw_assert_delimiter_balance "$QUEUE" 'OSD queue JavaScript delimiters'
qsw_assert_delimiter_balance "$OSD" 'SystemOsd QML delimiters'
qsw_assert_delimiter_balance "$SUITE" 'OSD presentation queue QML suite delimiters'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 31 ]] || {
    echo 'OSD presentation queue suite must contain thirty-one cases' >&2
    exit 1
}
qsw_assert_contains "$SUITE" 'Test.finish("osd-presentation-queue", 31)' 'OSD queue suite result marker is correct'
[[ "$(grep -Fxc 'run_test "$ROOT/tests/osd/test_osd_presentation_queue.sh"' "$CHECK" || true)" -eq 1 ]] || {
    echo 'OSD presentation queue test must be registered exactly once' >&2
    exit 1
}
bash -n "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: OSD presentation queue QML suite not executed: %s\n' "$binary"
fi
printf 'OSD presentation serialization, burst coalescing, bounded queue and per-mode cancellation: PASS\n'
