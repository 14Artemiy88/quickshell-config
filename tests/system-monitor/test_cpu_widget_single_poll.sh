#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { echo "CPU/RAM single poll: FAIL: $*" >&2; exit 1; }

widget="$ROOT/components/CpuWidget.qml"
sampler="$ROOT/scripts/cpu_stats_once"
test -f "$widget" || fail "CpuWidget.qml missing"
test -x "$sampler" || test -f "$sampler" || fail "cpu_stats_once missing"
grep -Fq 'Quickshell.shellDir + "/scripts/cpu_stats_once"' "$widget" || fail "CPU/RAM sampler is not used"
grep -Fq 'Number(Config.cpuUpdateInterval || 1000) / 2' "$widget" || fail "sample window does not adapt to the configured CPU polling interval"
grep -Fq 'Math.max(50, Math.min(250,' "$widget" || fail "sample window isn't bounded to 50–250 ms"
grep -Fq 'root.ramValue = Math.max(0, Math.min(100, ram))' "$widget" || fail "RAM value is not consumed from sampler JSON"
if grep -Fq 'id: memProc' "$widget" || grep -Fq 'scripts/mem_stats_once' "$widget"; then
    fail "separate RAM process still exists in CpuWidget"
fi
[[ "$(grep -c '^[[:space:]]*Process {' "$widget")" -eq 1 ]] || fail "CpuWidget should own a single polling Process"
grep -Fq 'mem_usage_percent_into ram /proc/meminfo' "$sampler" || fail "sampler should use the shared RAM percentage helper without command substitution"
grep -Fq 'MemAvailable:' "$ROOT/scripts/cpu_stats.d/common.sh" || fail "shared RAM helper should use MemAvailable"
grep -Fq 'PROC_UPTIME="${CPU_STATS_PROC_UPTIME:-/proc/uptime}"' "$sampler" || fail "uptime must use the existing procfs sampling path"
grep -Fq 'read -r uptime_value _ < "$PROC_UPTIME"' "$sampler" || fail "uptime must be read without another process"

output="$(timeout 4s bash "$sampler")" || fail "cpu_stats_once failed"
jq -e '
  def pct: type == "number" and . >= 0 and . <= 100;
  def nonneg_int: type == "number" and floor == . and . >= 0;
  (.cpu | type == "array" and length > 0 and all(.[]; pct)) and
  (.ram | pct) and
  (.ram_used_kib | nonneg_int) and (.ram_total_kib | nonneg_int) and
  (if .ram_total_kib == 0 then .ram_used_kib == 0 else .ram_used_kib <= .ram_total_kib end) and
  (.load_avg | type == "array" and (length == 0 or length == 3) and all(.[]; type == "number" and . >= 0)) and
  (.uptime_seconds | type == "number" and floor == . and . >= -1) and
  (.swap_used_kib | nonneg_int) and (.swap_total_kib | nonneg_int) and
  (if .swap_total_kib == 0 then .swap_used_kib == 0 else .swap_used_kib <= .swap_total_kib end)
' <<< "$output" >/dev/null || fail "CPU/RAM sampler emitted invalid or inconsistent JSON: $output"

jq -r '"CPU/RAM single poll: OK (\(.cpu | length) cores, RAM \(.ram)%, RAM \(.ram_used_kib)/\(.ram_total_kib) KiB, swap \(.swap_used_kib)/\(.swap_total_kib) KiB, load average \(.load_avg), uptime \(.uptime_seconds)s)"' <<< "$output"
