#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
VOLUMES="$ROOT/components/Volumes.qml"
SET_VOLUME="$ROOT/scripts/set_volume"
COMMON="$ROOT/scripts/audio/common.sh"

for file in "$VOLUMES" "$SET_VOLUME" "$COMMON"; do
    test -f "$file" || { echo "Volume mute-track test: missing $file" >&2; exit 1; }
done

source "$ROOT/tests/lib/assertions.sh"
qsw_assert_contains "$VOLUMES" "value: root.mainMuted && !root.mainDragging ? 0 : root.clampVolume(mainTrack.shownValue)" "muted main track renders empty outside drag"
qsw_assert_contains "$VOLUMES" "root.applyMainVolume(root.mainDragValue, true)" "main track release unmutes on clicked level"
qsw_assert_contains "$VOLUMES" "root.applyMainVolume(next, true)" "wheel adjustment unmutes"
qsw_assert_contains "$SET_VOLUME" "unmute) set_main_mute 0 ;;" "volume command explicit unmute"
qsw_assert_contains "$COMMON" 'wpctl set-mute @DEFAULT_AUDIO_SINK@ "$muted"' "wpctl mute setter"
qsw_assert_contains "$COMMON" 'pactl set-sink-mute @DEFAULT_SINK@ "$muted"' "pactl mute setter"
qsw_assert_contains "$VOLUMES" "value: root.clampVolume(streamColumn.displayedValue)" "per-stream display value"
qsw_assert_window_not_contains "$VOLUMES" "id: streamRepeater" "$(wc -c < "$VOLUMES")" "root.mainMuted" "per-stream volume remains independent from main mute"
# Exercise the real shell command with a mocked PipeWire CLI. Ensure volume and
# unmute happen sequentially in the same process, avoiding toggle races.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
cat > "$tmp/bin/wpctl" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MOCK_WPCTL_LOG"
MOCK
chmod +x "$tmp/bin/wpctl"
export MOCK_WPCTL_LOG="$tmp/wpctl.log"
PATH="$tmp/bin:$PATH" bash "$SET_VOLUME" main 37 unmute
mapfile -t lines < "$MOCK_WPCTL_LOG"
[[ "${#lines[@]}" -eq 2 ]] || { echo "Expected volume + unmute commands" >&2; exit 1; }
[[ "${lines[0]}" == 'set-volume @DEFAULT_AUDIO_SINK@ 37%' ]] || { printf 'Unexpected first command: %s\n' "${lines[0]}" >&2; exit 1; }
[[ "${lines[1]}" == 'set-mute @DEFAULT_AUDIO_SINK@ 0' ]] || { printf 'Unexpected second command: %s\n' "${lines[1]}" >&2; exit 1; }
: > "$MOCK_WPCTL_LOG"
PATH="$tmp/bin:$PATH" bash "$SET_VOLUME" main 23
mapfile -t lines < "$MOCK_WPCTL_LOG"
[[ "${#lines[@]}" -eq 1 && "${lines[0]}" == 'set-volume @DEFAULT_AUDIO_SINK@ 23%' ]] || { echo "Normal volume changes should not alter mute state" >&2; exit 1; }

echo 'Volume mute-track behavior test: OK'
