#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/benchmark-system-monitor"
fail() { printf 'System Monitor benchmark pressure context: FAIL: %s\n' "$1" >&2; exit 1; }

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
project="$work/project"
proc_root="$work/proc"
mkdir -p "$project/scripts/diagnostics" "$project/scripts" "$proc_root/pressure"
cp "$TARGET" "$project/scripts/diagnostics/benchmark-system-monitor"
cat > "$project/scripts/system_monitor" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB
chmod +x "$project/scripts/system_monitor"
cat > "$proc_root/loadavg" <<'LOAD'
2.50 1.25 0.75 3/999 12345
LOAD
cat > "$proc_root/pressure/cpu" <<'CPU'
some avg10=12.50 avg60=8.00 avg300=2.00 total=1000
full avg10=1.25 avg60=0.50 avg300=0.10 total=100
CPU
cat > "$proc_root/pressure/memory" <<'MEM'
some avg10=0.75 avg60=0.50 avg300=0.25 total=200
full avg10=0.10 avg60=0.05 avg300=0.01 total=20
MEM
cat > "$proc_root/pressure/io" <<'IO'
some avg10=3.75 avg60=2.50 avg300=1.25 total=300
full avg10=2.00 avg60=1.00 avg300=0.50 total=150
IO

SYSTEM_MONITOR_BENCH_PROC_ROOT="$proc_root" \
SYSTEM_MONITOR_BENCH_RUNS=1 SYSTEM_MONITOR_BENCH_WARMUPS=0 \
    "$project/scripts/diagnostics/benchmark-system-monitor" > "$work/output.txt" \
    || fail 'benchmark failed with synthetic procfs pressure files'
expected='System pressure (start): loadavg=2.50/1.25/0.75 runnable=3/999 | cpu PSI some=12.50% full=1.25% | memory PSI some=0.75% full=0.10% | io PSI some=3.75% full=2.00%'
grep -Fxq "$expected" "$work/output.txt" || fail 'start load/PSI values were not reported correctly'
grep -Fxq "${expected/System pressure (start)/System pressure (end)}" "$work/output.txt" \
    || fail 'end load/PSI values were not reported correctly'
grep -Fq 'PSI avg10 values are recent CPU/memory/I/O stall percentages' "$work/output.txt" \
    || fail 'PSI metric explanation is missing'

# Missing pressure files must degrade to an explicit unavailable status, not fail.
mkdir -p "$work/empty-proc"
SYSTEM_MONITOR_BENCH_PROC_ROOT="$work/empty-proc" \
SYSTEM_MONITOR_BENCH_RUNS=1 SYSTEM_MONITOR_BENCH_WARMUPS=0 \
    "$project/scripts/diagnostics/benchmark-system-monitor" > "$work/unavailable.txt" \
    || fail 'benchmark failed when pressure files were unavailable'
grep -Fq 'loadavg=unavailable | cpu PSI unavailable | memory PSI unavailable | io PSI unavailable' "$work/unavailable.txt" \
    || fail 'unavailable pressure context was not reported explicitly'

echo 'System Monitor benchmark load average and PSI pressure context: OK'
