#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/benchmark-system-monitor"
fail() { printf 'System Monitor benchmark environment report v1642: FAIL: %s\n' "$1" >&2; exit 1; }

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
project="$work/project"
config="$work/config/quickshell-widgets"
custom="$work/custom/settings.json"
mkdir -p "$project/scripts/diagnostics" "$config" "${custom%/*}"
cp "$TARGET" "$project/scripts/diagnostics/benchmark-system-monitor"
cat > "$project/scripts/system_monitor" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$BENCH_CALL_LOG"
STUB
chmod +x "$project/scripts/system_monitor"
export BENCH_CALL_LOG="$work/calls.log"
export XDG_CONFIG_HOME="$work/config"
export QS_CONFIG_DIR="$config"

# The active profile supplies the base; profileOverrides must win over it.
cat > "$custom" <<'JSON'
{
  "settingsPersistenceFormat": "profile-overrides-v1",
  "activeProfile": "Plasma",
  "profiles": {
    "Plasma": {
      "modules": {
        "topAppsCpu": false,
        "topAppsRam": true,
        "networkStat": true,
        "volumes": true,
        "networks": false
      },
      "systemMonitorInterval": 1200,
      "topAppsShowSystemRemainder": false
    }
  },
  "profileOverrides": {
    "modules": { "topAppsCpu": true, "volumes": false },
    "systemMonitorInterval": 750
  }
}
JSON
printf 'settings=%s\n' "$custom" > "$config/.storage-paths.conf"

XDG_CURRENT_DESKTOP=KDE XDG_SESSION_TYPE=wayland WAYLAND_DISPLAY=wayland-1 \
SYSTEM_MONITOR_BENCH_RUNS=1 SYSTEM_MONITOR_BENCH_WARMUPS=0 \
    "$project/scripts/diagnostics/benchmark-system-monitor" > "$work/output.txt" \
    || fail 'benchmark failed while reading the active profile'

grep -Fq 'Desktop: KDE | KDE/Plasma: detected | session: wayland | Wayland display: yes' "$work/output.txt" \
    || fail 'KDE/Wayland session metadata is incorrect'
grep -Fq 'System Monitor polling interval: 750 ms' "$work/output.txt" \
    || fail 'profile override did not win for polling interval'
grep -Fq 'Top Apps CPU=1, Top Apps RAM=1, Network Stat=1, Volumes=0, Networks=0' "$work/output.txt" \
    || fail 'effective module switches are incorrect'
grep -Fxq '1 1 0 0 1 1 0 System' "$BENCH_CALL_LOG" \
    || fail 'configured benchmark did not use the effective collector switches'
! grep -Fq "$custom" "$work/output.txt" || fail 'report leaks the custom settings path'

# Invalid settings must not silently fall back to assumed enabled modules.
: > "$BENCH_CALL_LOG"
printf '{invalid json\n' > "$custom"
XDG_CURRENT_DESKTOP=KDE XDG_SESSION_TYPE=wayland WAYLAND_DISPLAY=wayland-1 \
SYSTEM_MONITOR_BENCH_RUNS=1 SYSTEM_MONITOR_BENCH_WARMUPS=0 \
    "$project/scripts/diagnostics/benchmark-system-monitor" > "$work/invalid.txt" \
    || fail 'benchmark should still run baseline modes with invalid settings'
grep -Fq 'Settings: unavailable (settings.json unreadable or invalid)' "$work/invalid.txt" \
    || fail 'invalid settings status is not reported'
grep -Fq 'Configured collectors: unavailable' "$work/invalid.txt" \
    || fail 'invalid settings must not be presented as defaults'
grep -Fq 'skipped; saved module switches are unavailable' "$work/invalid.txt" \
    || fail 'configured mode should be skipped for invalid settings'
[[ "$(wc -l < "$BENCH_CALL_LOG")" -eq 6 ]] || fail 'configured benchmark should not run with invalid settings'

echo 'System Monitor benchmark KDE session metadata, active-profile settings, custom path and invalid-config handling: OK'
