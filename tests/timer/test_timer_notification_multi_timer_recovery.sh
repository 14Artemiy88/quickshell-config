#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SCRIPT="$ROOT/scripts/timer-notification"
CHECK="$ROOT/CHECK.sh"

[[ -x "$SCRIPT" ]] || { printf 'Timer notification notifier is missing or not executable\n' >&2; exit 1; }
qsw_assert_contains "$SCRIPT" 'GetNameOwner s org.freedesktop.Notifications' 'notifier reconciles the current server owner before timer updates'
qsw_assert_contains "$SCRIPT" 'state_file="${state_prefix}${key_hash}.id"' 'each timer has a separate notification-ID state file'
qsw_assert_contains "$SCRIPT" 'for state_file in "$state_prefix"*.id' 'removed timers are reconciled independently'
qsw_assert_contains "$SCRIPT" 'accept_snapshot_sequence || exit 0' 'stale detached snapshots cannot restore removed timers'

mock_dir="$(mktemp -d)"
trap 'rm -rf -- "$mock_dir"' EXIT
mkdir -p "$mock_dir/bin" "$mock_dir/runtime"

cat > "$mock_dir/bin/busctl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$BUS_LOG"
case " $* " in
    *" GetNameOwner "*)
        [[ -n "${MOCK_NOTIFICATION_OWNER:-}" ]] || exit 1
        printf 's "%s"\n' "$MOCK_NOTIFICATION_OWNER"
        ;;
    *) : ;;
esac
MOCK

cat > "$mock_dir/bin/notify-send" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$NOTIFY_LOG"
replace_id=""
for arg in "$@"; do
    case "$arg" in --replace-id=*) replace_id="${arg#*=}" ;; esac
done
if [[ -n "$replace_id" ]]; then
    printf '%s\n' "$replace_id"
else
    exec {counter_fd}>>"$NOTIFY_COUNTER.lock"
    flock -x "$counter_fd"
    current=600
    [[ ! -r "$NOTIFY_COUNTER" ]] || IFS= read -r current < "$NOTIFY_COUNTER"
    current=$((current + 1))
    printf '%s\n' "$current" > "$NOTIFY_COUNTER.tmp.$$"
    mv -f -- "$NOTIFY_COUNTER.tmp.$$" "$NOTIFY_COUNTER"
    printf '%s\n' "$current"
fi
MOCK

for fallback in gdbus qdbus6 qdbus; do
    cat > "$mock_dir/bin/$fallback" <<'MOCK'
#!/usr/bin/env bash
exit 1
MOCK
    chmod +x "$mock_dir/bin/$fallback"
done
chmod +x "$mock_dir/bin/busctl" "$mock_dir/bin/notify-send"

export PATH="$mock_dir/bin:$PATH"
export XDG_RUNTIME_DIR="$mock_dir/runtime"
export BUS_LOG="$mock_dir/bus.log"
export NOTIFY_LOG="$mock_dir/notify.log"
export NOTIFY_COUNTER="$mock_dir/notify-counter"
export MOCK_NOTIFICATION_OWNER=':1.510'

fixture='[{"file":"/runtime/timers/alpha","comment":"Alpha","timer":"01:30","color":"#ff0000","duration_minutes":2,"remaining_seconds":90,"paused":0,"ding":0},{"file":"/runtime/timers/bravo","comment":"Bravo","timer":"02:00","color":"#00ff00","duration_minutes":4,"remaining_seconds":120,"paused":0,"ding":0},{"file":"/runtime/timers/charlie","comment":"Charlie","timer":"00:06","color":"#0000ff","duration_minutes":1,"remaining_seconds":6,"paused":0,"ding":0}]'
fixture_updated='[{"file":"/runtime/timers/alpha","comment":"Alpha","timer":"01:00","color":"#ff0000","duration_minutes":2,"remaining_seconds":60,"paused":0,"ding":0},{"file":"/runtime/timers/bravo","comment":"Bravo","timer":"01:30","color":"#00ff00","duration_minutes":4,"remaining_seconds":90,"paused":0,"ding":0},{"file":"/runtime/timers/charlie","comment":"Charlie","timer":"00:03","color":"#0000ff","duration_minutes":1,"remaining_seconds":3,"paused":0,"ding":0}]'
fixture_without_bravo='[{"file":"/runtime/timers/alpha","comment":"Alpha","timer":"00:50","color":"#ff0000","duration_minutes":2,"remaining_seconds":50,"paused":0,"ding":0},{"file":"/runtime/timers/charlie","comment":"Charlie","timer":"00:02","color":"#0000ff","duration_minutes":1,"remaining_seconds":2,"paused":0,"ding":0}]'

hash_for() { printf '%s' "$1" | sha256sum | cut -d' ' -f1; }
state_dir="$XDG_RUNTIME_DIR/quickshell-widgets"
state_alpha="$state_dir/timer-remaining-notification.$(hash_for /runtime/timers/alpha).id"
state_bravo="$state_dir/timer-remaining-notification.$(hash_for /runtime/timers/bravo).id"
state_charlie="$state_dir/timer-remaining-notification.$(hash_for /runtime/timers/charlie).id"
run_update() { "$SCRIPT" update "$1" background '' clockwise shrink left-to-right 0 "$2" "$3"; }
line_count() { [[ ! -f "$1" ]] && { printf '0'; return; }; wc -l < "$1" | tr -d '[:space:]'; }

# Initial recovery creates one independent desktop notification per active timer.
run_update "$fixture" 1 'quickshell-session-a'
[[ "$(cat "$state_alpha")" == 601 ]]
[[ "$(cat "$state_bravo")" == 602 ]]
[[ "$(cat "$state_charlie")" == 603 ]]
[[ "$(line_count "$NOTIFY_LOG")" == 3 ]]
grep -Fq -- '--hint=int:value:75' "$NOTIFY_LOG"
grep -Fq -- '--hint=int:value:50' "$NOTIFY_LOG"
grep -Fq -- '--hint=int:value:10' "$NOTIFY_LOG"
grep -Fq -- 'Осталось времени · Alpha' "$NOTIFY_LOG"
grep -Fq -- 'Осталось времени · Bravo' "$NOTIFY_LOG"
grep -Fq -- 'Осталось времени · Charlie' "$NOTIFY_LOG"

# A normal tick updates all three notification IDs independently in place.
run_update "$fixture_updated" 2 'quickshell-session-a'
[[ "$(line_count "$NOTIFY_LOG")" == 6 ]]
for id in 601 602 603; do grep -Fq -- "--replace-id=$id" "$NOTIFY_LOG"; done
[[ "$(cat "$state_alpha")" == 601 ]]
[[ "$(cat "$state_bravo")" == 602 ]]
[[ "$(cat "$state_charlie")" == 603 ]]
grep -Fq -- '--hint=int:value:37' "$NOTIFY_LOG"
grep -Fq -- '--hint=int:value:5' "$NOTIFY_LOG"

# A NotificationServer restart invalidates every old ID; the complete timer
# snapshot is recreated without sending stale replace IDs or closes to the new owner.
export MOCK_NOTIFICATION_OWNER=':1.610'
close_lines_before="$(grep -c 'CloseNotification' "$BUS_LOG" || true)"
run_update "$fixture_updated" 3 'quickshell-session-a'
[[ "$(cat "$state_alpha")" == 604 ]]
[[ "$(cat "$state_bravo")" == 605 ]]
[[ "$(cat "$state_charlie")" == 606 ]]
[[ "$(line_count "$NOTIFY_LOG")" == 9 ]]
if tail -n 3 "$NOTIFY_LOG" | grep -q -- '--replace-id='; then
    printf 'old NotificationServer IDs were reused after server restart\n' >&2
    exit 1
fi
[[ "$(grep -c 'CloseNotification' "$BUS_LOG" || true)" == "$close_lines_before" ]]

# Removing one timer closes only its notification; the other two keep their IDs.
run_update "$fixture_without_bravo" 4 'quickshell-session-a'
[[ ! -e "$state_bravo" ]]
[[ "$(cat "$state_alpha")" == 604 ]]
[[ "$(cat "$state_charlie")" == 606 ]]
grep -Fq -- 'CloseNotification u 605' "$BUS_LOG"

# A valid empty snapshot closes the remaining notifications. An older detached
# snapshot arriving afterward must not recreate any of them.
run_update '[]' 5 'quickshell-session-a'
[[ ! -e "$state_alpha" && ! -e "$state_bravo" && ! -e "$state_charlie" ]]
notify_count_after_close="$(line_count "$NOTIFY_LOG")"
run_update "$fixture" 4 'quickshell-session-a'
[[ "$(line_count "$NOTIFY_LOG")" == "$notify_count_after_close" ]]
[[ ! -e "$state_alpha" && ! -e "$state_bravo" && ! -e "$state_charlie" ]]

# A new Quickshell lifetime can start a fresh local sequence while callbacks
# from the previous lifetime remain retired and cannot restore old snapshots.
run_update "$fixture" 1 'quickshell-session-b'
[[ "$(cat "$state_alpha")" == 607 ]]
[[ "$(cat "$state_bravo")" == 608 ]]
[[ "$(cat "$state_charlie")" == 609 ]]
notify_count_new_session="$(line_count "$NOTIFY_LOG")"
run_update "$fixture_updated" 99 'quickshell-session-a'
[[ "$(line_count "$NOTIFY_LOG")" == "$notify_count_new_session" ]]
[[ "$(cat "$state_alpha")" == 607 ]]
[[ "$(cat "$state_bravo")" == 608 ]]
[[ "$(cat "$state_charlie")" == 609 ]]

# Close from the active new session cleans up all three IDs.
"$SCRIPT" close 2 'quickshell-session-b'
[[ ! -e "$state_alpha" && ! -e "$state_bravo" && ! -e "$state_charlie" ]]
for id in 607 608 609; do grep -Fq -- "CloseNotification u $id" "$BUS_LOG"; done

registered="$(grep -Fxc 'run_test "$ROOT/tests/timer/test_timer_notification_multi_timer_recovery.sh"' "$CHECK" || true)"
[[ "$registered" == 1 ]] || { printf 'multi-timer recovery test must be registered exactly once\n' >&2; exit 1; }

printf 'Timer multiple-notification recovery across server and widget restarts: PASS\n'
