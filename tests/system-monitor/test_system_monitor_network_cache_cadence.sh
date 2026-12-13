#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/check-network-cache-cadence"
fail() { printf 'Network cache cadence: FAIL: %s\n' "$1" >&2; exit 1; }

[[ -x "$TARGET" ]] || fail 'cadence diagnostic is missing or not executable'
"$TARGET" --help | grep -Fq 'NETWORK_CACHE_CADENCE_RUNS' || fail 'help does not expose run-count control'
command -v jq >/dev/null 2>&1 || fail 'jq is unavailable in the test environment'
command -v timeout >/dev/null 2>&1 || fail 'GNU timeout is unavailable in the test environment'

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -m 700 "$work/bin" "$work/runtime" "$work/tmp"
cat > "$work/bin/nmcli" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "${XDG_RUNTIME_DIR:-unset}" >> "$NMCLI_RUNTIME_LOG"
printf 'Office:wifi:wlan0\n'
printf 'called\n' >> "$NMCLI_CALL_LOG"
MOCK
chmod +x "$work/bin/nmcli"
cat > "$work/settings.json" <<'JSON'
{"settingsPersistenceFormat":"profile-overrides-v1","activeProfile":"default","profiles":{"default":{"systemMonitorInterval":2000}},"profileOverrides":{"systemMonitorInterval":250}}
JSON
export NMCLI_CALL_LOG="$work/nmcli.log" NMCLI_RUNTIME_LOG="$work/nmcli-runtime.log"
export XDG_RUNTIME_DIR="$work/runtime" HOME="$work" TMPDIR="$work/tmp"
report="$work/report.txt"
SYSTEM_MONITOR_BENCH_SETTINGS_FILE="$work/settings.json" \
NETWORK_CACHE_CADENCE_RUNS=4 PATH="$work/bin:$PATH" "$TARGET" > "$report" 2> "$work/stderr.txt" \
    || fail 'cadence diagnostic failed with mock NetworkManager'

grep -Fq 'saved settings.json (effective active profile + overrides)' "$report" || fail 'saved settings source missing'
grep -Fq 'System Monitor interval: 250 ms' "$report" || fail 'configured cadence missing'
grep -Fq 'cache TTL: 2 s (derived, 2..5 s)' "$report" || fail 'adaptive cache TTL missing for sub-second cadence'
grep -Fq 'Cadence interpretation: interval < TTL; fresh-cache hits are expected between refreshes.' "$report" || fail 'TTL/cadence interpretation missing'
grep -Fq 'fast hits=3' "$report" || fail 'expected three fast cache hits after initial refresh'
grep -Fq 'fast misses=1' "$report" || fail 'expected only the initial cache miss'
grep -Fq 'refreshes=1' "$report" || fail 'expected exactly one refresh'
grep -Fq 'nmcli launches=1' "$report" || fail 'expected exactly one nmcli launch'
grep -Fq 'Refresh cadence: 1/4 polls (25.0%), 0.25 nmcli launches/poll' "$report" || fail 'refresh cadence summary missing'
[[ "$(wc -l < "$NMCLI_CALL_LOG")" -eq 1 ]] || fail 'mock nmcli did not run exactly once'
[[ "$(sort -u "$NMCLI_RUNTIME_LOG")" == "$XDG_RUNTIME_DIR" ]] || fail 'session XDG_RUNTIME_DIR was not preserved'
[[ -z "$(find "$work/tmp" -mindepth 1 -maxdepth 1 -print -quit)" ]] || fail 'cadence diagnostic leaked temporary files'

# At the 2s default cadence, the derived 3s TTL must yield an intermediate
# cache hit and refresh only every second poll instead of every poll.
cat > "$work/settings-default-cadence.json" <<'JSON'
{"settingsPersistenceFormat":"profile-overrides-v1","activeProfile":"default","profiles":{"default":{"systemMonitorInterval":2000}},"profileOverrides":{}}
JSON
: > "$NMCLI_CALL_LOG"
: > "$NMCLI_RUNTIME_LOG"
SYSTEM_MONITOR_BENCH_SETTINGS_FILE="$work/settings-default-cadence.json" \
NETWORK_CACHE_CADENCE_RUNS=4 PATH="$work/bin:$PATH" "$TARGET" > "$work/default-cadence-report.txt" 2> "$work/default-cadence-stderr.txt" \
    || fail 'default-cadence simulation failed with mock NetworkManager'
grep -Fq 'System Monitor interval: 2000 ms' "$work/default-cadence-report.txt" || fail 'default polling interval missing'
grep -Fq 'cache TTL: 3 s (derived, 2..5 s)' "$work/default-cadence-report.txt" || fail '2s polling cadence did not derive 3s cache TTL'
grep -Fq 'fast hits=2' "$work/default-cadence-report.txt" || fail 'expected two fast cache hits at default cadence'
grep -Fq 'refreshes=2' "$work/default-cadence-report.txt" || fail 'expected two refreshes across four default-cadence polls'
grep -Fq 'nmcli launches=2' "$work/default-cadence-report.txt" || fail 'expected nmcli to launch every second default-cadence poll'
[[ "$(wc -l < "$NMCLI_CALL_LOG")" -eq 2 ]] || fail 'mock nmcli did not run exactly twice at default cadence'

# A malformed stored configuration must not be silently replaced by defaults.
printf '{ invalid json\n' > "$work/settings-invalid.json"
if SYSTEM_MONITOR_BENCH_SETTINGS_FILE="$work/settings-invalid.json" \
    NETWORK_CACHE_CADENCE_RUNS=2 PATH="$work/bin:$PATH" "$TARGET" >/dev/null 2>&1; then
    fail 'malformed saved settings were accepted'
fi

printf 'Networks cache cadence simulation, profile overrides, single refresh, JSON validity, D-Bus environment and malformed-settings handling: OK\n'
