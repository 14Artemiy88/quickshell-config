#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PROBE="$ROOT/scripts/check_session_bus"
SHELL_QML="$ROOT/shell.qml"
LIFECYCLE_TEST="$ROOT/tests/notifications/test_notifications_server_lifecycle.sh"
CHECK="$ROOT/CHECK.sh"

[[ -x "$PROBE" ]] || { echo 'D-Bus readiness probe must be executable' >&2; exit 1; }
TMP="$(mktemp -d "${TMPDIR:-/tmp}/qsw-dbus-readiness.XXXXXX")"
trap 'rm -rf -- "$TMP"' EXIT

cat > "$TMP/fake-dbus-send" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$@" > "${DBUS_PROBE_ARGS_FILE:?}"
exit "${DBUS_PROBE_EXIT:-0}"
MOCK
chmod +x "$TMP/fake-dbus-send"
ARGS_FILE="$TMP/args"
DBUS_SEND_BIN="$TMP/fake-dbus-send" BUSCTL_BIN=missing-busctl DBUS_PROBE_ARGS_FILE="$ARGS_FILE" "$PROBE"
grep -Fxq -- '--session' "$ARGS_FILE" || { echo 'dbus-send probe did not target the session bus' >&2; exit 1; }
grep -Fxq -- '--reply-timeout=1000' "$ARGS_FILE" || { echo 'dbus-send probe is missing a bounded reply timeout' >&2; exit 1; }
grep -Fxq -- 'org.freedesktop.DBus.ListNames' "$ARGS_FILE" || { echo 'dbus-send probe did not make a real bus method call' >&2; exit 1; }

set +e
DBUS_SEND_BIN="$TMP/fake-dbus-send" BUSCTL_BIN=missing-busctl DBUS_PROBE_ARGS_FILE="$ARGS_FILE" DBUS_PROBE_EXIT=1 "$PROBE"
status=$?
set -e
[[ "$status" -eq 1 ]] || { echo "dbus-send failure status was not propagated (got $status)" >&2; exit 1; }

cat > "$TMP/fake-busctl" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$@" > "${DBUS_PROBE_ARGS_FILE:?}"
exit "${DBUS_PROBE_EXIT:-0}"
MOCK
chmod +x "$TMP/fake-busctl"
DBUS_SEND_BIN=missing-dbus-send BUSCTL_BIN="$TMP/fake-busctl" DBUS_PROBE_ARGS_FILE="$ARGS_FILE" "$PROBE"
grep -Fxq -- '--user' "$ARGS_FILE" || { echo 'busctl fallback did not target the user bus' >&2; exit 1; }
grep -Fxq -- 'list' "$ARGS_FILE" || { echo 'busctl fallback did not query the bus' >&2; exit 1; }

set +e
DBUS_SEND_BIN=missing-dbus-send BUSCTL_BIN=missing-busctl "$PROBE"
status=$?
set -e
[[ "$status" -eq 127 ]] || { echo "missing probe tools must return 127 (got $status)" >&2; exit 1; }

qsw_assert_contains "$SHELL_QML" 'property bool notificationSessionBusReady: false' 'NotificationServer bridge starts in a not-ready state'
qsw_assert_contains "$SHELL_QML" 'command: [Quickshell.shellDir + "/scripts/check_session_bus"]' 'shell probes session-bus readiness before constructing the bridge'
qsw_assert_contains "$SHELL_QML" 'property int notificationSessionBusRetryDelay: 1000' 'session-bus probing starts with an immediate one-second retry backoff' 
qsw_assert_contains "$SHELL_QML" 'readonly property int notificationSessionBusMaxRetryDelay: 30000' 'session-bus retry backoff is bounded at thirty seconds'
qsw_assert_contains "$SHELL_QML" 'interval: 1000' 'session-bus retry timer starts with an immediate one-second delay'
qsw_assert_contains "$SHELL_QML" 'notificationSessionBusRetryTimer.interval = shell.notificationSessionBusRetryDelay' 'each failed probe applies the current backoff delay before restarting'
qsw_assert_contains "$SHELL_QML" 'repeat: false' 'session-bus retries use a single-shot timer'
qsw_assert_contains "$SHELL_QML" 'notificationSessionBusRetryTimer.restart()' 'failed readiness probes schedule one bounded retry'
qsw_assert_contains "$SHELL_QML" 'notificationSessionBusRetryTimer.stop()' 'successful readiness probe stops all further retries'
qsw_assert_contains "$SHELL_QML" 'active: Settings.loaded && shell.notificationSessionBusReady' 'NotificationServer Loader waits for a successful bus probe'
qsw_assert_contains "$SHELL_QML" 'exitCode === 127' 'missing probe utilities are reported once'
qsw_assert_delimiter_balance "$SHELL_QML" 'ShellRoot startup QML delimiters'
qsw_assert_delimiter_balance "$ROOT/tests/qml/notifications/notification_lifecycle.qml" 'notification lifecycle test QML delimiters'
qsw_assert_contains "$CHECK" 'test_notifications_dbus_readiness.sh' 'D-Bus readiness test is registered'
[[ "$(grep -Fxc 'run_test "$ROOT/tests/notifications/test_notifications_dbus_readiness.sh"' "$CHECK" || true)" -eq 1 ]] || {
    echo 'D-Bus readiness test must be registered exactly once' >&2; exit 1;
}

if command -v dbus-run-session >/dev/null 2>&1; then
    DBUS_SEND_BIN=dbus-send BUSCTL_BIN=busctl dbus-run-session -- "$PROBE"
    echo 'Temporary D-Bus session roundtrip: PASS'
else
    echo 'SKIP: dbus-run-session is unavailable; real bus roundtrip not executed'
fi

bash -n "$PROBE" "$ROOT/tests/notifications/test_notifications_dbus_readiness.sh"
echo 'Notification session-bus readiness probe and startup gating: PASS'
