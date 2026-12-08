#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/bin" "$TMP_DIR/runtime" "$TMP_DIR/config" "$TMP_DIR/data" "$TMP_DIR/state" "$TMP_DIR/cache" "$TMP_DIR/home"
export HOME="$TMP_DIR/home"
export XDG_RUNTIME_DIR="$TMP_DIR/runtime"
export XDG_CONFIG_HOME="$TMP_DIR/config"
export XDG_DATA_HOME="$TMP_DIR/data"
export XDG_STATE_HOME="$TMP_DIR/state"
export XDG_CACHE_HOME="$TMP_DIR/cache"
export PATH="$TMP_DIR/bin:$PATH"

source "$ROOT/scripts/player.d/common.sh"

quick_output="$(player_run_bounded printf 'bounded-ok')"
[[ "$quick_output" == "bounded-ok" ]] || {
    printf 'bounded command wrapper changed successful stdout: %s\n' "$quick_output" >&2
    exit 1
}

cat > "$TMP_DIR/bin/hung-player-cli" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$$" > "$HUNG_PLAYER_PID_FILE"
exec sleep 30
STUB
chmod +x "$TMP_DIR/bin/hung-player-cli"
export HUNG_PLAYER_PID_FILE="$TMP_DIR/hung-player.pid"
started=$SECONDS
set +e
player_run_bounded hung-player-cli >/dev/null 2>&1
status=$?
set -e
elapsed=$((SECONDS - started))
[[ "$status" -eq 124 ]] || {
    printf 'hung player CLI did not return the timeout status (got %s)\n' "$status" >&2
    exit 1
}
(( elapsed >= 2 && elapsed <= 4 )) || {
    printf 'player CLI timeout took an unexpected duration: %ss\n' "$elapsed" >&2
    exit 1
}
hung_pid="$(cat "$HUNG_PLAYER_PID_FILE")"
if kill -0 "$hung_pid" 2>/dev/null; then
    printf 'timed-out player CLI survived: pid %s\n' "$hung_pid" >&2
    exit 1
fi

# Every metadata-side local IPC call must pass through the same bounded helper.
qsw_assert_contains "$ROOT/scripts/player" 'player_run_bounded playerctl -p "$player" metadata' 'dispatcher preflight has a bounded timeout'
qsw_assert_contains "$ROOT/scripts/player.d/backend_mpris.sh" 'player_run_bounded playerctl -l' 'MPRIS inventory has a bounded timeout'
qsw_assert_contains "$ROOT/scripts/player.d/backend_mpris.sh" 'player_run_bounded playerctl -p "$player" metadata' 'MPRIS metadata has a bounded timeout'
qsw_assert_contains "$ROOT/scripts/player.d/backend_deadbeef.sh" 'player_run_bounded deadbeef --nowplaying-tf' 'DeaDBeeF metadata has a bounded timeout'
qsw_assert_contains "$ROOT/scripts/player.d/backend_mpv.sh" 'player_run_bounded socat - "$mpvsocket"' 'mpv IPC has a bounded timeout'
qsw_assert_contains "$ROOT/scripts/player.d/common.sh" 'timeout --foreground --kill-after=1s 2s "$@"' 'timeout remains in the owning process group and escalates if needed'
qsw_assert_contains "$ROOT/scripts/player.d/common.sh" 'timeout --foreground --kill-after=1s 15s ffmpeg' 'mpv frame capture remains in the Player process group'
qsw_assert_contains "$ROOT/scripts/player.d/common.sh" 'timeout --foreground --kill-after=1s 5s curl' 'artwork download remains in the Player process group'

printf 'Player backend command timeouts: OK (%ss timeout, process reaped)\n' "$elapsed"
