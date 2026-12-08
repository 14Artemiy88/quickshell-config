#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export HOME="$work/home"
export XDG_CONFIG_HOME="$HOME/config" XDG_DATA_HOME="$HOME/share" XDG_STATE_HOME="$HOME/state" XDG_CACHE_HOME="$HOME/cache"
export XDG_RUNTIME_DIR="$work/runtime"
export TIMER_BOOTTIME_FILE="$work/uptime"
mkdir -p "$HOME" "$XDG_RUNTIME_DIR"
printf '10000.00 5000.00\n' > "$TIMER_BOOTTIME_FILE"
source "$ROOT/scripts/env"
source "$ROOT/scripts/timer.d/common.sh"
source "$ROOT/scripts/timer.d/actions.sh"
source "$ROOT/scripts/timer.d/daemon.sh"
timer_ensure_dirs
fail() { printf 'Timer expiry/restart/delete atomicity: FAIL: %s\n' "$1" >&2; exit 1; }

seed_restart_timer() {
    local file="$1" offset="$2"
    printf '10 10480 0 aabbcc 0 restart-atomicity\n' > "$file"
    write_timer_elapsed_offset "$file" "$offset" || fail 'could not seed elapsed sidecar'
}

# Crash window A: the journal is durably committed, but recovery has not yet
# applied either file. The next locked read must replay both new values.
file="$TIMER_DIR/restart-before-apply"
seed_restart_timer "$file" 60
read_timer_file "$file" || fail 'could not read initial timer'
original_record="$(cat "$file")"
original_offset="$(cat "$TIMER_DIR/.elapsed-restart-before-apply")"
timer_recover_interval_transaction_locked() { return 1; }
if timer_with_lock timer_restart_interval_locked "$file" 15; then fail 'simulated interruption was not propagated'; fi
journal="$TIMER_DIR/.timer-interval-restart-before-apply.txn"
[[ -f "$journal" ]] || fail 'committed interval journal was not retained'
[[ "$(cat "$file")" == "$original_record" ]] || fail 'timer record changed before journal recovery'
[[ "$(cat "$TIMER_DIR/.elapsed-restart-before-apply")" == "$original_offset" ]] || fail 'elapsed sidecar changed before journal recovery'
unset -f timer_recover_interval_transaction_locked
source "$ROOT/scripts/timer.d/common.sh"
read_timer_file "$file" || fail 'journal recovery before apply failed'
[[ "$total_time" == 15 && "$end_time" == 10900 && "$ding" == 0 ]] || fail 'recovered timer record is incorrect'
[[ "$timer_elapsed_offset" == 180 ]] || fail "recovered elapsed offset should be 180, got $timer_elapsed_offset"
[[ ! -e "$journal" ]] || fail 'recovered journal was not removed'
read_timer_file "$file" || fail 'second read after recovery failed'
[[ "$timer_elapsed_offset" == 180 ]] || fail 'recovery applied elapsed offset more than once'

# Crash window B: the main timer record reached disk, but the sidecar write
# failed. The committed journal must remain and repair the sidecar on next read.
file="$TIMER_DIR/restart-after-record"
seed_restart_timer "$file" 120
read_timer_file "$file" || fail 'could not read second initial timer'
write_timer_elapsed_offset() { return 1; }
if timer_with_lock timer_restart_interval_locked "$file" 20; then fail 'sidecar write failure was not propagated'; fi
journal="$TIMER_DIR/.timer-interval-restart-after-record.txn"
[[ -f "$journal" ]] || fail 'journal was removed before sidecar recovery'
read -r total_time end_time ding color paused_at comment < "$file"
[[ "$total_time" == 20 ]] || fail 'main record was not atomically published before simulated interruption'
[[ "$(cat "$TIMER_DIR/.elapsed-restart-after-record")" == 120 ]] || fail 'failed sidecar write unexpectedly changed previous offset'
unset -f write_timer_elapsed_offset
source "$ROOT/scripts/timer.d/common.sh"
read_timer_file "$file" || fail 'partial transaction recovery failed'
[[ "$total_time" == 20 && "$timer_elapsed_offset" == 240 ]] || fail 'partial transaction did not converge to the committed state'
[[ ! -e "$journal" ]] || fail 'partially applied journal was not removed after recovery'

# A delete ordered after a committed-but-unapplied interval transaction wins
# the lock and must remove the timer, sidecar and journal together.
file="$TIMER_DIR/delete-pending-journal"
seed_restart_timer "$file" 30
read_timer_file "$file" || fail 'could not seed pending delete case'
timer_recover_interval_transaction_locked() { return 1; }
if timer_with_lock timer_restart_interval_locked "$file" 12; then fail 'delete fixture did not leave a pending journal'; fi
journal="$TIMER_DIR/.timer-interval-delete-pending-journal.txn"
[[ -f "$journal" ]] || fail 'pending delete journal missing'
unset -f timer_recover_interval_transaction_locked
source "$ROOT/scripts/timer.d/common.sh"
timer_delete "$file" || fail 'delete action failed with pending journal'
[[ ! -e "$file" && ! -e "$TIMER_DIR/.elapsed-delete-pending-journal" && ! -e "$journal" ]] || fail 'delete left timer transaction artifacts'

# Two daemon snapshots racing on one expired timer must commit one ding
# transition total, regardless of which process acquires the shared lock.
for i in $(seq 1 32); do
    file="$TIMER_DIR/concurrent-expiry-$i"
    printf '1 9999 0 ddeeff 0 concurrent-expiry-%s\n' "$i" > "$file"
    pids=()
    for worker in 1 2; do
        (
            payload=''
            expirations=0
            timer_with_lock timer_process_batch_locked payload expirations 10000 || exit 1
            printf '%s\n' "$expirations" > "$work/expiry-$i-$worker"
        ) &
        pids+=("$!")
    done
    for pid in "${pids[@]}"; do wait "$pid" || fail "concurrent daemon worker failed in iteration $i"; done
    total=$(( $(cat "$work/expiry-$i-1") + $(cat "$work/expiry-$i-2") ))
    [[ "$total" == 1 ]] || fail "expiry ding was not exactly-once in iteration $i (count=$total)"
    IFS=' ' read -r total_time end_time ding color paused_at comment < "$file"
    [[ "$ding" == 1 ]] || fail "expiry state was not persisted in iteration $i"
done

# Expiry racing with deletion is linearizable: deletion always wins the final
# state; the daemon may report zero or one committed expiry, never a duplicate.
for i in $(seq 1 16); do
    file="$TIMER_DIR/delete-race-$i"
    printf '1 9999 0 ddeeff 0 delete-race-%s\n' "$i" > "$file"
    (
        payload=''
        expirations=0
        timer_with_lock timer_process_batch_locked payload expirations 10000 || exit 1
        printf '%s\n' "$expirations" > "$work/delete-expiry-$i"
    ) & daemon_pid=$!
    "$ROOT/scripts/timer" delete "$file" & delete_pid=$!
    wait "$daemon_pid" || fail "daemon failed during delete race $i"
    wait "$delete_pid" || fail "delete failed during expiry race $i"
    [[ ! -e "$file" ]] || fail "deleted timer survived race $i"
    count="$(cat "$work/delete-expiry-$i")"
    [[ "$count" == 0 || "$count" == 1 ]] || fail "invalid expiry count during delete race $i: $count"
done

# Expiry racing with refresh is also linearizable. If expiry wins first, its
# ding is committed once before refresh re-arms; if refresh wins, no ding fires.
for i in $(seq 1 16); do
    file="$TIMER_DIR/refresh-race-$i"
    printf '5 9999 0 ddeeff 0 refresh-race-%s\n' "$i" > "$file"
    (
        payload=''
        expirations=0
        timer_with_lock timer_process_batch_locked payload expirations 10000 || exit 1
        printf '%s\n' "$expirations" > "$work/refresh-expiry-$i"
    ) & daemon_pid=$!
    "$ROOT/scripts/timer" refresh "$file" & refresh_pid=$!
    wait "$daemon_pid" || fail "daemon failed during refresh race $i"
    wait "$refresh_pid" || fail "refresh failed during expiry race $i"
    IFS=' ' read -r total_time end_time ding color paused_at comment < "$file"
    [[ "$ding" == 0 && "$end_time" -gt 10000 ]] || fail "refresh did not leave one active interval in race $i"
    count="$(cat "$work/refresh-expiry-$i")"
    [[ "$count" == 0 || "$count" == 1 ]] || fail "invalid expiry count during refresh race $i: $count"
done

if find "$TIMER_DIR" -maxdepth 1 -type f \( -name '.timer-interval.*' -o -name '.timer-write.*' -o -name '.timer-elapsed.*' \) | grep -q .; then
    fail 'temporary timer transaction files were leaked'
fi

echo 'Timer expiry/restart/delete atomicity: OK (journal recovery; 32 exactly-once races; 32 delete/refresh races)'
