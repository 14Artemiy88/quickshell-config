#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SCRIPT="$ROOT/scripts/timer-notification"
WIDGET="$ROOT/components/TimerWidget.qml"
HELPER="$ROOT/js/timer/TimerRemainingNotification.js"
CHECK="$ROOT/CHECK.sh"

for file in "$SCRIPT" "$WIDGET" "$HELPER"; do
    [[ -s "$file" ]] || { printf 'Timer notification dispatch backpressure: missing %s\n' "$file" >&2; exit 1; }
done
qsw_assert_contains "$WIDGET" 'id: remainingNotificationProcess' 'a single managed notifier process is used'
qsw_assert_contains "$WIDGET" 'remainingNotificationPendingCommand' 'pending notifier state is bounded to one complete snapshot'
qsw_assert_contains "$WIDGET" 'enqueueLatestDispatch(' 'new snapshots replace an older pending snapshot'
qsw_assert_contains "$WIDGET" 'takeLatestDispatch(' 'the worker consumes at most one pending command at a time'
qsw_assert_contains "$HELPER" 'function enqueueLatestDispatch(' 'coalescing policy is kept in a pure helper'
qsw_assert_contains "$HELPER" 'function takeLatestDispatch(' 'dispatch dequeue is independently testable'

mock_dir="$(mktemp -d)"
trap 'rm -rf -- "$mock_dir"' EXIT
mkdir -p "$mock_dir/bin" "$mock_dir/runtime"
cat > "$mock_dir/bin/busctl" <<'MOCK'
#!/usr/bin/env bash
if [[ " $* " == *' GetNameOwner '* ]]; then printf 's ":1.1968"\n; fi
MOCK
cat > "$mock_dir/bin/notify-send" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
exec {active_fd}>>"$MOCK_ACTIVE_LOCK"
flock -x "$active_fd"
active=0
[[ ! -r "$MOCK_ACTIVE" ]] || IFS= read -r active < "$MOCK_ACTIVE"
active=$((active + 1))
printf '%s\n' "$active" > "$MOCK_ACTIVE.tmp.$$"
mv -f -- "$MOCK_ACTIVE.tmp.$$" "$MOCK_ACTIVE"
max=0
[[ ! -r "$MOCK_MAX_ACTIVE" ]] || IFS= read -r max < "$MOCK_MAX_ACTIVE"
if (( active > max )); then printf '%s\n' "$active" > "$MOCK_MAX_ACTIVE"; fi
flock -u "$active_fd"
sleep 0.002
printf '%s\n' "$*" >> "$MOCK_NOTIFY_LOG"
replace_id=""
for arg in "$@"; do case "$arg" in --replace-id=*) replace_id="${arg#*=}" ;; esac; done
if [[ -n "$replace_id" ]]; then id="$replace_id"; else
    exec {counter_fd}>>"$MOCK_COUNTER_LOCK"
    flock -x "$counter_fd"
    id=0
    [[ ! -r "$MOCK_COUNTER" ]] || IFS= read -r id < "$MOCK_COUNTER"
    id=$((id + 1))
    printf '%s\n' "$id" > "$MOCK_COUNTER.tmp.$$"
    mv -f -- "$MOCK_COUNTER.tmp.$$" "$MOCK_COUNTER"
fi
exec {active_fd}>>"$MOCK_ACTIVE_LOCK"
flock -x "$active_fd"
active=0
[[ ! -r "$MOCK_ACTIVE" ]] || IFS= read -r active < "$MOCK_ACTIVE"
active=$((active - 1))
printf '%s\n' "$active" > "$MOCK_ACTIVE.tmp.$$"
mv -f -- "$MOCK_ACTIVE.tmp.$$" "$MOCK_ACTIVE"
printf '%s\n' "$id"
MOCK
chmod +x "$mock_dir/bin/busctl" "$mock_dir/bin/notify-send"
export PATH="$mock_dir/bin:$PATH"
export XDG_RUNTIME_DIR="$mock_dir/runtime"
export MOCK_ACTIVE="$mock_dir/active"
export MOCK_ACTIVE_LOCK="$mock_dir/active.lock"
export MOCK_MAX_ACTIVE="$mock_dir/max-active"
export MOCK_COUNTER="$mock_dir/counter"
export MOCK_COUNTER_LOCK="$mock_dir/counter.lock"
export MOCK_NOTIFY_LOG="$mock_dir/notify.log"

fixture="$(jq -cn '[range(0;200) as $i | {file:("/runtime/stress/timer-" + ($i|tostring)), timer:("Timer " + ($i|tostring)), comment:"Background stress", duration_minutes:60, remaining_seconds:(3600 - $i), paused:0, ding:0, color:"#abcdef"}]')"
start=$SECONDS
"$SCRIPT" update "$fixture" background '' clockwise shrink left-to-right 0 1 stress-session
elapsed=$((SECONDS - start))
state_dir="$XDG_RUNTIME_DIR/quickshell-widgets"
state_count="$(find "$state_dir" -maxdepth 1 -type f -name 'timer-remaining-notification.*.id' | wc -l | tr -d '[:space:]')"
notify_count="$(wc -l < "$MOCK_NOTIFY_LOG" | tr -d '[:space:]')"
[[ "$state_count" == 200 ]] || { printf 'expected 200 independent timer IDs, found %s\n' "$state_count" >&2; exit 1; }
[[ "$notify_count" == 200 ]] || { printf 'expected 200 D-Bus notification updates, found %s\n' "$notify_count" >&2; exit 1; }
[[ "$(cat "$MOCK_MAX_ACTIVE")" == 1 ]] || { printf 'notify-send subprocesses overlapped unexpectedly\n' >&2; exit 1; }
[[ "$(find "$state_dir" -maxdepth 1 -type f -name 'timer-remaining-notification.*.id' -exec cat {} \; | sort -u | wc -l | tr -d '[:space:]')" == 200 ]] || {
    printf 'notification IDs are not unique across 200 timers\n' >&2; exit 1;
}
grep -Fq -- '--expire-time=0' "$MOCK_NOTIFY_LOG" || { printf 'persistent notifications lost infinite expiry\n' >&2; exit 1; }
grep -Fq -- '--hint=string:x-qsw-timer-style:background' "$MOCK_NOTIFY_LOG" || { printf 'Background style hint was not sent\n' >&2; exit 1; }

qsw_assert_delimiter_balance "$HELPER" 'Timer notification dispatch helper delimiters'
qsw_assert_delimiter_balance "$WIDGET" 'TimerWidget dispatch queue delimiters'
qsw_assert_contains "$CHECK" 'tests/timer/test_timer_notification_dispatch_backpressure.sh' 'stress test is registered in CHECK'
qsw_assert_contains "$CHECK" 'tests/infrastructure/test_timer_notification_dispatch_qml_suite.sh' 'QML dispatch suite is registered in CHECK'
bash -n "$SCRIPT" "$ROOT/tests/timer/test_timer_notification_dispatch_backpressure.sh"
printf 'Timer Background notifier stress: 200 independent notifications, %s seconds, max concurrent notify-send=1: PASS\n' "$elapsed"
