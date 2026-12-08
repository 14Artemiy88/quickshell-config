#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SERVICE="$ROOT/services/CalendarNotes.qml"
CLOCK="$ROOT/js/calendar/CalendarDateClock.js"
SUITE="$ROOT/tests/qml/calendar/date_refresh.qml"
CHECK="$ROOT/CHECK.sh"

for file in "$SERVICE" "$CLOCK" "$SUITE"; do
  [[ -s "$file" ]] || { printf 'Calendar date refresh: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$SERVICE" 'import "../js/calendar/CalendarDateClock.js" as CalendarDateClock' 'CalendarNotes imports the local-date helper'
qsw_assert_contains "$SERVICE" 'function refreshNow()' 'CalendarNotes exposes a single date refresh path'
qsw_assert_contains "$SERVICE" 'CalendarDateClock.shouldRefreshDate(root.now, current)' 'the service only publishes an actual local-day change'
qsw_assert_contains "$SERVICE" 'target: Qt.application' 'the service observes application lifecycle changes'
qsw_assert_contains "$SERVICE" 'function onStateChanged() { root.refreshNow() }' 'application-state transitions immediately refresh the date'
qsw_assert_contains "$SERVICE" 'Component.onCompleted: {' 'the singleton initializes shared state on creation'
qsw_assert_contains "$SERVICE" 'root.refreshNow()' 'the singleton validates the current date on creation'
qsw_assert_contains "$SERVICE" 'interval: 60000' 'a low-cost clock-change fallback remains enabled'
qsw_assert_contains "$SERVICE" 'onTriggered: root.refreshNow()' 'the fallback uses the shared refresh path'
qsw_assert_not_contains "$SERVICE" 'onTriggered: root.now = new Date()' 'the timer does not bypass date-change filtering'
qsw_assert_contains "$CLOCK" 'function localDateKey(value)' 'local calendar date formatting is centralized'
qsw_assert_contains "$CLOCK" 'function shouldRefreshDate(previous, current)' 'date refresh is based on local calendar-day identity'
qsw_assert_contains "$SUITE" 'Test.finish("calendar-date-refresh", 4)' 'the QML suite has its expected result marker'

node - "$CLOCK" <<'NODE'
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
const source = fs.readFileSync(process.argv[2], 'utf8').replace(/^\.pragma library\s*/, '');
const api = {};
vm.createContext(api);
vm.runInContext(source + '\nthis.api = { localDateKey, shouldRefreshDate };', api);
const clock = api.api;
const local = (year, month, day, hour, minute) => new Date(year, month - 1, day, hour || 0, minute || 0, 0, 0);
assert.strictEqual(clock.localDateKey(local(2026, 12, 4, 9, 59)), '2026-12-04', 'local date key is zero-padded');
assert.strictEqual(clock.shouldRefreshDate(local(2026, 12, 4, 23, 59), local(2026, 12, 4, 23, 59, 59)), false, 'time changes within a day do not force a calendar refresh');
assert.strictEqual(clock.shouldRefreshDate(local(2026, 12, 4, 23, 59), local(2026, 12, 5, 0, 0)), true, 'the local midnight boundary refreshes the day');
assert.strictEqual(clock.shouldRefreshDate(local(2026, 1, 31, 23, 59), local(2026, 2, 1, 0, 0)), true, 'month rollover is detected');
assert.strictEqual(clock.shouldRefreshDate(local(2026, 12, 31, 23, 59), local(2027, 1, 1, 0, 0)), true, 'year rollover is detected');
assert.strictEqual(clock.shouldRefreshDate(local(2028, 2, 28, 23, 59), local(2028, 2, 29, 0, 0)), true, 'leap day is handled by local date arithmetic');
assert.strictEqual(clock.shouldRefreshDate(local(2028, 2, 29, 23, 59), local(2028, 3, 1, 0, 0)), true, 'leap-day exit is detected');
assert.strictEqual(clock.shouldRefreshDate(new Date(NaN), local(2026, 12, 4)), true, 'invalid previous clock state is recovered');
assert.strictEqual(clock.shouldRefreshDate(local(2026, 12, 4), new Date(NaN)), false, 'invalid current clock state is ignored');
console.log('Calendar date refresh behavior: 9 assertions, OK');
NODE

registered="$(grep -Fxc 'run_test "$ROOT/tests/calendar/test_calendar_date_refresh.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Calendar date refresh behavior test must be registered exactly once' >&2; exit 1; }
echo 'Calendar date refresh: OK'
