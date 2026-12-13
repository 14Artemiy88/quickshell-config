#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WATCHDOG="$ROOT/scripts/notification-server-watchdog"
SHELL_QML="$ROOT/shell.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$WATCHDOG" ]] || { printf 'NotificationServer watchdog is missing or not executable\n' >&2; exit 1; }
bash -n "$WATCHDOG"
qsw_assert_contains "$SHELL_QML" 'scripts/notification-server-watchdog' 'NotificationServer loader starts its detached recovery watchdog'
qsw_assert_contains "$SHELL_QML" 'String(Quickshell.processId)' 'watchdog is bound to the current Quickshell process'
qsw_assert_contains "$WATCHDOG" 'GetConnectionUnixProcessID' 'watchdog identifies the process currently owning NotificationServer'
qsw_assert_contains "$WATCHDOG" 'initial NotificationServer ownership was not confirmed' 'watchdog does not fight an external notification daemon at startup'
qsw_assert_contains "$WATCHDOG" 'restarting this Quickshell instance' 'watchdog restarts only after stable ownership loss'
qsw_assert_contains "$WATCHDOG" 'read_process_identity' 'watchdog protects against PID reuse and zombie processes before terminating a process'
qsw_assert_contains "$WATCHDOG" 'exec -a "$process_argv0" "$process_exe"' 'restart preserves the original executable and argument vector'

mock_dir="$(mktemp -d)"
trap 'cleanup; rm -rf -- "$mock_dir"' EXIT
real_readlink="$(command -v readlink)"
real_sed="$(command -v sed)"
mkdir -p "$mock_dir/bin" "$mock_dir/runtime" "$mock_dir/work"
printf 'up\n' > "$mock_dir/bus-state"
printf '0\n' > "$mock_dir/owner-pid"
printf ':1.700\n' > "$mock_dir/owner-name"

cat > "$mock_dir/bin/busctl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$MOCK_BUS_CALL_LOG"
[[ "$(cat "$MOCK_BUS_STATE")" == up ]] || exit 1
case " $* " in
    *" GetId "*) printf 's "mock-session-bus-id"\n' ;;
    *" GetNameOwner "*)
        owner="$(cat "$MOCK_OWNER_NAME")"
        [[ "$owner" != none ]] || exit 1
        printf 's "%s"\n' "$owner"
        ;;
    *" GetConnectionUnixProcessID "*) printf 'u %s\n' "$(cat "$MOCK_OWNER_PID")" ;;
    *) exit 2 ;;
esac
MOCK
chmod +x "$mock_dir/bin/busctl"

# Count helpers whose repeated invocation the hot path should avoid.
cat > "$mock_dir/bin/readlink" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$MOCK_READLINK_LOG"
exec "$REAL_READLINK" "$@"
MOCK
chmod +x "$mock_dir/bin/readlink"
cat > "$mock_dir/bin/sed" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$MOCK_SED_LOG"
exec "$REAL_SED" "$@"
MOCK
chmod +x "$mock_dir/bin/sed"

# Prevent host D-Bus clients from bypassing the simulated bus outage. This
# phase deliberately exercises busctl; gdbus/qdbus are covered separately.
for utility in gdbus qdbus qdbus6; do
    cat > "$mock_dir/bin/$utility" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s %s\n' "${0##*/}" "$*" >> "$MOCK_ALT_BUS_CALL_LOG"
exit 1
MOCK
    chmod +x "$mock_dir/bin/$utility"
done

cat > "$mock_dir/fake-quickshell.sh" <<'FAKE'
#!/usr/bin/env bash
set -euo pipefail
printf '%s|%s|%s\n' "$$" "$PWD" "$*" >> "$FAKE_START_LOG"
trap 'exit 0' TERM INT
while :; do sleep 0.05; done
FAKE
chmod +x "$mock_dir/fake-quickshell.sh"

export PATH="$mock_dir/bin:$PATH"
export XDG_RUNTIME_DIR="$mock_dir/runtime"
export MOCK_BUS_STATE="$mock_dir/bus-state"
export MOCK_OWNER_PID="$mock_dir/owner-pid"
export MOCK_OWNER_NAME="$mock_dir/owner-name"
export MOCK_BUS_CALL_LOG="$mock_dir/bus-calls.log"
export MOCK_READLINK_LOG="$mock_dir/readlink-calls.log"
export MOCK_SED_LOG="$mock_dir/sed-calls.log"
export MOCK_ALT_BUS_CALL_LOG="$mock_dir/alternative-bus-calls.log"
REAL_READLINK="$real_readlink"
REAL_SED="$real_sed"
export REAL_READLINK REAL_SED
export FAKE_START_LOG="$mock_dir/fake-start.log"
: > "$FAKE_START_LOG"
: > "$MOCK_BUS_CALL_LOG"
: > "$MOCK_READLINK_LOG"
: > "$MOCK_SED_LOG"
: > "$MOCK_ALT_BUS_CALL_LOG"

cleanup() {
    local pid="${watchdog_pid:-}"
    if [[ -n "$pid" ]]; then
        kill "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
    fi
    local target="${target_pid:-}"
    if [[ -n "$target" ]]; then
        kill "$target" 2>/dev/null || true
        wait "$target" 2>/dev/null || true
    fi
    local target2="${target_pid2:-}"
    if [[ -n "$target2" ]]; then
        kill "$target2" 2>/dev/null || true
        wait "$target2" 2>/dev/null || true
    fi
    local target3="${target_pid3:-}"
    if [[ -n "$target3" ]]; then
        kill "$target3" 2>/dev/null || true
        wait "$target3" 2>/dev/null || true
    fi
    local target4="${target_pid4:-}"
    if [[ -n "$target4" ]]; then
        kill "$target4" 2>/dev/null || true
        wait "$target4" 2>/dev/null || true
    fi
    local watcher3="${intentional_watchdog_pid:-}"
    if [[ -n "$watcher3" ]]; then
        kill "$watcher3" 2>/dev/null || true
        wait "$watcher3" 2>/dev/null || true
    fi
    local watcher4="${gdbus_watchdog_pid:-}"
    if [[ -n "$watcher4" ]]; then
        kill "$watcher4" 2>/dev/null || true
        wait "$watcher4" 2>/dev/null || true
    fi
    local target_gdbus="${target_pid_gdbus:-}"
    if [[ -n "$target_gdbus" ]]; then
        kill "$target_gdbus" 2>/dev/null || true
        wait "$target_gdbus" 2>/dev/null || true
    fi
}

start_fake_quickshell() {
    (
        cd "$mock_dir/work"
        exec /bin/bash "$mock_dir/fake-quickshell.sh" --config test-profile --custom-flag
    ) &
    target_pid=$!
    for _ in {1..50}; do
        [[ -s "$FAKE_START_LOG" ]] && break
        sleep 0.02
    done
    kill -0 "$target_pid" 2>/dev/null || { printf 'fake Quickshell process did not start\n' >&2; exit 1; }
}

start_fake_quickshell
printf '%s\n' "$target_pid" > "$MOCK_OWNER_PID"
QSW_WATCHDOG_INTERVAL=0.05 QSW_WATCHDOG_STARTUP_ATTEMPTS=20 QSW_WATCHDOG_MISMATCH_LIMIT=3 \
    "$WATCHDOG" "$target_pid" > "$mock_dir/watchdog.log" 2>&1 &
watchdog_pid=$!
sleep 0.15
grep -Fq 'monitoring D-Bus ownership' "$mock_dir/watchdog.log" || {
    printf 'watchdog did not enter the ownership-monitoring loop\n' >&2
    cat "$mock_dir/watchdog.log" >&2 || true
    exit 1
}
readlink_calls="$(wc -l < "$MOCK_READLINK_LOG" | tr -d '[:space:]')"
[[ "$readlink_calls" == 3 ]] || {
    printf 'watchdog should resolve exe/cwd once and recheck executable once before monitoring (got %s readlink calls)\n' "$readlink_calls" >&2
    cat "$MOCK_READLINK_LOG" >&2 || true
    exit 1
}
[[ ! -s "$MOCK_SED_LOG" ]] || {
    printf 'watchdog unexpectedly launched sed while parsing busctl replies\n' >&2
    cat "$MOCK_SED_LOG" >&2 || true
    exit 1
}
if grep -Fq 'GetId' "$MOCK_BUS_CALL_LOG"; then
    printf 'watchdog performed a redundant D-Bus GetId call while owner/PID lookup was successful\n' >&2
    cat "$MOCK_BUS_CALL_LOG" >&2 || true
    exit 1
fi

# A brief D-Bus outage followed by restoration of the same server owner must
# not restart a healthy Quickshell process.
printf 'down\n' > "$MOCK_BUS_STATE"
# Synchronize on the failed owner lookup's reachability probe instead of
# relying on a fixed sleep that may miss the poll under host scheduling load.
for _ in {1..100}; do
    grep -Fq 'GetId' "$MOCK_BUS_CALL_LOG" && break
    sleep 0.02
done
grep -Fq 'GetId' "$MOCK_BUS_CALL_LOG" || {
    printf 'watchdog did not verify bus reachability after a failed owner lookup\n' >&2
    cat "$MOCK_BUS_CALL_LOG" >&2 || true
    exit 1
}
printf 'up\n' > "$MOCK_BUS_STATE"
printf '%s\n' "$target_pid" > "$MOCK_OWNER_PID"
sleep 0.18
[[ "$(wc -l < "$MOCK_READLINK_LOG" | tr -d '[:space:]')" == 3 ]] || {
    printf 'watchdog repeated readlink during ordinary monitoring instead of checking only process start time\n' >&2
    cat "$MOCK_READLINK_LOG" >&2 || true
    exit 1
}
[[ "$(wc -l < "$FAKE_START_LOG" | tr -d '[:space:]')" == 1 ]] || {
    printf 'watchdog restarted Quickshell after a transient bus outage with restored ownership\n' >&2
    exit 1
}
kill -0 "$target_pid" 2>/dev/null || { printf 'original Quickshell process did not survive transient bus outage\n' >&2; exit 1; }

# One short ownership mismatch is treated as a handover race, not a reason to
# restart the process. Restoring the original owner resets the mismatch count.
printf '999999\n' > "$MOCK_OWNER_PID"
sleep 0.06
printf '%s\n' "$target_pid" > "$MOCK_OWNER_PID"
sleep 0.12
[[ "$(wc -l < "$FAKE_START_LOG" | tr -d '[:space:]')" == 1 ]] || {
    printf 'watchdog restarted Quickshell after a transient notification-owner mismatch\n' >&2
    exit 1
}

# A sustained owner change after the bus is healthy requires a new process,
# because NotificationServer is a process-wide singleton and a QML reload
# cannot recreate its D-Bus connection.
printf '999999\n' > "$MOCK_OWNER_PID"
printf 'none\n' > "$MOCK_OWNER_NAME"
for _ in {1..100}; do
    [[ "$(wc -l < "$FAKE_START_LOG" | tr -d '[:space:]')" -ge 2 ]] && break
    sleep 0.05
done
[[ "$(wc -l < "$FAKE_START_LOG" | tr -d '[:space:]')" == 2 ]] || {
    printf 'watchdog did not restart Quickshell after sustained NotificationServer owner loss\n' >&2
    cat "$mock_dir/watchdog.log" >&2 || true
    exit 1
}
restarted_pid="$(tail -n 1 "$FAKE_START_LOG" | cut -d'|' -f1)"
restarted_cwd="$(tail -n 1 "$FAKE_START_LOG" | cut -d'|' -f2)"
restarted_args="$(tail -n 1 "$FAKE_START_LOG" | cut -d'|' -f3-)"
[[ "$restarted_pid" == "$watchdog_pid" ]] || { printf 'watchdog did not exec the preserved process slot\n' >&2; exit 1; }
[[ "$restarted_cwd" == "$mock_dir/work" ]] || { printf 'restart did not preserve the original working directory\n' >&2; exit 1; }
[[ "$restarted_args" == '--config test-profile --custom-flag' ]] || { printf 'restart did not preserve the original command arguments\n' >&2; exit 1; }
kill -0 "$restarted_pid" 2>/dev/null || { printf 'restarted fake Quickshell process is not alive\n' >&2; exit 1; }

# If NotificationServer ownership was never acquired initially, the watchdog
# must leave the existing process alone instead of entering a restart loop.
(
    cd "$mock_dir/work"
    exec /bin/bash "$mock_dir/fake-quickshell.sh" --config external-owner-test
) &
target_pid2=$!
printf '777777\n' > "$MOCK_OWNER_PID"
QSW_WATCHDOG_INTERVAL=0.03 QSW_WATCHDOG_STARTUP_ATTEMPTS=3 QSW_WATCHDOG_MISMATCH_LIMIT=2 \
    "$WATCHDOG" "$target_pid2" > "$mock_dir/startup-watchdog.log" 2>&1 &
startup_watchdog_pid=$!
wait "$startup_watchdog_pid" || true
kill -0 "$target_pid2" 2>/dev/null || { printf 'watchdog touched a process that never owned NotificationServer\n' >&2; exit 1; }
grep -Fq 'initial NotificationServer ownership was not confirmed' "$mock_dir/startup-watchdog.log" || {
    printf 'watchdog did not report the safe startup exit\n' >&2
    exit 1
}

# An intentional Quickshell exit must remain an exit. The detached watchdog
# observes the original process identity and must not resurrect a stopped shell.
(
    cd "$mock_dir/work"
    exec /bin/bash "$mock_dir/fake-quickshell.sh" --config intentional-exit-test
) &
target_pid3=$!
# Wait for the fake process to write its start record, then make it the owner.
for _ in {1..50}; do
    [[ "$(wc -l < "$FAKE_START_LOG" | tr -d '[:space:]')" -ge 4 ]] && break
    sleep 0.02
done
printf '%s\n' "$target_pid3" > "$MOCK_OWNER_PID"
QSW_WATCHDOG_INTERVAL=0.03 QSW_WATCHDOG_STARTUP_ATTEMPTS=20 QSW_WATCHDOG_MISMATCH_LIMIT=2 \
    "$WATCHDOG" "$target_pid3" > "$mock_dir/intentional-exit-watchdog.log" 2>&1 &
intentional_watchdog_pid=$!
sleep 0.12
kill -TERM "$target_pid3" 2>/dev/null || true
wait "$target_pid3" 2>/dev/null || true
for _ in {1..50}; do
    kill -0 "$intentional_watchdog_pid" 2>/dev/null || break
    sleep 0.02
done
if kill -0 "$intentional_watchdog_pid" 2>/dev/null; then
    printf 'watchdog did not exit after an intentional Quickshell shutdown\n' >&2
    exit 1
fi
wait "$intentional_watchdog_pid" 2>/dev/null || true
[[ "$(wc -l < "$FAKE_START_LOG" | tr -d '[:space:]')" == 4 ]] || {
    printf 'watchdog resurrected Quickshell after an intentional shutdown\n' >&2
    exit 1
}

# Exercise the gdbus fallback's tuple parsing without busctl in PATH.
mkdir -p "$mock_dir/gdbus-only-bin" "$mock_dir/runtime-gdbus"
for utility in bash mkdir flock readlink sleep; do
    ln -s "$(command -v "$utility")" "$mock_dir/gdbus-only-bin/$utility"
done
printf ':1.700\n' > "$MOCK_OWNER_NAME"
cat > "$mock_dir/gdbus-only-bin/gdbus" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
case "$*" in
    *GetNameOwner*)
        IFS= read -r owner < "$MOCK_OWNER_NAME"
        [[ "$owner" != none ]] || exit 1
        printf "('%s',)\n" "$owner"
        ;;
    *GetConnectionUnixProcessID*)
        IFS= read -r server_pid < "$MOCK_OWNER_PID"
        printf '(uint32 %s,)\n' "$server_pid"
        ;;
    *GetId*) printf "('mock-session-bus',)\n" ;;
    *) exit 2 ;;
esac
MOCK
chmod +x "$mock_dir/gdbus-only-bin/gdbus"
(
    cd "$mock_dir/work"
    exec /bin/bash "$mock_dir/fake-quickshell.sh" --config gdbus-fallback-test
) &
target_pid_gdbus=$!
for _ in {1..50}; do
    grep -Fq "${target_pid_gdbus}|" "$FAKE_START_LOG" && break
    sleep 0.02
done
printf '%s\n' "$target_pid_gdbus" > "$MOCK_OWNER_PID"
PATH="$mock_dir/gdbus-only-bin" XDG_RUNTIME_DIR="$mock_dir/runtime-gdbus" \
    QSW_WATCHDOG_INTERVAL=0.03 QSW_WATCHDOG_STARTUP_ATTEMPTS=20 \
    "$WATCHDOG" "$target_pid_gdbus" > "$mock_dir/gdbus-watchdog.log" 2>&1 &
gdbus_watchdog_pid=$!
for _ in {1..100}; do
    grep -Fq 'monitoring D-Bus ownership' "$mock_dir/gdbus-watchdog.log" && break
    sleep 0.02
done
grep -Fq 'monitoring D-Bus ownership' "$mock_dir/gdbus-watchdog.log" || {
    printf 'watchdog failed to parse standard gdbus owner/PID replies\n' >&2
    cat "$mock_dir/gdbus-watchdog.log" >&2 || true
    exit 1
}
kill -TERM "$target_pid_gdbus" 2>/dev/null || true
wait "$target_pid_gdbus" 2>/dev/null || true
for _ in {1..50}; do
    kill -0 "$gdbus_watchdog_pid" 2>/dev/null || break
    sleep 0.02
done
if kill -0 "$gdbus_watchdog_pid" 2>/dev/null; then
    printf 'gdbus watchdog did not stop after intentional target shutdown\n' >&2
    exit 1
fi
wait "$gdbus_watchdog_pid" 2>/dev/null || true

# A minimal host without any D-Bus query tool must disable monitoring cleanly
# instead of trying to call an unavailable logger or terminating Quickshell.
mkdir -p "$mock_dir/no-dbus-bin"
for utility in mkdir flock readlink; do
    ln -s "$(command -v "$utility")" "$mock_dir/no-dbus-bin/$utility"
done
(
    cd "$mock_dir/work"
    exec /bin/bash "$mock_dir/fake-quickshell.sh" --config no-dbus-tools-test
) &
target_pid4=$!
for _ in {1..50}; do
    [[ "$(wc -l < "$FAKE_START_LOG" | tr -d '[:space:]')" -ge 5 ]] && break
    sleep 0.02
done
PATH="$mock_dir/no-dbus-bin" XDG_RUNTIME_DIR="$mock_dir/runtime-no-dbus" \
    /bin/bash "$WATCHDOG" "$target_pid4" > "$mock_dir/no-dbus-watchdog.log" 2>&1
kill -0 "$target_pid4" 2>/dev/null || { printf 'watchdog touched Quickshell when no D-Bus query tool was available\n' >&2; exit 1; }
grep -Fq 'no D-Bus query tool is available' "$mock_dir/no-dbus-watchdog.log" || {
    printf 'watchdog did not report the missing D-Bus query tool safely\n' >&2
    exit 1
}

registered="$(grep -Fxc 'run_test "$ROOT/tests/notifications/test_notifications_dbus_reconnect_watchdog.sh"' "$CHECK" || true)"
[[ "$registered" == 1 ]] || { printf 'D-Bus reconnect watchdog test must be registered exactly once\n' >&2; exit 1; }

printf 'NotificationServer D-Bus disconnect recovery watchdog: PASS\n'
