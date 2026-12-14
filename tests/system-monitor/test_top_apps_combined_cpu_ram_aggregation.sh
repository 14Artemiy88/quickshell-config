#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { printf 'Top Apps combined CPU/RAM aggregation: FAIL: %s\n' "$1" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || fail 'jq is required'
source "$ROOT/scripts/system_monitor.d/top_apps.sh"

# Include different CPU/RAM grouping outcomes: JetBrains roots and descendants,
# a detached IDE helper identified only by cgroup, an ambiguous shared cgroup,
# Firefox helper rows, zero-CPU groups, and ordinary applications.
goland_cgroup='/user.slice/user-1000.slice/app.slice/app-goland.scope'
phpstorm_cgroup='/user.slice/user-1000.slice/app.slice/app-phpstorm.scope'
shared_cgroup='/user.slice/user-1000.slice/app.slice/app-shared.scope'
fixture=$'java\t18.5000\t12000\t501\t1\t'"$goland_cgroup"$'\t/opt/GoLand/jbr/bin/java -Didea.paths.selector=GoLand2025.1 com.intellij.idea.Main\n'\
$'go\t22.2500\t9000\t502\t501\t'"$goland_cgroup"$'\t-\n'\
$'compile\t11.2500\t7000\t503\t900\t'"$goland_cgroup"$'\t-\n'\
$'java\t13.0000\t10000\t601\t1\t'"$phpstorm_cgroup"$'\t/opt/PhpStorm/jbr/bin/java -Didea.paths.selector=PhpStorm2025.1 com.intellij.idea.Main\n'\
$'php\t7.0000\t6000\t602\t601\t'"$phpstorm_cgroup"$'\t-\n'\
$'java\t4.0000\t8000\t701\t1\t'"$shared_cgroup"$'\t/opt/GoLand/jbr/bin/java -Didea.paths.selector=GoLand2025.1 com.intellij.idea.Main\n'\
$'java\t3.0000\t7500\t702\t1\t'"$shared_cgroup"$'\t/opt/PhpStorm/jbr/bin/java -Didea.paths.selector=PhpStorm2025.1 com.intellij.idea.Main\n'\
$'firefox\t9.0000\t20000\t801\t1\t-\t-\n'\
$'Isolated Web Co\t5.0000\t5000\t802\t801\t-\t-\n'\
$'worker\t0.0000\t4000\t901\t1\t-\t-\n'\
$'misc service\t2.5000\t3000\t902\t1\t-\t-'

cpu_expected="$(printf '%s\n' "$fixture" | aggregate_process_rows cpu 4 800 72 'System remainder')" \
    || fail 'reference CPU aggregation failed'
mem_expected="$(printf '%s\n' "$fixture" | aggregate_process_rows mem 5 64000)" \
    || fail 'reference RAM aggregation failed'
combined="$(printf '%s\n' "$fixture" | aggregate_process_payload_rows 4 800 72 'System remainder' 64000)" \
    || fail 'combined aggregation failed'
cpu_actual="$(printf '%s\n' "$combined" | awk -F '\t' '$1 == "C" { print substr($0, 3) }')"
mem_actual="$(printf '%s\n' "$combined" | awk -F '\t' '$1 == "M" { print substr($0, 3) }')"
[[ "$cpu_actual" == "$cpu_expected" ]] || fail "combined CPU rows differ from established CPU aggregation\nexpected:\n$cpu_expected\nactual:\n$cpu_actual"
[[ "$mem_actual" == "$mem_expected" ]] || fail "combined RAM rows differ from established RAM aggregation\nexpected:\n$mem_expected\nactual:\n$mem_actual"

# Experimental one-process-row-pass implementation must preserve both sections.
single_pass="$(printf '%s\n' "$fixture" | aggregate_process_payload_rows 4 800 72 'System remainder' 64000 0 1)" \
    || fail 'single-pass combined aggregation failed'
[[ "$single_pass" == "$combined" ]] \
    || fail "single-pass combined output differs from established output\nexpected:\n$combined\nactual:\n$single_pass"
single_cpu="$(printf '%s\n' "$single_pass" | awk -F '\t' '$1 == "C" { print substr($0, 3) }')"
single_mem="$(printf '%s\n' "$single_pass" | awk -F '\t' '$1 == "M" { print substr($0, 3) }')"
[[ "$single_cpu" == "$cpu_expected" && "$single_mem" == "$mem_expected" ]] \
    || fail 'single-pass CPU or RAM section differs from the established per-metric output'

# The no-remainder / five-visible-CPU-row form must also remain byte-identical.
cpu_expected_no_remainder="$(printf '%s\n' "$fixture" | aggregate_process_rows cpu 5 800)"
combined_no_remainder="$(printf '%s\n' "$fixture" | aggregate_process_payload_rows 5 800 '' 'ignored' 64000)"
cpu_actual_no_remainder="$(printf '%s\n' "$combined_no_remainder" | awk -F '\t' '$1 == "C" { print substr($0, 3) }')"
[[ "$cpu_actual_no_remainder" == "$cpu_expected_no_remainder" ]] \
    || fail 'combined CPU output changed when the remainder row is disabled'
single_pass_no_remainder="$(printf '%s\n' "$fixture" | aggregate_process_payload_rows 5 800 '' ignored 64000 0 1)"
[[ "$single_pass_no_remainder" == "$combined_no_remainder" ]] \
    || fail 'single-pass path changed output when CPU remainder was disabled'

# Empty combined input must produce empty row sections and a valid JSON payload.
empty_rows="$(printf '\n' | aggregate_process_payload_rows 4 800 '' 'System remainder' 64000)"
[[ -z "$empty_rows" ]] || fail "empty input produced unexpected rows: $empty_rows"
empty_single_pass="$(printf '\n' | aggregate_process_payload_rows 4 800 '' 'System remainder' 64000 0 1)"
[[ -z "$empty_single_pass" ]] || fail 'single-pass empty input produced unexpected rows'

# Exercise the actual combined get_top_apps() branch with deterministic inputs.
# The old per-metric aggregator is made fatal after the expected values are built,
# proving that both sections are produced by one combined AWK invocation.
expected_json="$(format_top_apps_payload_json "$cpu_expected" "$mem_expected" 1 1)"
get_process_snapshot() { printf '%s\n' "$fixture"; }
get_cpu_capacity_percent() { printf -v "$1" '%s' 800.0000; }
get_total_memory_kib() { printf -v "$1" '%s' 64000; }
get_system_cpu_load_percent() { printf -v "$1" '%s' 72.0000; }
aggregate_process_rows() { fail 'get_top_apps used the separate per-metric aggregation path'; }
# Wrap the real combined aggregator to assert which algorithm get_top_apps
# selects. The production default uses both the shared row pass and direct
# JSON encoding; explicit opt-outs preserve both compatibility paths.
eval "$(declare -f aggregate_process_payload_rows | sed '1s/^aggregate_process_payload_rows ()/aggregate_process_payload_rows_original ()/')"
expected_single_pass_mode=1
expected_direct_json_mode=1
aggregate_process_payload_rows() {
    [[ "${7:-0}" == "$expected_single_pass_mode" ]] \
        || fail "combined path selected single_pass=${7:-0}; expected $expected_single_pass_mode"
    [[ "${9:-0}" == "$expected_direct_json_mode" ]] \
        || fail "combined path selected direct_json=${9:-0}; expected $expected_direct_json_mode"
    aggregate_process_payload_rows_original "$@"
}
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export XDG_RUNTIME_DIR="$work"
printf 'T\t2000\nC\t100\nS\t18\t30\nL\t40.0000\n' > "$work/quickshell-top-apps-cpu-${UID}.tsv"
export TOP_APPS_PROFILE_FILE="$work/profile.tsv"
export TOP_APPS_PROFILE_RUN_ID=combined-test
unset TOP_APPS_COMBINED_SINGLE_PASS || true
: > "$TOP_APPS_PROFILE_FILE"
actual_json="$(get_top_apps 1 1 1 'System remainder')" || fail 'combined get_top_apps call failed'
[[ "$actual_json" == "$expected_json" ]] \
    || fail "combined get_top_apps JSON differs from the established CPU/RAM payload\nexpected: $expected_json\nactual:   $actual_json"
[[ "$(awk -F '\t' '$2 == "exec_awk" { total += $3 } END { print total + 0 }' "$TOP_APPS_PROFILE_FILE")" == 1 ]] \
    || fail "combined path did not use exactly one AWK aggregation process: $(cat "$TOP_APPS_PROFILE_FILE")"
[[ "$(awk -F '\t' '$2 == "exec_jq" { total += $3 } END { print total + 0 }' "$TOP_APPS_PROFILE_FILE")" == 0 ]] \
    || fail 'default direct JSON path unexpectedly launched jq'

# Explicitly disabling the shared pass must use the legacy grouping and JSON
# wrapper, preserving the established output for rollback.
expected_single_pass_mode=0
expected_direct_json_mode=0
: > "$TOP_APPS_PROFILE_FILE"
export TOP_APPS_COMBINED_SINGLE_PASS=0
actual_json="$(get_top_apps 1 1 1 'System remainder')" \
    || fail 'combined get_top_apps compatibility fallback failed'
unset TOP_APPS_COMBINED_SINGLE_PASS
[[ "$actual_json" == "$expected_json" ]] \
    || fail 'compatibility fallback changed the combined CPU/RAM JSON payload'
[[ "$(awk -F '\t' '$2 == "exec_awk" { total += $3 } END { print total + 0 }' "$TOP_APPS_PROFILE_FILE")" == 1 ]] \
    || fail 'compatibility fallback did not keep a single AWK aggregation process'
[[ "$(awk -F '\t' '$2 == "exec_jq" { total += $3 } END { print total + 0 }' "$TOP_APPS_PROFILE_FILE")" == 1 ]] \
    || fail 'compatibility fallback did not use exactly one jq JSON encoder'

printf 'Top Apps combined CPU/RAM aggregation equivalence, production single-pass default and fallback: OK\n'
