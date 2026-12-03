#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
VOLUMES="$ROOT/components/Volumes.qml"
SET_MUTE="$ROOT/scripts/set_mute"
COMMON="$ROOT/scripts/audio/common.sh"
CHECK="$ROOT/CHECK.sh"
for file in "$VOLUMES" "$SET_MUTE" "$COMMON" "$CHECK"; do
    test -f "$file" || { echo "Volume mute-toggle test: missing $file" >&2; exit 1; }
done

source "$ROOT/tests/lib/assertions.sh"
for token in 'root.mainMuteHasPending ? root.mainPendingMuted : root.mainMuted' 'root.expectMainMuteState(nextMuted)' '"/scripts/set_mute", nextMuted ? "1" : "0"' 'mainMuted = mainPendingMuted' 'Date.now() < mainMutePendingUntil' 'volumeMuteRefreshTimer.restart()'; do qsw_assert_contains "$VOLUMES" "$token" "Volume mute pending-state contract: $token"; done
qsw_assert_not_contains "$VOLUMES" 'toggle_mute' 'Volume mute action must be explicit'
qsw_assert_section_not_contains "$VOLUMES" 'id: mainVolumeIcon' 'id: mainTrack' 'volumePoll.running = false' 'Mute icon must not stop volume polling'
qsw_assert_contains "$SET_MUTE" 'set_main_mute "$value"' 'set_mute uses explicit state operation'
qsw_assert_contains "$CHECK" 'test_volume_mute_toggle_stability.sh' 'Volume mute stability test registered'

# Exercise explicit mute with a mocked PipeWire CLI; no toggle operation may be used.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
cat > "$tmp/bin/wpctl" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MOCK_WPCTL_LOG"
MOCK
chmod +x "$tmp/bin/wpctl"
export MOCK_WPCTL_LOG="$tmp/wpctl.log"
PATH="$tmp/bin:$PATH" bash "$SET_MUTE" 1
PATH="$tmp/bin:$PATH" bash "$SET_MUTE" 0
mapfile -t lines < "$MOCK_WPCTL_LOG"
[[ "${#lines[@]}" -eq 2 ]] || { echo "Expected two explicit mute commands" >&2; exit 1; }
[[ "${lines[0]}" == 'set-mute @DEFAULT_AUDIO_SINK@ 1' ]] || { echo "Mute-on command was not explicit" >&2; exit 1; }
[[ "${lines[1]}" == 'set-mute @DEFAULT_AUDIO_SINK@ 0' ]] || { echo "Mute-off command was not explicit" >&2; exit 1; }
if grep -q 'toggle' "$MOCK_WPCTL_LOG"; then echo "Mute command must not toggle state" >&2; exit 1; fi

echo 'Volume mute-toggle stability test: OK'
