#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
OSD="$ROOT/components/osd/SystemOsd.qml"
HELPER="$ROOT/js/osd/AudioOsdEvents.js"
SETTINGS="$ROOT/components/settings/sections/SettingsOsdSection.qml"
SUITE="$ROOT/tests/qml/osd/pipewire_device_switch.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$OSD" "$HELPER" "$SETTINGS" "$SUITE" "$RUNNER" "$CHECK"; do
    [[ -s "$file" ]] || { printf 'OSD PipeWire integration: missing %s\n' "$file" >&2; exit 1; }
done

for token in \
    'import Quickshell.Services.Pipewire' \
    'property var sink: root.presentationMode === "volume" ? Pipewire.defaultAudioSink : null' \
    'function onDefaultAudioSinkChanged()' \
    'function onReadyChanged()' \
    'PipeWire may briefly clear defaultAudioSink while changing output' \
    'objects: root.presentationMode === "volume" && Pipewire.ready && root.sink ? [root.sink] : []' \
    'Preserve trackedSinkId across PipeWire' \
    'AudioOsdEvents.resolveSinkUpdate({' \
    'AudioOsdEvents.volumePresentationPayload(' \
    'if (update.deviceChanged)' \
    'root.showVolumeOsd(true)' \
    'root.audioOutputName = update.deviceName' \
    'outputDeviceChanged: root.windowActive && root.volumeOutputChanged' \
    'root.volumeOutputPresentationName' \
    'root.volumeOutputChanged = false' \
    'visible: root.volumeOutputChanged' \
    'root.showVolumeOsd(false)'; do
    qsw_assert_contains "$OSD" "$token" "SystemOsd PipeWire event contract: $token"
done

qsw_assert_not_contains "$OSD" 'function onAudioChanged()' 'PwNode Connections must not subscribe to the nonexistent audioChanged signal'
qsw_assert_not_contains "$OSD" 'function onVolumeChanged()' 'PwNodeAudio Connections must use its volumesChanged notify signal'
qsw_assert_contains "$OSD" 'target: root.presentationMode === "volume" && root.sink ? root.sink.audio : null' 'volume and mute signals are observed on the nested audio object'

for token in \
    'function markAudioSnapshotStale()' \
    'function requestAudioResync()' \
    'function scheduleAudioSync()' \
    'property bool audioSyncScheduled: false' \
    'property int audioSyncGeneration: 0' \
    'property int pipewireServiceGeneration: 0' \
    'var serviceGeneration = root.pipewireServiceGeneration' \
    'AudioOsdEvents.isCurrentPipewireServiceGeneration(serviceGeneration, root.pipewireServiceGeneration)' \
    'root.pipewireServiceGeneration = AudioOsdEvents.nextPipewireServiceGeneration(root.pipewireServiceGeneration)' \
    'root.audioSyncGeneration += 1' \
    'var generation = root.audioSyncGeneration' \
    'if (generation !== root.audioSyncGeneration)' \
    'property string trackedSinkIdentity' 'property string trackedSinkProfile' 'deviceProfile: root.trackedSinkProfile' 'root.trackedSinkProfile = update.deviceProfile' \
    'if (!Pipewire.ready) {' \
    'if (!root.sink || root.sink.ready !== true || root.sink.isSink === false || !root.sink.audio)' \
    'root.markAudioSnapshotStale()' \
    'Qt.ApplicationSuspended' \
    'Qt.ApplicationActive' \
    'id: audioHealthTimer' \
    'interval: 1000' 'repeat: true' 'root.lastAudioHealthTickAt = now' \
    'AudioOsdEvents.shouldResyncAfterTickGap(elapsed, 5000)' 'AudioOsdEvents.shouldRequestAudioResync(root.lastAudioResyncAt, now, 2500)'; do
    qsw_assert_contains "$OSD" "$token" "SystemOsd reconnect/wake contract: $token"
done

for token in 'function normalizedSinkId(value)' 'function normalizedVolume(value)' 'var audioStateValid = audio !== null && nextVolume !== null && typeof audio.muted === "boolean"' 'return null' 'function sinkChanged(previousId, nextId)' 'function normalizedDeviceText(value)' 'function deviceLabel(sink)' 'function deviceProfile(sink)' 'function normalizedBluetoothAddress(value)' 'function bluetoothNodeAddress(value)' 'function bluetoothAddressMetadata(sink)' 'function normalizedNodeDiscriminator(value)' 'function deviceIdentity(sink)' 'function identityParts(identity)' 'function sameIdentityNode(left, right)' 'function mergeDeviceIdentity(previousIdentity, nextIdentity, deviceChanged)' 'device.sysfs.path' 'device.bus-id' 'api.alsa.card.id' 'api.bluez5.path' 'object.path' 'bluez5.address' 'function sinkIdentityChanged(previousId, nextId, previousIdentity, nextIdentity, previousName, nextName)' 'function audioStateChanged(previousVolume, previousMuted, nextVolume, nextMuted)' 'function invalidateSinkSnapshot(previousState)' 'function shouldResyncAfterTickGap(elapsedMs, thresholdMs)' 'return elapsed < 0 || elapsed > threshold' 'function shouldRequestAudioResync(lastResyncAt, now, cooldownMs)' 'current - previous >= cooldown' 'function nextPipewireServiceGeneration(currentGeneration)' 'function isCurrentPipewireServiceGeneration(callbackGeneration, currentGeneration)' 'return next > 2147483646 ? 1 : next' 'function resolveSinkUpdate(previousState, sink)' 'profileMetadataIncomplete' 'identityMetadataConflict' 'bluetoothAddressMetadata(sink)' 'sink.ready !== true' 'sink.isSink === false' 'return "Выходное устройство"'; do
    qsw_assert_contains "$HELPER" "$token" "Audio OSD helper contract: $token"
done

qsw_assert_code_not_contains "$HELPER" '"device.id"' 'PipeWire runtime device IDs are excluded from stable device identity'
for token in \
    'function onReadyChanged() {' \
    'function onDefaultAudioSinkChanged() {' \
    'function onVolumesChanged() { root.scheduleAudioSync() }' \
    'function onMutedChanged() { root.scheduleAudioSync() }' \
    'root.scheduleAudioSync()'; do
    qsw_assert_contains "$OSD" "$token" "PipeWire event coalescing contract: $token"
done
qsw_assert_code_not_contains "$OSD" 'Qt.callLater(root.syncAudioState)' 'PipeWire callbacks must not queue uncoalesced snapshot reads'
awk '
    /function markAudioSnapshotStale\(\)/ { in_stale = 1 }
    in_stale && /root.audioSyncGeneration \+= 1/ { generation = NR }
    in_stale && /root.audioSyncScheduled = false/ { stale_unlock = NR; in_stale = 0 }
    /function scheduleAudioSync\(\)/ { in_scheduler = 1 }
    in_scheduler && /if \(generation !== root.audioSyncGeneration\)/ { guard = NR }
    in_scheduler && /root.audioSyncScheduled = false/ { callback_unlock = NR }
    in_scheduler && /root.syncAudioState\(\)/ { callback_read = NR }
    in_scheduler && /return true/ { in_scheduler = 0 }
    END {
        if (!(generation > 0 && generation < stale_unlock && stale_unlock < guard && guard < callback_unlock && callback_unlock < callback_read)) {
            print "PipeWire deferred-sync lifecycle ordering is invalid" > "/dev/stderr"
            exit 1
        }
    }
' "$OSD"
awk '
    /function scheduleAudioSync\(\)/ { in_scheduler = 1 }
    in_scheduler && /var serviceGeneration = root.pipewireServiceGeneration/ { capture = NR }
    in_scheduler && /AudioOsdEvents.isCurrentPipewireServiceGeneration\(serviceGeneration, root.pipewireServiceGeneration\)/ { service_guard = NR }
    in_scheduler && /root.audioSyncScheduled = false/ { callback_unlock = NR }
    in_scheduler && /root.syncAudioState\(\)/ { callback_read = NR }
    in_scheduler && /return true/ { in_scheduler = 0 }
    /function onReadyChanged\(\)/ { in_pipewire_ready = 1 }
    in_pipewire_ready && /root.pipewireServiceGeneration = AudioOsdEvents.nextPipewireServiceGeneration/ { epoch_advance = NR }
    in_pipewire_ready && /if \(!Pipewire.ready\)/ { readiness_branch = NR; in_pipewire_ready = 0 }
    END {
        if (!(capture > 0 && capture < service_guard && service_guard < callback_unlock && callback_unlock < callback_read && epoch_advance > 0 && epoch_advance < readiness_branch)) {
            print "PipeWire service epoch guard ordering is invalid" > "/dev/stderr"
            exit 1
        }
    }
' "$OSD"
[[ "$(grep -Fc 'root.syncAudioState()' "$OSD" || true)" -eq 1 ]] || {
    echo 'SystemOsd must call syncAudioState only from the coalesced scheduler' >&2
    exit 1
}
qsw_assert_contains "$SETTINGS" 'Системные настройки → Общее поведение → Разрешить Plasma показывать OSD-всплывающие окна' 'settings explain how to avoid duplicate Plasma OSDs'
qsw_assert_contains "$CHECK" 'run_test "$ROOT/tests/osd/test_osd_pipewire_integration.sh"' 'PipeWire output-switch test is registered in CHECK'
qsw_assert_delimiter_balance "$OSD" 'SystemOsd QML delimiters'
qsw_assert_delimiter_balance "$HELPER" 'Audio OSD helper delimiters'
qsw_assert_delimiter_balance "$SUITE" 'PipeWire device switch QML suite delimiters'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 48 ]] || {
    echo 'PipeWire device switch QML suite must contain forty-eight scenarios' >&2
    exit 1
}
qsw_assert_contains "$SUITE" 'Test.finish("osd-pipewire-device-switch", 48)' 'PipeWire device switch result marker is correct'
qsw_assert_contains "$SUITE" 'combined profile, malformed metadata, reconnect and live OSD updates stay coherent' 'combined profile/reconnect stress preserves OSD intent'
qsw_assert_contains "$HELPER" 'A single malformed explicit address is not a trustworthy fallback' 'single malformed Bluetooth address values are rejected'
qsw_assert_contains "$SUITE" 'contradictory Bluetooth address metadata is rejected until all identity sources agree' 'partial or invalid audio snapshots never reset the last complete volume and mute' 'partial audio snapshots have a regression scenario'
qsw_assert_contains "$SUITE" 'long reconnect and resync sequences preserve one coherent audio snapshot' 'long reconnect/resync sequences preserve stable audio state'
qsw_assert_contains "$SUITE" 'Qt resume and health timer resync requests share a cooldown' 'duplicate wake and timer resync requests are rate-limited'
qsw_assert_contains "$SUITE" 'long-running Audio Health Timer tolerates normal ticks and recovers after wall-clock rollback' 'long-running timer recovers after wall-clock rollback'
qsw_assert_contains "$SUITE" 'one thousand rapid USB, Bluetooth, HDMI and Internal switches preserve each output snapshot and live OSD state' 'one thousand rapid output switches preserve per-device snapshots and live Volume surface'
qsw_assert_contains "$SUITE" 'repeated PipeWire service restarts invalidate every older deferred callback' 'repeated service restarts invalidate stale deferred callbacks'
qsw_assert_contains "$SUITE" 'independent volume and mute snapshots never leak between outputs across reconnects' 'per-output volume and mute remain independent through switching and reconnect'
qsw_assert_contains "$SUITE" 'Bluetooth address identifies a device when device.serial is unavailable' 'Bluetooth address fallback has a regression scenario'
qsw_assert_contains "$SUITE" 'Bluetooth A2DP and HFP profile nodes retain one physical device identity' 'Bluetooth profile changes do not create false device switches'
qsw_assert_contains "$SUITE" 'profile-driven level and mute changes do not create a false Volume OSD' 'profile-only audio changes do not trigger a Volume OSD'
qsw_assert_contains "$SUITE" 'ALSA profile transition is detected' 'ALSA profile changes are detected and state is refreshed'
qsw_assert_contains "$SUITE" 'ALSA channel-layout profile changes preserve the connector identity' 'ALSA channel-layout changes do not create false device switches'
qsw_assert_contains "$SUITE" 'temporary profile metadata gaps suppress profile-shaped volume and mute refreshes' 'profile metadata gaps do not trigger a false Volume OSD'
qsw_assert_contains "$SUITE" 'PipeWire restart tolerates a temporary loss of the strongest device identity' 'a reconnect with incomplete hardware metadata stays silent'
qsw_assert_contains "$SUITE" 'Bluetooth reconnect without its address keeps the known headset identity' 'Bluetooth reconnect uses the canonical node fallback'
qsw_assert_contains "$SUITE" 'a different serial on the same output node remains a real device replacement' 'a changed stable serial still presents a replacement device'
qsw_assert_contains "$SUITE" 'removing a node during profile replacement presents only the actual fallback output' 'removing a node during profile replacement falls back cleanly'
qsw_assert_contains "$SUITE" 'active volume OSD updates in place when the default sink changes' 'active Volume OSD follows the latest default sink'
qsw_assert_contains "$SUITE" 'active volume output presentation keeps the latest default sink' 'active Volume card retains the latest sink'
qsw_assert_contains "$SUITE" 'ALSA path identifies an output without serial or bus path' 'ALSA path fallback has a regression scenario'
qsw_assert_contains "$SUITE" 'incomplete metadata falls back through documented device paths' 'incomplete PipeWire metadata has a regression scenario'
qsw_assert_contains "$SUITE" 'Test.same(update.volume, expectedVolumes[i]' 'rapid device switches assert each output volume'
qsw_assert_contains "$SUITE" 'Test.same(update.muted, expectedMuted[i]' 'rapid device switches assert each output mute state'

qsw_assert_contains "$SUITE" 'AudioOsdEvents.volumePresentationPayload' 'live Volume payload updates are tested without a cross-mode queue'
bash -n "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: PipeWire device switch QML suite not executed: %s\n' "$binary"
fi
printf 'PipeWire hotplug, reconnect, suspend/resume and Plasma OSD integration: PASS\n'
