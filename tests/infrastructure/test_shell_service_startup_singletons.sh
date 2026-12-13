#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

SHELL_QML="$ROOT/shell.qml"
SETTINGS_QML="$ROOT/Settings.qml"
HOTKEY_MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"

# Session-level services must have one owner in the ShellRoot. Module surfaces
# consume these shared sources rather than constructing independent pollers.
qsw_assert_regex_count "$SHELL_QML" '^[[:space:]]*Clock[[:space:]]*\{' 1 'single shared Clock instance'
qsw_assert_regex_count "$SHELL_QML" '^[[:space:]]*SystemMonitor[[:space:]]*\{' 1 'single shared SystemMonitor instance'
qsw_assert_regex_count "$SHELL_QML" '^[[:space:]]*Loader[[:space:]]*\{' 3 'only the expected notifications, weather and launcher loaders'
qsw_assert_regex_count "$SHELL_QML" '^[[:space:]]*Player[[:space:]]*\{' 1 'single Player component instance'
qsw_assert_regex_count "$SHELL_QML" '^[[:space:]]*MopidyComponents\.Mopidy[[:space:]]*\{' 1 'single Mopidy component instance'
qsw_assert_regex_count "$SHELL_QML" '^[[:space:]]*HotkeyManager[[:space:]]*\{' 1 'single HotkeyManager instance'
qsw_assert_regex_count "$SHELL_QML" '^[[:space:]]*Process[[:space:]]*\{' 3 'only storage cleanup, notification D-Bus probe and focused-output shell-level Process objects'
qsw_assert_contains "$SHELL_QML" 'id: notificationSessionBusProbe' 'notification session-bus readiness has one shared probe process'
qsw_assert_contains "$SHELL_QML" 'command: [Quickshell.shellDir + "/scripts/check_session_bus"]' 'notification probe uses the bounded session-bus check script'
qsw_assert_contains "$SHELL_QML" 'if (!shell.notificationSessionBusReady && !notificationSessionBusProbe.running)' 'notification probe cannot start concurrently with itself'
qsw_assert_contains "$SHELL_QML" 'shell.notificationSessionBusMaxRetryDelay' 'session-bus recovery uses bounded backoff instead of a permanent one-second poll'
qsw_assert_contains "$SHELL_QML" 'repeat: false' 'session-bus retry timer is single-shot'
qsw_assert_contains "$SHELL_QML" 'active: Settings.loaded && (Settings.weatherNow || Settings.weatherHourly || Settings.weatherDaily)' 'Weather creation waits for loaded settings and an enabled feed'
qsw_assert_contains "$SHELL_QML" 'running: Settings.loaded && Config.launcherEnabled && launcherLoader.status === Loader.Null' 'launcher warmup is gated and cannot retrigger after loading'
qsw_assert_contains "$SHELL_QML" 'Component.onCompleted: storageCleanupProcess.running = true' 'storage cleanup has one startup trigger'

# Settings creates its dynamic reader/writer pair once per singleton lifetime.
qsw_assert_regex_count "$SETTINGS_QML" '^[[:space:]]*Component\.onCompleted:[[:space:]]*\{' 1 'single Settings initialization block'
qsw_assert_regex_count "$SETTINGS_QML" 'writer = writerComponent\.createObject\(root\)' 1 'single Settings writer creation'
qsw_assert_regex_count "$SETTINGS_QML" 'loader = loaderComponent\.createObject\(root\)' 1 'single Settings loader creation'

# HotkeyManager can observe Settings.loaded either before or after its own
# creation. Both entry points are intentional; the readiness guard coalesces
# them into one initial registration request.
qsw_assert_contains "$HOTKEY_MANAGER" 'if (!Settings.loaded || kdeInitialBindingsReady)' 'initial hotkey setup is idempotent'
qsw_assert_regex_count "$HOTKEY_MANAGER" 'root\.initializeKdeBindingsAfterSettingsLoad\(\)' 2 'startup and loaded-signal paths share the guarded initializer'
qsw_assert_contains "$HOTKEY_MANAGER" 'kdeInitialBindingsReady = true' 'initializer marks readiness before queueing work'
qsw_assert_contains "$HOTKEY_MANAGER" 'queueKdeGlobalBindingsSync()' 'initializer queues one deferred registration'

printf 'Shell service startup ownership and idempotent initialization: PASS\n'
