#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
weather_pid=""
watchdog_pid=""
lock_holder_pid=""
fail() { printf 'Weather shutdown waiting lock: FAIL: %s\n' "$*" >&2; exit 1; }
cleanup() {
    if [[ -n "$weather_pid" ]]; then
        kill -TERM "$weather_pid" 2>/dev/null || true
        # On a regression, break every logged blocking flock helper so the
        # test can reap the worker and parent instead of leaking them.
        if [[ -s "$TMP/flock.pid" ]]; then
            while IFS= read -r child_pid; do
                kill -TERM "$child_pid" 2>/dev/null || true
            done < "$TMP/flock.pid"
        fi
        sleep 0.05
        kill -KILL "$weather_pid" 2>/dev/null || true
        wait "$weather_pid" 2>/dev/null || true
    fi
    [[ -n "$watchdog_pid" ]] && kill "$watchdog_pid" 2>/dev/null || true
    [[ -n "$lock_holder_pid" ]] && kill "$lock_holder_pid" 2>/dev/null || true
    rm -rf -- "$TMP"
}
trap cleanup EXIT

mkdir -p "$TMP/bin" "$TMP/config" "$TMP/data" "$TMP/state" "$TMP/cache/weather" "$TMP/home" "$TMP/runtime"
printf '%s\n' '{"weatherToken":"test-token"}' > "$TMP/config/secrets.json"
real_jq="$(command -v jq)"
real_flock="$(command -v flock)"
cat > "$TMP/bin/jq" <<'MOCK_JQ'
#!/usr/bin/env bash
if [[ " $* " == *' -rs '* ]]; then
    printf 'test-token'
    exit 0
fi
exec "$WEATHER_TEST_REAL_JQ" "$@"
MOCK_JQ
cat > "$TMP/bin/flock" <<'MOCK_FLOCK'
#!/usr/bin/env bash
printf '%s\n' "$BASHPID" >> "$WEATHER_TEST_FLOCK_PID_FILE"
[[ "${WEATHER_TEST_FLOCK_FAIL:-0}" != 1 ]] || exit 42
exec "$WEATHER_TEST_REAL_FLOCK" "$@"
MOCK_FLOCK
chmod +x "$TMP/bin/jq" "$TMP/bin/flock"

export HOME="$TMP/home"
export QS_PROJECT_DIR="$ROOT" QS_CONFIG_DIR="$TMP/config" QS_DATA_DIR="$TMP/data"
export QS_STATE_DIR="$TMP/state" QS_CACHE_DIR="$TMP/cache" XDG_RUNTIME_DIR="$TMP/runtime"
export TMPDIR="$TMP" PATH="$TMP/bin:$PATH"
export WEATHER_TEST_REAL_JQ="$real_jq" WEATHER_TEST_REAL_FLOCK="$real_flock"
export WEATHER_TEST_FLOCK_PID_FILE="$TMP/flock.pid"

lock_file="$TMP/cache/weather/now_.json.lock"
mkdir -p "${lock_file%/*}"
bash -c 'exec 8>>"$1"; "$2" -x 8; exec sleep 30' _ "$lock_file" "$real_flock" &
lock_holder_pid=$!
for _ in {1..100}; do
    if ! "$real_flock" -n "$lock_file" -c true 2>/dev/null; then
        break
    fi
    sleep 0.01
done
"$real_flock" -n "$lock_file" -c true 2>/dev/null && fail 'test lock holder did not acquire the cache lock'

"$ROOT/scripts/weather" now --force > "$TMP/output" 2> "$TMP/error" &
weather_pid=$!
for _ in {1..200}; do
    [[ -s "$TMP/flock.pid" ]] && break
    sleep 0.01
done
[[ -s "$TMP/flock.pid" ]] || fail 'weather worker never attempted the cache lock'
for _ in {1..200}; do
    [[ "$(wc -l < "$TMP/flock.pid")" -ge 2 ]] && break
    sleep 0.01
done
[[ "$(wc -l < "$TMP/flock.pid")" -ge 2 ]] || fail 'weather worker used a blocking flock instead of non-blocking retry'

# Bound the test itself: a blocking flock regression would otherwise hang CI.
(
    sleep 2
    if kill -0 "$weather_pid" 2>/dev/null; then
        : > "$TMP/watchdog-fired"
        kill -TERM "$weather_pid" 2>/dev/null || true
    fi
) &
watchdog_pid=$!
kill -TERM "$weather_pid"

if wait "$weather_pid"; then
    fail 'weather entry point ignored SIGTERM while waiting for the lock'
else
    status=$?
    [[ "$status" -eq 143 ]] || fail "entry point exited with $status instead of 143"
fi
weather_pid=""
kill "$watchdog_pid" 2>/dev/null || true
wait "$watchdog_pid" 2>/dev/null || true
watchdog_pid=""
[[ ! -e "$TMP/watchdog-fired" ]] || fail 'shutdown waited too long for a held cache lock'
while IFS= read -r child_pid; do
    if kill -0 "$child_pid" 2>/dev/null; then
        fail "flock helper $child_pid survived shutdown"
    fi
done < "$TMP/flock.pid"
kill "$lock_holder_pid" 2>/dev/null || true
wait "$lock_holder_pid" 2>/dev/null || true
lock_holder_pid=""

# A genuine flock error is not a lock conflict: it must fail immediately rather
# than being mistaken for contention and retried forever.
: > "$TMP/flock.pid"
export WEATHER_TEST_FLOCK_FAIL=1
if timeout --signal=TERM --kill-after=1s 2 "$ROOT/scripts/weather" now --force > "$TMP/error-output" 2> "$TMP/error-stderr"; then
    fail 'weather ignored a flock helper failure'
else
    status=$?
    [[ "$status" -eq 42 ]] || fail "flock helper failure returned $status instead of 42"
fi
[[ "$(wc -l < "$TMP/flock.pid")" -eq 1 ]] || fail 'flock helper error was retried as lock contention'

printf 'Weather shutdown waiting lock: interruptible contention and non-contention errors: OK\n'
