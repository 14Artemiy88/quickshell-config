#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
CHECK="$ROOT/CHECK.sh"

# Keep the stage's critical lifecycle coverage explicit. The general test
# inventory verifies that every test is registered; this matrix additionally
# prevents a key startup/shutdown/recovery contract from being removed from
# CHECK.sh while its source file still exists.
required_tests=(
    tests/audio/test_cava_shutdown_cleanup.sh
    tests/audio/test_cava_shutdown_stubborn_child.sh
    tests/audio/test_cava_settings_apply_lifecycle.sh
    tests/weather/test_weather_shutdown_cleanup.sh
    tests/weather/test_weather_shutdown_stubborn_child.sh
    tests/weather/test_weather_shutdown_waiting_lock.sh
    tests/system-monitor/test_system_monitor_shutdown_cleanup.sh
    tests/system-monitor/test_system_monitor_network_shutdown_cleanup.sh
    tests/system-monitor/test_top_apps_shutdown_cleanup.sh
    tests/player/test_player_shutdown_teardown.sh
    tests/mopidy/test_mopidy_shutdown_teardown.sh
    tests/hotkeys/test_hotkey_kde_lifecycle_teardown.sh
    tests/hotkeys/test_hotkey_kde_restart_owner_guard.sh
    tests/notifications/test_notifications_server_lifecycle.sh
    tests/infrastructure/test_quickshell_qml_lifecycle.sh
    tests/infrastructure/test_shell_service_startup_singletons.sh
    tests/infrastructure/test_settings_apply_transaction_services.sh
    tests/infrastructure/test_multi_service_shutdown_teardown.sh
)

for relative_path in "${required_tests[@]}"; do
    test_path="$ROOT/$relative_path"
    [[ -f "$test_path" ]] || {
        printf 'Lifecycle coverage: FAIL: missing required test %s\n' "$relative_path" >&2
        exit 1
    }
    registration="run_test \"\$ROOT/$relative_path\""
    count="$(grep -Fxc "$registration" "$CHECK" || true)"
    [[ "$count" -eq 1 ]] || {
        printf 'Lifecycle coverage: FAIL: %s is registered %s times\n' "$relative_path" "${count:-0}" >&2
        exit 1
    }
done

printf 'Service lifecycle coverage: %s critical startup/shutdown/recovery tests exist and are registered exactly once: PASS\n' "${#required_tests[@]}"
