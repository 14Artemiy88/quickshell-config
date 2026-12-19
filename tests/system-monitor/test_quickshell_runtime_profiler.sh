#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/profile-quickshell-runtime"
fail() { printf 'Quickshell runtime profiler: FAIL: %s\n' "$*" >&2; exit 1; }

[[ -x "$TARGET" ]] || fail 'profiler is missing or not executable'
"$TARGET" --help | grep -Fq 'QUICKSHELL_PROFILE_PROC_ROOT' || fail 'help omits procfs test override'

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
proc="$work/proc"
mkdir -p "$proc/1234/task/1234" "$proc/2345/task/2345"
printf 'quickshell\n' > "$proc/1234/comm"
printf 'qsw-helper\n' > "$proc/2345/comm"
# Include spaces and a closing parenthesis in comm to protect the /proc/stat
# parser against commands whose names cannot be parsed with naive read fields.
printf '1234 (quickshell worker)) S 1 1234 1234 0 -1 4194304 0 0 0 0 100 50 0 0 20 0 1 0 12345 123456 1000 0\n' > "$proc/1234/stat"
printf '2345 (qsw-helper) S 1234 2345 2345 0 -1 4194304 0 0 0 0 10 5 0 0 20 0 1 0 23456 45678 500 0\n' > "$proc/2345/stat"
# A second Quickshell thread has a much smaller CPU counter than the root
# process. Thread collection must not overwrite the root's previous sample.
mkdir -p "$proc/1234/task/1235"
printf '1235 (QSGRenderThread) S 1234 1234 1234 0 -1 4194304 0 0 0 0 1 1 0 0 20 0 1 0 12345 45678 100 0\n' > "$proc/1234/task/1235/stat"
printf 'QSGRenderThread\n' > "$proc/1234/task/1235/comm"
printf 'Name: quickshell\nVmRSS:\t 10000 kB\nThreads:\t 3\n' > "$proc/1234/status"
printf 'Name: qsw-helper\nVmRSS:\t 2000 kB\nThreads:\t 1\n' > "$proc/2345/status"
printf '1234 (quickshell worker)) S 1 1234 1234 0 -1 4194304 0 0 0 0 100 50 0 0 20 0 1 0 12345 123456 1000 0\n' > "$proc/1234/task/1234/stat"
printf 'quickshell worker\n' > "$proc/1234/task/1234/comm"
printf '2345\n' > "$proc/1234/task/1234/children"
: > "$proc/2345/task/2345/children"

# Simulate Bash builds without EPOCHREALTIME. The profiler must still use
# the host kernel monotonic clock when the synthetic procfs omits uptime.
printf 'unset EPOCHREALTIME\n' > "$work/unset-epoch.bash"
run_profile() {
    BASH_ENV="$work/unset-epoch.bash" \
        QUICKSHELL_PROFILE_PROC_ROOT="$proc" QUICKSHELL_PROFILE_CLK_TCK=100 \
        "$TARGET" "$@"
}
# Simulate descendant CPU work after the profiler has emitted its baseline.
# Waiting for the baseline marker avoids scheduler-dependent races where a
# delayed profiler starts after the synthetic child counter has already moved.
profile_output="$work/profile.out"
run_profile --pid 1234 --duration 1 --interval 1 >"$profile_output" 2>"$work/profile.err" &
profile_pid=$!
for _ in {1..200}; do
    grep -Eq '^0\.00s[[:space:]]' "$profile_output" 2>/dev/null && break
    kill -0 "$profile_pid" 2>/dev/null || break
    sleep 0.01
done
grep -Eq '^0\.00s[[:space:]]' "$profile_output" || {
    wait "$profile_pid" 2>/dev/null || true
    fail "explicit-PID profile did not emit its baseline: $(cat "$work/profile.err")"
}
printf '2345 (qsw-helper) S 1234 2345 2345 0 -1 4194304 0 0 0 0 20 15 0 0 20 0 1 0 23456 45678 500 0\n' > "$proc/2345/stat"
if ! wait "$profile_pid"; then
    fail "explicit-PID profile failed: $(cat "$work/profile.err")"
fi
output="$(cat "$profile_output")"
[[ ! -s "$work/profile.err" ]] || fail "procfs process-exit races leaked diagnostics: $(cat "$work/profile.err")"
grep -Fq 'PID: 1234' <<< "$output" || fail 'explicit PID is missing from report'
grep -Fq '11.71' <<< "$output" || fail 'descendant RSS was not included in the process-tree total'
grep -Fq 'Peak attached processes: 2 | peak threads: 4' <<< "$output" || \
    fail 'descendant process/thread counts are incorrect'
grep -Fq 'Quickshell CPU average:' <<< "$output" || fail 'root CPU summary is missing'
descendant_cpu="$(grep -F 'Attached descendants CPU average (sampled):' <<< "$output" | awk '{print $NF}' | tr -d '%')"
elapsed_seconds="$(sed -n 's/^Samples: [0-9][0-9]* | elapsed: \([0-9][0-9.]*\)s$/\1/p' <<< "$output")"
[[ "$elapsed_seconds" =~ ^[0-9]+([.][0-9]+)?$ ]] || fail 'profile summary omitted a valid elapsed duration'
# The fixture adds exactly 20 CPU ticks (0.20 CPU seconds at CLK_TCK=100).
# Compare against measured wall time instead of assuming a loaded runner
# completes the one-second sample at precisely 1.00 seconds.
awk -v cpu="$descendant_cpu" -v elapsed="$elapsed_seconds" \
    'BEGIN { expected = 20 / elapsed; delta = cpu - expected; if (delta < 0) delta = -delta; exit !(delta <= 1.5) }' \
    || fail "descendant CPU contribution is incorrect: ${descendant_cpu}% over ${elapsed_seconds}s"
grep -Fq 'Estimated process-tree CPU average (sampled):' <<< "$output" || fail 'process-tree CPU total is missing'
grep -Fq 'qsw-helper' <<< "$output" || fail 'descendant CPU report omits helper process'
grep -Fq 'qsw-helper' <<< "$output" || fail 'peak process snapshot omits descendant names'
grep -Fq 'quickshell worker' <<< "$output" || fail 'per-thread CPU report omits Quickshell threads'
grep -Fq 'Clock: kernel monotonic (/proc/uptime fallback)' <<< "$output" || fail 'synthetic procfs without uptime did not fall back to the host monotonic clock'
sample_rows=$(grep -Ec '^[0-9]+\.[0-9]{2}s' <<< "$output")
[[ "$sample_rows" == 2 ]] || fail "absolute cadence should produce baseline + one interval sample, got $sample_rows rows"
sample_cpu="$(grep -E '^[0-9]+\.[0-9]{2}s' <<< "$output" | tail -n 1 | awk '{print $2}')"
[[ "$sample_cpu" == "0.00" ]] || fail "unchanged root CPU counters must stay at 0.00% even when thread counters are lower (got $sample_cpu%)"
grep -Fq '100% equals one fully occupied logical CPU' <<< "$output" || fail 'CPU unit explanation is missing'
grep -Fq 'may miss short-lived children' <<< "$output" || fail 'descendant sampling limitation is missing'
grep -Fq 'shared pages may be counted more than once' <<< "$output" || fail 'RSS shared-page caveat is missing'
grep -Fq 'Largest processes at peak process-count sample' <<< "$output" || fail 'peak process details are missing'
grep -Fq 'Top Quickshell threads by average CPU' <<< "$output" || fail 'thread CPU details are missing'
! grep -Fq 'Final process-tree memory detail' <<< "$output" || fail 'optional smaps_rollup scan ran without --memory-detail'
grep -Fq 'done 2>/dev/null < "$status_file" || true' "$TARGET" || fail 'vanishing status-file race is not guarded'

# Optional final PSS detail: totals cover the root and its attached helper,
# while remaining outside the normal/default sampling report.
cat > "$proc/1234/smaps_rollup" <<'SMAPS_ROOT'
Pss:                6000 kB
Private_Clean:      1000 kB
Private_Dirty:      3000 kB
Shared_Clean:       1000 kB
Shared_Dirty:       1000 kB
SwapPss:               5 kB
SMAPS_ROOT
cat > "$proc/2345/smaps_rollup" <<'SMAPS_HELPER'
Pss:                 500 kB
Private_Clean:       100 kB
Private_Dirty:       200 kB
Shared_Clean:        100 kB
Shared_Dirty:        100 kB
SwapPss:               2 kB
SMAPS_HELPER
output="$(run_profile --pid 1234 --duration 1 --interval 1 --memory-detail)" || fail 'profile with final memory detail failed'
grep -Fq 'PSS: 6.34 MiB | private: 4.19 MiB | shared: 2.14 MiB | SwapPss: 0.00 MiB | readable processes: 2/2' <<< "$output" \
    || fail 'process-tree PSS/private/shared/SwapPss totals are incorrect'
grep -Fq 'outside CPU timing' <<< "$output" || fail 'smaps_rollup collection is not documented as outside CPU timing'
rm -f "$proc/2345/smaps_rollup"
output="$(run_profile --pid 1234 --duration 1 --interval 1 --memory-detail)" || fail 'partial memory detail profile failed'
grep -Fq 'readable processes: 1/2' <<< "$output" || fail 'unreadable process smaps_rollup was not counted'
grep -Fq 'totals are partial' <<< "$output" || fail 'partial smaps_rollup totals were not marked'

# Automatic discovery must resolve a single process named quickshell.
output="$(run_profile --duration 1 --interval 1)" || fail 'automatic process discovery failed'
grep -Fq 'PID: 1234' <<< "$output" || fail 'automatic discovery selected the wrong PID'

# Multiple shells are ambiguous and must never be silently profiled together.
mkdir -p "$proc/3456/task/3456"
printf 'quickshell\n' > "$proc/3456/comm"
printf '3456 (quickshell) S 1 3456 3456 0 -1 4194304 0 0 0 0 1 1 0 0 20 0 1 0 34567 45678 100 0\n' > "$proc/3456/stat"
if run_profile --duration 1 --interval 1 > "$work/ambiguous.out" 2> "$work/ambiguous.err"; then
    fail 'ambiguous process discovery was accepted'
fi
grep -Fq 'Multiple Quickshell processes found' "$work/ambiguous.err" || fail 'ambiguous-process error is unclear'

if run_profile --pid 0 --duration 1 --interval 1 >/dev/null 2>&1; then
    fail 'PID 0 was accepted'
fi
if run_profile --pid 1234 --duration 0 --interval 1 >/dev/null 2>&1; then
    fail 'zero duration was accepted'
fi
if run_profile --pid 1234 --duration 1 --interval 2 >/dev/null 2>&1; then
    fail 'sampling interval longer than duration was accepted'
fi

printf 'Quickshell runtime profiling: read-only process discovery, descendants, CPU/RSS metrics, optional PSS detail and argument validation: OK\n'
