#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/benchmark-system-monitor"
fail() { printf 'System Monitor benchmark tool v1641: FAIL: %s\n' "$1" >&2; exit 1; }

[[ -x "$TARGET" ]] || fail 'benchmark tool is not executable'
"$TARGET" --help | grep -Fq 'SYSTEM_MONITOR_BENCH_RUNS' || fail 'help does not expose run-count controls'

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
project="$work/project"
mkdir -p "$project/scripts/diagnostics" "$work/config"
cp "$TARGET" "$project/scripts/diagnostics/benchmark-system-monitor"
cat > "$project/scripts/system_monitor" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$BENCH_CALL_LOG"
STUB
chmod +x "$project/scripts/system_monitor"
export BENCH_CALL_LOG="$work/calls.log"
export XDG_CONFIG_HOME="$work/config"

SYSTEM_MONITOR_BENCH_RUNS=1 SYSTEM_MONITOR_BENCH_WARMUPS=0 \
    "$project/scripts/diagnostics/benchmark-system-monitor" > "$work/output.txt" \
    || fail 'benchmark failed with a stub collector'

[[ "$(wc -l < "$BENCH_CALL_LOG")" -eq 7 ]] || fail 'expected six baseline modes plus configured mode'
for expected in \
    '1 0 0 0 1 0 1 System' \
    '1 0 0 0 0 1 1 System' \
    '0 1 0 0 0 0 1 System' \
    '0 0 1 0 0 0 1 System' \
    '0 0 0 1 0 0 1 System' \
    '1 1 1 1 1 1 1 System'; do
    grep -Fxq "$expected" "$BENCH_CALL_LOG" || fail "missing collector mode: $expected"
done
grep -Fxq '1 1 1 1 1 1 1 System' "$BENCH_CALL_LOG" || fail 'default configured mode does not match Settings.qml defaults'
for label in 'CPU only' 'RAM only' 'Network stat' 'Volumes' 'Connections' 'All enabled' 'Configured enabled'; do
    grep -Fq "$label" "$work/output.txt" || fail "missing output row: $label"
done
grep -Fq 'temporary XDG_RUNTIME_DIR' "$work/output.txt" || fail 'benchmark does not report isolated state'
grep -Fq 'System Monitor polling interval: 2000 ms' "$work/output.txt" || fail 'default polling interval is not reported'

if SYSTEM_MONITOR_BENCH_RUNS=0 SYSTEM_MONITOR_BENCH_WARMUPS=0 \
    "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured runs were accepted'
fi

echo 'System Monitor benchmark baseline modes, default runtime settings, state isolation and validation: OK'
