#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
OSD="$ROOT/components/osd/SystemOsd.qml"
SHELL_QML="$ROOT/shell.qml"
CONFIG="$ROOT/Config.qml"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
LAYOUT="$ROOT/js/osd/OsdPresentationLayout.js"
SUITE="$ROOT/tests/qml/osd/presentation_concurrency.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$OSD" "$SHELL_QML" "$CONFIG" "$PERSIST" "$LAYOUT" "$SUITE" "$RUNNER" "$CHECK"; do
    [[ -s "$file" ]] || { printf 'Concurrent OSD presentation: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$SHELL_QML" 'SystemOsd { id: volumeOsd; presentationMode: "volume" }' 'Volume owns a separate OSD window'
qsw_assert_contains "$SHELL_QML" 'SystemOsd { id: mediaOsd; presentationMode: "media" }' 'Media owns a separate OSD window'
qsw_assert_contains "$SHELL_QML" 'SystemOsd { id: dndOsd; presentationMode: "dnd" }' 'DND owns a separate OSD window'
qsw_assert_contains "$SHELL_QML" 'mediaOsd.showMediaOsd(snapshot)' 'Player events target only the Media OSD'
qsw_assert_not_contains "$SHELL_QML" 'SystemOsd { id: systemOsd }' 'the former shared host is removed'

qsw_assert_contains "$OSD" 'property string presentationMode: "volume"' 'each component instance has one fixed presentation mode'
qsw_assert_contains "$OSD" 'mode !== root.presentationMode' 'a window cannot receive another mode'
qsw_assert_contains "$OSD" 'function syncSharedSurfaceState()' 'each active OSD publishes its own surface geometry'
[[ "$(grep -Ec '^[[:space:]]*Component\.onCompleted:' "$OSD" || true)" -eq 1 ]] || {
    echo 'SystemOsd must define exactly one Component.onCompleted handler' >&2
    exit 1
}
qsw_assert_contains "$OSD" 'root.syncSharedSurfaceState()' 'OSD completion initializes its independent active-surface state'
qsw_assert_contains "$OSD" 'root.scheduleAudioSync()' 'OSD completion retains initial Volume PipeWire synchronization'
qsw_assert_contains "$OSD" 'Qt.callLater(root.syncDndState)' 'OSD completion retains deferred DND startup synchronization'
qsw_assert_contains "$OSD" 'root.precedingOsdStackHeight' 'concurrent OSD windows use stable non-overlapping positions'
qsw_assert_contains "$OSD" 'OsdPresentationLayout.precedingStackHeight(' 'stack geometry is computed by the tested layout helper'
qsw_assert_contains "$OSD" 'objects: root.presentationMode === "volume" && Pipewire.ready && root.sink ? [root.sink] : []' 'only Volume binds PipeWire objects'
qsw_assert_contains "$OSD" 'running: root.presentationMode === "volume"' 'only Volume runs PipeWire health polling'
qsw_assert_contains "$OSD" 'function onNotificationsDoNotDisturbChanged() { if (root.presentationMode === "dnd") root.syncDndState() }' 'only DND watches DND state'
qsw_assert_not_contains "$OSD" 'pendingPresentations' 'different OSD types are never serialized behind one another'
qsw_assert_not_contains "$OSD" 'OsdPresentationQueue' 'the shared presentation FIFO is removed'
qsw_assert_not_contains "$OSD" 'function showNextPresentation()' 'no queue advancement lifecycle remains'

qsw_assert_contains "$CONFIG" 'property bool volumeOsdSurfaceActive: false' 'Volume runtime active state is not profile-backed'
qsw_assert_contains "$CONFIG" 'property int volumeOsdSurfaceHeight: 0' 'Volume runtime geometry is shared for stacking'
qsw_assert_contains "$CONFIG" 'property bool playerOsdSurfaceActive: false' 'Media runtime active state is independent'
qsw_assert_contains "$CONFIG" 'property bool notificationsDndOsdSurfaceActive: false' 'DND runtime active state is independent'

qsw_assert_contains "$LAYOUT" 'function precedingStackHeight(mode, integrated, states, gap)' 'layout helper computes independent surface offsets'
qsw_assert_contains "$LAYOUT" 'var MODE_ORDER = ["volume", "media", "dnd"]' 'surface order is deterministic regardless of arrival order'
qsw_assert_contains "$LAYOUT" 'function surfaceState(active, integrated, height)' 'surface state normalizes active geometry'
qsw_assert_contains "$CONFIG" 'These fields are not' 'runtime OSD geometry is explicitly excluded from persisted profiles'
for runtime_key in volumeOsdSurfaceActive volumeOsdSurfaceHeight playerOsdSurfaceActive playerOsdSurfaceHeight notificationsDndOsdSurfaceActive notificationsDndOsdSurfaceHeight; do
    qsw_assert_not_contains "$PERSIST" "$runtime_key" "$runtime_key remains runtime-only and is not serialized"
done

qsw_assert_contains "$OSD" 'outputDeviceChanged: root.windowActive && root.volumeOutputChanged' 'a completed Volume OSD does not leak device-switch styling into the next event'
qsw_assert_contains "$OSD" 'WlrLayershell.layer: WlrLayer.Overlay' 'OSD cards remain overlay surfaces'
qsw_assert_contains "$SHELL_QML" 'NotificationComponents.Notifications {}' 'ordinary external notifications keep their independent surface'
qsw_assert_contains "$CONFIG" 'volumeOsdIntegrateWithNotifications' 'integrated and standalone OSD groups retain per-mode configuration'

qsw_assert_delimiter_balance "$OSD" 'SystemOsd QML delimiters'
qsw_assert_delimiter_balance "$SHELL_QML" 'shell OSD declarations delimiters'
qsw_assert_delimiter_balance "$LAYOUT" 'OSD presentation layout helper delimiters'
qsw_assert_delimiter_balance "$SUITE" 'OSD presentation concurrency QML suite delimiters'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 13 ]] || {
    echo 'OSD presentation concurrency suite must contain thirteen cases' >&2
    exit 1
}
qsw_assert_contains "$SUITE" 'Test.finish("osd-presentation-concurrency", 13)' 'OSD concurrency suite result marker is correct'
[[ "$(grep -Fxc 'run_test "$ROOT/tests/osd/test_osd_concurrent_presentations.sh"' "$CHECK" || true)" -eq 1 ]] || {
    echo 'Concurrent OSD presentation test must be registered exactly once' >&2
    exit 1
}
bash -n "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: OSD presentation concurrency QML suite not executed: %s\n' "$binary"
fi
printf 'PASS: Volume, Media and DND OSD surfaces have independent lifetimes and non-overlapping positions.\n'
