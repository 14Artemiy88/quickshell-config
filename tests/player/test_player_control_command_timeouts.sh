#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin"

cat > "$TMP_DIR/bin/playerctl" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$PLAYER_CONTROL_LOG"
printf '%s\n' "$$" >> "$PLAYER_CONTROL_PID_FILE"
[[ "${PLAYER_CONTROL_HANG:-1}" == "1" ]] && exec sleep 30
exit 0
STUB
cat > "$TMP_DIR/bin/deadbeef" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$PLAYER_CONTROL_LOG"
printf '%s\n' "$$" >> "$PLAYER_CONTROL_PID_FILE"
[[ "${PLAYER_CONTROL_HANG:-1}" == "1" ]] && exec sleep 30
exit 0
STUB
chmod +x "$TMP_DIR/bin/playerctl" "$TMP_DIR/bin/deadbeef"
export PATH="$TMP_DIR/bin:$PATH"
export PLAYER_CONTROL_LOG="$TMP_DIR/calls.log"
export PLAYER_CONTROL_PID_FILE="$TMP_DIR/command.pid"

run_hung_control() {
    local label="$1"
    shift
    rm -f "$PLAYER_CONTROL_PID_FILE"
    local started=$SECONDS
    "$ROOT/scripts/player_pausing" "$@" >/dev/null 2>&1
    local elapsed=$((SECONDS - started)) command_pid
    [[ -s "$PLAYER_CONTROL_PID_FILE" ]] || {
        printf '%s did not launch its mock backend command\n' "$label" >&2
        exit 1
    }
    while IFS= read -r command_pid; do
        if kill -0 "$command_pid" 2>/dev/null; then
            printf '%s left a backend process alive after timeout (pid %s)\n' "$label" "$command_pid" >&2
            exit 1
        fi
    done < "$PLAYER_CONTROL_PID_FILE"
    (( elapsed <= 5 )) || {
        printf '%s exceeded the expected bounded duration: %ss\n' "$label" "$elapsed" >&2
        exit 1
    }
}

: > "$PLAYER_CONTROL_LOG"
# Successful backend commands retain the established dispatch and arguments.
export PLAYER_CONTROL_HANG=0
"$ROOT/scripts/player_pausing" pause spotify
"$ROOT/scripts/player_pausing" next spotify
"$ROOT/scripts/player_pausing" prev spotify
"$ROOT/scripts/player_pausing" pause deadbeef
"$ROOT/scripts/player_pausing" position 50 spotify 240000000
grep -Fq -- '-p spotify play-pause' "$PLAYER_CONTROL_LOG"
grep -Fq -- '-p spotify next' "$PLAYER_CONTROL_LOG"
grep -Fq -- '-p spotify prev' "$PLAYER_CONTROL_LOG"
grep -Fq -- '--toggle-pause' "$PLAYER_CONTROL_LOG"
grep -Fq -- '-p spotify position 120.000000' "$PLAYER_CONTROL_LOG"

export PLAYER_CONTROL_HANG=1
run_hung_control 'Spotify pause' pause spotify
run_hung_control 'Spotify next' next spotify
run_hung_control 'Spotify previous' prev spotify
run_hung_control 'DeaDBeeF pause' pause deadbeef
run_hung_control 'MPRIS seek metadata' position 50 spotify 240000000

# Transport IPC must happen before optional FFmpeg snapshot work.
pause_action_line="$(grep -nF 'if eval "${PLAYER_COMMANDS[mpv]}"; then' "$ROOT/scripts/player.d/controls.sh" | cut -d: -f1)"
pause_snapshot_line="$(grep -nF 'create_image "$title" "$path" "$position"' "$ROOT/scripts/player.d/controls.sh" | cut -d: -f1)"
seek_action_line="$(grep -nF 'player_run_bounded socat - "$MPV_SOCKET" >/dev/null; then' "$ROOT/scripts/player.d/controls.sh" | cut -d: -f1)"
seek_snapshot_line="$(grep -nF 'create_image "$title" "$path" "$pos_seconds"' "$ROOT/scripts/player.d/controls.sh" | cut -d: -f1)"
[[ -n "$pause_action_line" && -n "$pause_snapshot_line" && "$pause_action_line" -lt "$pause_snapshot_line" ]] || { echo 'mpv pause waits for snapshot decoding before sending IPC' >&2; exit 1; }
[[ -n "$seek_action_line" && -n "$seek_snapshot_line" && "$seek_action_line" -lt "$seek_snapshot_line" ]] || { echo 'mpv seek waits for snapshot decoding before sending IPC' >&2; exit 1; }

qsw_assert_contains "$ROOT/scripts/player.d/controls.sh" 'player_run_bounded playerctl -p "$1" next' 'next command has a timeout'
qsw_assert_contains "$ROOT/scripts/player.d/controls.sh" 'player_run_bounded playerctl -p "$1" prev' 'previous command has a timeout'
qsw_assert_contains "$ROOT/scripts/player.d/controls.sh" 'player_run_bounded socat - "$MPV_SOCKET"' 'mpv IPC commands have a timeout'
qsw_assert_contains "$ROOT/scripts/player.d/controls.sh" 'player_run_bounded deadbeef --toggle-pause' 'DeaDBeeF pause has a timeout'
qsw_assert_contains "$ROOT/scripts/player.d/controls.sh" 'player_run_bounded playerctl -p "$player_name" position "$target_seconds"' 'MPRIS absolute seek has a timeout'
qsw_assert_contains "$ROOT/scripts/player.d/common.sh" 'timeout --foreground --kill-after=1s 2s "$@"' 'control timeout keeps the owning process group and escalates'

printf 'Player control command timeouts: pause/next/previous/seek terminate hung backend processes: OK\n'
