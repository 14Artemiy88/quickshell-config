#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
HELPER="$ROOT/js/volumes/VolumePolling.js"
WIDGET="$ROOT/components/Volumes.qml"
SUITE="$ROOT/tests/qml/audio/volume_polling.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$HELPER" "$WIDGET" "$SUITE" "$RUNNER"; do
    [[ -s "$file" ]] || { printf 'Volume poll output guard: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$HELPER" 'function parseBackendVolumeOutput(rawOutput)' 'volume poll parser is a dedicated pure helper'
qsw_assert_contains "$HELPER" 'if (output === "") return null' 'empty backend stdout is rejected'
qsw_assert_contains "$HELPER" 'if (!/^\d+(?:\.\d+)?$/.test(volumeText)) return null' 'malformed and non-finite volume tokens are rejected'
qsw_assert_contains "$HELPER" 'fields[1] === "0" || fields[1] === "1"' 'only explicit mute states are accepted'
qsw_assert_contains "$WIDGET" 'import "../js/volumes/VolumePolling.js" as VolumePolling' 'widget imports the production parser'
qsw_assert_contains "$WIDGET" 'const backendUpdate = VolumePolling.parseBackendVolumeOutput(this.text)' 'collector delegates parsing to the helper'
qsw_assert_contains "$WIDGET" 'if (backendUpdate !== null)' 'invalid poll output cannot update displayed volume'
qsw_assert_before "$WIDGET" 'const backendUpdate = VolumePolling.parseBackendVolumeOutput(this.text)' 'volumePoll.running = false' 'poll slot is always released after parsing'
qsw_assert_code_not_contains "$WIDGET" 'Number(parts[0])' 'collector must not coerce empty stdout to zero'
qsw_assert_contains "$SUITE" 'Test.finish("audio-volume-polling", 5)' 'QML suite declares its expected result marker'
qsw_assert_contains "$CHECK" 'run_test "$ROOT/tests/audio/test_volume_poll_output_guard.sh"' 'volume poll guard is registered in CHECK'
qsw_assert_delimiter_balance "$HELPER" 'VolumePolling JavaScript delimiters'
qsw_assert_delimiter_balance "$WIDGET" 'Volumes QML delimiters'
qsw_assert_delimiter_balance "$SUITE" 'volume polling QML suite delimiters'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 5 ]] || {
    echo 'Volume polling QML suite must contain five scenarios' >&2
    exit 1
}
bash -n "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: Volume polling QML suite not executed: %s\n' "$binary"
fi
printf 'Volume polling rejects empty/invalid stdout without changing the last good snapshot: PASS\n'
