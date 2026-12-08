#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SCRIPT="$ROOT/scripts/timer-notification"
TIMER_WIDGET="$ROOT/components/TimerWidget.qml"
SHELL="$ROOT/shell.qml"
NOTIFICATIONS="$ROOT/components/notifications/Notifications.qml"
FINISHED="$ROOT/js/timer/TimerFinishedNotification.js"
REMAINING="$ROOT/js/timer/TimerRemainingNotification.js"
HISTORY="$ROOT/js/notifications/NotificationHistory.js"
DND="$ROOT/js/notifications/NotificationDnd.js"
LIFECYCLE="$ROOT/js/notifications/NotificationLifecycle.js"
SUITE="$ROOT/tests/qml/notifications/timer_integrated_recovery.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$SCRIPT" "$TIMER_WIDGET" "$SHELL" "$NOTIFICATIONS" "$FINISHED" "$REMAINING" "$HISTORY" "$DND" "$LIFECYCLE" "$SUITE" "$RUNNER"; do
    [[ -s "$file" ]] || { printf 'Integrated Timer/Notifications recovery: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$TIMER_WIDGET" 'TimerFinishedNotification.updateDingState(root.dingState, items)' 'all timer completion transitions use the full daemon snapshot'
qsw_assert_contains "$SHELL" 'TimerFinishedNotification.enqueuePopup(shell.timerFinishedPopupQueue, entry)' 'completion popups use the shared FIFO queue'
qsw_assert_contains "$TIMER_WIDGET" 'id: remainingNotificationProcess' 'Background updates use one managed notifier process'
qsw_assert_contains "$NOTIFICATIONS" 'NotificationHistory.preserveReplacementState(' 'Background replacement retains History state'
qsw_assert_contains "$NOTIFICATIONS" 'NotificationDnd.upsertTimerRemainingSnapshot(' 'Background replacement updates DND in place'
qsw_assert_contains "$NOTIFICATIONS" 'root.dndMemoryHistory = NotificationDnd.pruneRecords(root.dndMemoryHistory, tracked)' 'removed timers are pruned from all DND memory state'
qsw_assert_contains "$SCRIPT" 'reconcile_notification_server_owner' 'notifier reconciles NotificationServer owner before applying snapshots'
qsw_assert_contains "$SCRIPT" 'accept_snapshot_sequence || exit 0' 'stale notifier snapshots cannot overwrite newer recovery state'
qsw_assert_contains "$FINISHED" 'function updateDingState(previousState, timers)' 'completion delivery is deduplicated by timer identity'
qsw_assert_contains "$REMAINING" 'function enqueueLatestDispatch(pendingCommand, incomingCommand)' 'Background refreshes are coalesced before process dispatch'
qsw_assert_contains "$HISTORY" 'function preserveReplacementState(history, pendingEntries, snapshot)' 'History replacement preserves read and receipt state'
qsw_assert_contains "$DND" 'function pruneSuppressedIds(suppressedIds, trackedValues)' 'DND suppression cleanup is tracked-ID based'
qsw_assert_contains "$LIFECYCLE" 'function upsertSuppressedRecord(records, notification, now, timeout, resetDeadline)' 'DND expiry records are stable-ID upserts'

# Execute the production pure-JS helpers together, not isolated snippets.
node - "$ROOT" <<'NODE'
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const root = process.argv[2];
function load(relative) {
  const source = fs.readFileSync(path.join(root, relative), 'utf8')
    .split('\n').filter(line => !/^\s*\.(?:pragma|import)\b/.test(line)).join('\n');
  const context = vm.createContext({ console, Date, Math, JSON, Object, Array, Number, String, isFinite });
  vm.runInContext(source, context, { filename: relative });
  return context;
}
const Finished = load('js/timer/TimerFinishedNotification.js');
const Remaining = load('js/timer/TimerRemainingNotification.js');
const History = load('js/notifications/NotificationHistory.js');
const Dnd = load('js/notifications/NotificationDnd.js');
const Lifecycle = load('js/notifications/NotificationLifecycle.js');

// Two hundred simultaneous completions must remain exactly-once and FIFO.
const timers = Array.from({ length: 200 }, (_, i) => ({
  file: `/runtime/integrated/timer-${i}`,
  comment: `Timer ${i}`,
  timer: `00:${String(i % 60).padStart(2, '0')}`,
  color: '#abcdef',
  ding: 0
}));
let completion = Finished.updateDingState({}, timers);
assert.equal(completion.finished.length, 0);
const finishedItems = timers.map(item => ({ ...item, ding: 1 }));
completion = Finished.updateDingState(completion.state, finishedItems);
assert.equal(completion.finished.length, 200);
let popupQueue = [];
let popupCount = 0;
let systemCount = 0;
const expectedPopupFiles = [];
for (let i = 0; i < completion.finished.length; i++) {
  const mode = ['popup', 'system', 'both'][i % 3];
  const delivery = Finished.resolveCompletionDelivery(mode);
  if (delivery.popup) {
    popupCount++;
    expectedPopupFiles.push(completion.finished[i].file);
    popupQueue = Finished.enqueuePopup(popupQueue, {
      ...completion.finished[i],
      file: completion.finished[i].file,
      deliveryMode: delivery.mode
    });
  }
  if (delivery.system) systemCount++;
}
assert.equal(popupCount, 133);
assert.equal(systemCount, 133);
assert.equal(popupQueue.length, popupCount);
completion = Finished.updateDingState(completion.state, finishedItems);
assert.equal(completion.finished.length, 0, 'replayed completion snapshot must not redeliver ding');
let dequeued = 0;
while (popupQueue.length) {
  const next = Finished.dequeuePopup(popupQueue);
  assert.equal(next.entry.file, expectedPopupFiles[dequeued]);
  popupQueue = next.queue;
  dequeued++;
}
assert.equal(dequeued, popupCount);

// Repeated Background progress updates must preserve History and DND identity.
const ids = Array.from({ length: 200 }, (_, i) => `timer-notify-${i}`);
let history = ids.map((id, i) => ({ id, appName: 'Quickshell Widgets', summary: `Timer ${i}`,
  body: '00:10', receivedAt: i + 100, unread: i % 2 === 0 }));
let dndHistory = history.map(entry => ({ ...entry }));
let records = history.map(entry => ({ id: entry.id, notification: { id: entry.id },
  receivedAt: entry.receivedAt, expiresAt: 0 }));
let suppressedIds = Object.fromEntries(ids.map(id => [id, true]));
for (let tick = 1; tick <= 100; tick++) {
  const updates = ids.map((id, i) => History.preserveReplacementState(history, [], {
    id, appName: 'Quickshell Widgets', summary: `Timer ${i}`,
    body: `00:${String(10 - (tick % 10)).padStart(2, '0')}`,
    receivedAt: 1_000_000 + tick, unread: true
  }));
  history = History.upsertEntries(history, updates, 200);
  for (let i = 0; i < ids.length; i++) {
    const snapshot = Dnd.snapshot({ id: ids[i], appName: 'Quickshell Widgets',
      summary: `Timer ${i}`, body: `tick ${tick}` }, 2_000_000 + tick);
    dndHistory = Dnd.upsertTimerRemainingSnapshot(dndHistory, snapshot, 200);
    records = Lifecycle.upsertSuppressedRecord(records, { id: ids[i] }, 3_000_000 + tick, 0, false);
  }
}
assert.equal(history.length, 200);
assert.equal(dndHistory.length, 200);
assert.equal(records.length, 200);
for (let i = 0; i < ids.length; i++) {
  assert.equal(history[i].id, ids[i]);
  assert.equal(history[i].receivedAt, i + 100);
  assert.equal(history[i].unread, i % 2 === 0);
  assert.equal(dndHistory[i].id, ids[i]);
  assert.equal(dndHistory[i].receivedAt, i + 100);
  assert.equal(records[i].receivedAt, i + 100);
  assert.equal(records[i].expiresAt, 0);
}
const remainingTracked = ids.slice(50).map(id => ({ id }));
suppressedIds = Dnd.pruneSuppressedIds(suppressedIds, remainingTracked);
records = Dnd.pruneRecords(records, remainingTracked);
dndHistory = Dnd.pruneRecords(dndHistory, remainingTracked);
assert.equal(Object.keys(suppressedIds).length, 150);
assert.equal(records.length, 150);
assert.equal(dndHistory.length, 150);
assert.equal(Object.hasOwn(suppressedIds, ids[0]), false);
assert.equal(Object.hasOwn(suppressedIds, ids[199]), true);
assert.equal(history.length, 200, 'History remains independent of DND cleanup');

// Latest-only dispatch keeps one full snapshot behind the single QML worker.
let pending = [];
for (let i = 1; i <= 1000; i++) {
  const command = ['timer-notification', 'update', JSON.stringify([{ file: `timer-${i}` }]),
    'background', '', 'clockwise', 'shrink', 'left-to-right', '0', String(i), 'session'];
  const result = Remaining.enqueueLatestDispatch(pending, command);
  assert.equal(result.accepted, true);
  pending = result.pending;
}
assert.equal(pending.length, 11);
assert.equal(JSON.parse(pending[2])[0].file, 'timer-1000');
assert.equal(pending[9], '1000');
const invalid = Remaining.enqueueLatestDispatch(pending, null);
assert.equal(invalid.accepted, false);
assert.equal(invalid.pending[9], '1000');
console.log('Integrated Timer/Notifications JS stress: 200 completions, 20,000 progress replacements, 50-ID cleanup, 1,000 dispatch updates: PASS');
NODE

# Exercise the actual notifier over a complete multi-timer recovery cycle.
mock_dir="$(mktemp -d)"
trap 'rm -rf -- "$mock_dir"' EXIT
mkdir -p "$mock_dir/bin" "$mock_dir/runtime"
cat > "$mock_dir/bin/busctl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
if [[ " $* " == *' GetNameOwner '* ]]; then
    IFS= read -r owner < "$MOCK_OWNER_FILE"
    printf 's "%s"\n' "$owner"
else
    printf '%s %s\n' "$(cat "$MOCK_OWNER_FILE")" "$*" >> "$MOCK_BUS_LOG"
fi
MOCK
cat > "$mock_dir/bin/notify-send" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$MOCK_NOTIFY_LOG"
replace_id=""
for arg in "$@"; do case "$arg" in --replace-id=*) replace_id="${arg#*=}" ;; esac; done
if [[ -n "$replace_id" ]]; then
    printf '%s\n' "$replace_id"
else
    exec {counter_fd}>>"$MOCK_COUNTER_LOCK"
    flock -x "$counter_fd"
    current=1000
    [[ ! -r "$MOCK_COUNTER" ]] || IFS= read -r current < "$MOCK_COUNTER"
    current=$((current + 1))
    printf '%s\n' "$current" > "$MOCK_COUNTER.tmp.$$"
    mv -f -- "$MOCK_COUNTER.tmp.$$" "$MOCK_COUNTER"
    printf '%s\n' "$current"
fi
MOCK
chmod +x "$mock_dir/bin/busctl" "$mock_dir/bin/notify-send"
export PATH="$mock_dir/bin:$PATH"
export XDG_RUNTIME_DIR="$mock_dir/runtime"
export MOCK_OWNER_FILE="$mock_dir/owner"
export MOCK_BUS_LOG="$mock_dir/bus.log"
export MOCK_NOTIFY_LOG="$mock_dir/notify.log"
export MOCK_COUNTER="$mock_dir/counter"
export MOCK_COUNTER_LOCK="$mock_dir/counter.lock"
printf ':1.1969\n' > "$MOCK_OWNER_FILE"

make_snapshot() {
    local start="$1" end="$2"
    jq -cn --argjson start "$start" --argjson end "$end" \
      '[range($start; $end) as $i | {file:("/runtime/integrated/timer-" + ($i|tostring)),
        timer:("00:" + (($i % 60)|tostring)), comment:("Timer " + ($i|tostring)),
        duration_minutes:60, remaining_seconds:(3600 - $i), paused:0, ding:0, color:"#abcdef"}]'
}
full_snapshot="$(make_snapshot 0 24)"
"$SCRIPT" update "$full_snapshot" background '' clockwise shrink left-to-right 0 1 integrated-session
state_dir="$XDG_RUNTIME_DIR/quickshell-widgets"
state_count() { find "$state_dir" -maxdepth 1 -type f -name 'timer-remaining-notification.*.id' | wc -l | tr -d '[:space:]'; }
[[ "$(state_count)" == 24 ]] || { printf 'integrated recovery: expected 24 initial IDs, got %s\n' "$(state_count)" >&2; exit 1; }
initial_ids="$(find "$state_dir" -maxdepth 1 -type f -name 'timer-remaining-notification.*.id' -exec cat {} \; | sort -n)"
[[ "$(printf '%s\n' "$initial_ids" | sort -u | wc -l | tr -d '[:space:]')" == 24 ]] || { echo 'initial notification IDs are not unique' >&2; exit 1; }

# Server replacement invalidates all prior IDs and creates one fresh ID per timer.
printf ':1.1970\n' > "$MOCK_OWNER_FILE"
"$SCRIPT" update "$full_snapshot" background '' clockwise shrink left-to-right 0 2 integrated-session
replacement_ids="$(find "$state_dir" -maxdepth 1 -type f -name 'timer-remaining-notification.*.id' -exec cat {} \; | sort -n)"
[[ "$(state_count)" == 24 ]] || { echo 'server replacement changed the number of active timer IDs' >&2; exit 1; }
[[ "$(comm -12 <(printf '%s\n' "$initial_ids") <(printf '%s\n' "$replacement_ids") | wc -l | tr -d '[:space:]')" == 0 ]] || { echo 'old NotificationServer IDs survived owner replacement' >&2; exit 1; }
if [[ -r "$MOCK_BUS_LOG" ]]; then
    while IFS= read -r old_id; do
        if grep -F ':1.1970 ' "$MOCK_BUS_LOG" | grep -Fq "CloseNotification u $old_id"; then
            echo "old NotificationServer ID $old_id was closed against the replacement owner" >&2
            exit 1
        fi
    done <<< "$initial_ids"
fi

# Removing 50 timers closes only their IDs; stale sequence 2 cannot restore them.
partial_snapshot="$(make_snapshot 6 24)"
"$SCRIPT" update "$partial_snapshot" background '' clockwise shrink left-to-right 0 3 integrated-session
[[ "$(state_count)" == 18 ]] || { printf 'partial cleanup left %s IDs instead of 18\n' "$(state_count)" >&2; exit 1; }
notify_lines_before="$(wc -l < "$MOCK_NOTIFY_LOG" | tr -d '[:space:]')"
"$SCRIPT" update "$full_snapshot" background '' clockwise shrink left-to-right 0 2 integrated-session
[[ "$(state_count)" == 18 ]] || { echo 'stale snapshot resurrected removed timers' >&2; exit 1; }
[[ "$(wc -l < "$MOCK_NOTIFY_LOG" | tr -d '[:space:]')" == "$notify_lines_before" ]] || { echo 'stale snapshot reached notify-send' >&2; exit 1; }

# A valid empty snapshot closes the remaining active IDs exactly once.
"$SCRIPT" update '[]' background '' clockwise shrink left-to-right 0 4 integrated-session
[[ "$(state_count)" == 0 ]] || { printf 'empty final snapshot left %s IDs\n' "$(state_count)" >&2; exit 1; }
close_count="$(grep -c 'CloseNotification u ' "$MOCK_BUS_LOG" || true)"
[[ "$close_count" == 24 ]] || { printf 'expected exactly 24 per-timer closes, got %s\n' "$close_count" >&2; exit 1; }
[[ "$(grep -c -- '--hint=string:x-qsw-timer-style:background' "$MOCK_NOTIFY_LOG")" == 66 ]] || {
    printf 'expected 66 Background updates across recovery cycle, got %s\n' "$(grep -c -- '--hint=string:x-qsw-timer-style:background' "$MOCK_NOTIFY_LOG")" >&2; exit 1;
}

qsw_assert_delimiter_balance "$SUITE" 'integrated Timer/Notifications QML suite delimiters'
qsw_assert_delimiter_balance "$FINISHED" 'integrated finished timer helper delimiters'
qsw_assert_delimiter_balance "$HISTORY" 'integrated notification history helper delimiters'
qsw_assert_delimiter_balance "$DND" 'integrated DND helper delimiters'
qsw_assert_delimiter_balance "$LIFECYCLE" 'integrated notification lifecycle helper delimiters'
qsw_assert_contains "$CHECK" 'tests/notifications/test_notifications_timer_integrated_recovery.sh' 'integrated regression is registered in CHECK'
qsw_assert_contains "$CHECK" 'tests/infrastructure/test_notifications_timer_integrated_qml_suite.sh' 'integrated QML suite guard is registered in CHECK'
bash -n "$SCRIPT" "$ROOT/tests/notifications/test_notifications_timer_integrated_recovery.sh"
printf 'Integrated Timer/Notifications recovery: 24 live notifier IDs, 200-helper stress, server replacement, 6-ID pruning, stale replay rejection and final cleanup: PASS\n'
