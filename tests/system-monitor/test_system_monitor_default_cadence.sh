#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
SERVICE="$ROOT/services/SystemMonitor.qml"
SETTINGS="$ROOT/components/settings/sections/SettingsNetworkSection.qml"
BENCHMARK="$ROOT/scripts/diagnostics/benchmark-system-monitor"
fail() { printf 'System Monitor default cadence: FAIL: %s\n' "$1" >&2; exit 1; }

grep -Fq 'systemMonitorInterval: 2000' "$DEFAULTS" || fail 'default cadence is not 2000 ms'
grep -Fq 'interval: Config.systemMonitorInterval' "$SERVICE" || fail 'SystemMonitor timer bypasses the configurable cadence'
grep -Fq 'running: root.enabled' "$SERVICE" || fail 'SystemMonitor timer is not gated by active collectors'
grep -Fq 'SYSTEM_MONITOR_INTERVAL=2000' "$BENCHMARK" || fail 'benchmark fallback does not match the runtime default'
grep -Fq 'System Monitor polling interval: %s ms' "$BENCHMARK" || fail 'benchmark does not report the effective cadence'
grep -Fq '2000 мс — рекомендуемое значение' "$SETTINGS" || fail 'settings UI does not explain the low-load default'
grep -Fq 'Math.max(200, Math.min(10000, Math.round(smi)))' "$ROOT/js/settings/SettingsApplyBehaviour.js" || fail 'user cadence range changed unexpectedly'

printf 'System Monitor default cadence, configurable timer, UI guidance and benchmark consistency: OK\n'
