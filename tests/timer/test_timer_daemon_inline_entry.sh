#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export HOME="$WORK/home" XDG_CONFIG_HOME="$HOME/config" XDG_DATA_HOME="$HOME/share" XDG_STATE_HOME="$HOME/state" XDG_CACHE_HOME="$HOME/cache" XDG_RUNTIME_DIR="$WORK/runtime"
mkdir -p "$HOME" "$XDG_RUNTIME_DIR"
source "$ROOT/scripts/env"
source "$ROOT/scripts/timer.d/common.sh"
source "$ROOT/scripts/timer.d/actions.sh"
source "$ROOT/scripts/timer.d/daemon.sh"
SAY_LOG="$WORK/say.log"
say() { printf 'ding\n' >> "$SAY_LOG"; }
timer_ensure_dirs
# Use a stable synthetic boottime so the paused timestamp remains positive on
# freshly booted CI runners as well as long-running developer machines.
TIMER_BOOTTIME_FILE="$WORK/boottime"
printf '5000.00 0.00\n' > "$TIMER_BOOTTIME_FILE"
export TIMER_BOOTTIME_FILE
fail() { printf 'Timer daemon inline entry: FAIL: %s\n' "$1" >&2; exit 1; }

now="$(timer_boottime)"
file="$TIMER_DIR/inline-entry"
printf '20 %s 0 a1b2c3 0 comment with \\"quotes\\" and comma, unicode 🎵\n' "$((now + 1200))" > "$file"

entry='__unset__'
timer_process_entry_into entry "$file" "$now" || fail 'direct entry assignment returned nonzero'
[[ "$entry" != '__unset__' && -n "$entry" ]] || fail 'direct entry assignment did not populate caller variable'
jq -e --arg file "$file" '.file == $file and .comment == "comment with \\\"quotes\\\" and comma, unicode 🎵" and .ding == 0 and .remaining_seconds == 1200 and .paused == 0' <<< "$entry" >/dev/null || fail 'direct entry JSON lost fields or comment escaping'
stdout_entry="$(timer_process_entry "$file" "$now")"
[[ "$stdout_entry" == "$entry" ]] || fail 'stdout compatibility wrapper differs from direct assignment'

# A paused timer must expose its frozen remaining seconds and paused state.
paused_file="$TIMER_DIR/paused-entry"
printf '5 %s 0 aabbcc %s paused timer\n' "$((now + 300))" "$((now - 120))" > "$paused_file"
paused_entry=''
timer_process_entry_into paused_entry "$paused_file" "$now" || fail 'paused entry handling returned nonzero'
jq -e '.remaining_seconds == 420 and .paused == 1 and .timer == "PAUSED"' <<< "$paused_entry" >/dev/null || fail 'paused timer did not expose frozen remaining time'

# A real expired timer still performs exactly one expiration transition and
# defers speech until the lock has been released.
expired_file="$TIMER_DIR/expired"
printf '2 %s 0 aabbcc 0 expired\n' "$((now - 5))" > "$expired_file"
: > "$SAY_LOG"
expired_entry=''
timer_process_entry_into expired_entry "$expired_file" "$now" || fail 'expired entry handling returned nonzero'
jq -e '.ding == 1 and .comment == "expired"' <<< "$expired_entry" >/dev/null || fail 'expired entry JSON/state incorrect'
[[ "$(wc -l < "$SAY_LOG")" == 1 ]] || fail 'expiration notification was not emitted exactly once'

if grep -Fq 'data=$(timer_process_entry ' "$ROOT/scripts/timer.d/daemon.sh"; then
    fail 'daemon still captures each timer entry through command substitution'
fi
grep -Fq 'timer_process_entry_locked data "$file" "$now"' "$ROOT/scripts/timer.d/daemon.sh" || fail 'batch snapshot does not use direct entry assignment'
grep -Fq 'timer_with_lock timer_process_batch_locked tick_payload tick_expirations "$now"' "$ROOT/scripts/timer.d/daemon.sh" || fail 'daemon does not protect the full snapshot with one shared lock'
echo 'Timer daemon batched entry assignment and locking: OK'
