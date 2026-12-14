#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'Top Apps CPU aggregate/format single pass: FAIL: %s\n' "$1" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
mkdir -p "$TMP/runtime"
export XDG_RUNTIME_DIR="$TMP/runtime"
cat > "$TMP/bin/awk" <<'WRAPPER'
#!/usr/bin/env bash
printf 'awk\n' >> "$AWK_CALL_LOG"
exec /usr/bin/awk "$@"
WRAPPER
chmod +x "$TMP/bin/awk"
export AWK_CALL_LOG="$TMP/awk-calls.log"
export PATH="$TMP/bin:$PATH"
source "$ROOT/scripts/system_monitor.d/top_apps.sh"

fixture=$'alpha\t10.5000\t1024\t101\t1\t-\t-\n'\
$'beta\t15.0000\t2048\t102\t1\t-\t-\n'\
$'gamma\t5.0000\t512\t103\t1\t-\t-\n'\
$'delta\t4.0000\t256\t104\t1\t-\t-\n'\
$'epsilon\t3.0000\t128\t105\t1\t-\t-\n'\
$'zeta\t2.0000\t64\t106\t1\t-\t-'
capacity=800
load=60
label='System remainder'

# Compare the new single-process path byte-for-byte against the established
# aggregate -> remainder -> format composition.
ranked="$(printf '%s\n' "$fixture" | aggregate_process_rows cpu 4)"
legacy_formatted="$(format_top_apps_cpu_rows_with_remainder_tsv "$ranked" "$load" "$capacity" "$label")"
: > "$AWK_CALL_LOG"
fused_formatted="$(printf '%s\n' "$fixture" | aggregate_process_rows cpu 4 "$capacity" "$load" "$label")"
[[ "$fused_formatted" == "$legacy_formatted" ]] || fail "fused CPU output changed legacy composition: [$fused_formatted] != [$legacy_formatted]"
[[ "$(wc -l < "$AWK_CALL_LOG")" -eq 1 ]] || fail "CPU grouping, formatting and remainder should use one AWK process, got $(wc -l < "$AWK_CALL_LOG")"

# Disabling the remainder still returns exactly five formatted application
# groups, matching the old aggregate -> format path.
ranked="$(printf '%s\n' "$fixture" | aggregate_process_rows cpu 5)"
legacy_formatted="$(format_top_apps_rows_tsv "$ranked" cpu "$capacity")"
: > "$AWK_CALL_LOG"
fused_formatted="$(printf '%s\n' "$fixture" | aggregate_process_rows cpu 5 "$capacity")"
[[ "$fused_formatted" == "$legacy_formatted" ]] || fail "no-remainder CPU output changed: [$fused_formatted] != [$legacy_formatted]"
[[ "$(wc -l < "$AWK_CALL_LOG")" -eq 1 ]] || fail 'no-remainder CPU formatting should use one AWK process'

# Label sanitization and zero-remainder behavior match the established helper.
unsafe_label=$'  Custom\tlabel  '
ranked="$(printf '%s\n' "$fixture" | aggregate_process_rows cpu 4)"
legacy_formatted="$(format_top_apps_cpu_rows_with_remainder_tsv "$ranked" "$load" "$capacity" "$unsafe_label")"
fused_formatted="$(printf '%s\n' "$fixture" | aggregate_process_rows cpu 4 "$capacity" "$load" "$unsafe_label")"
[[ "$fused_formatted" == "$legacy_formatted" ]] || fail 'custom remainder label sanitization changed legacy output'
printf '%s\n' "$fused_formatted" | awk -F '\t' '$1 == "Custom label" { found=1 } END { exit !found }' || fail 'sanitized custom remainder label was not emitted'
zero_load="$(printf '%s\n' "$fixture" | aggregate_process_rows cpu 4 "$capacity" 0 "$unsafe_label")"
[[ "$(printf '%s\n' "$zero_load" | awk -F '\t' '$1 == "Custom label" { count++ } END { print count + 0 }')" -eq 0 ]] || fail 'zero remainder unexpectedly emitted a residual row'

collector_body="$(sed -n '/^get_top_apps() {/,/^}/p' "$ROOT/scripts/system_monitor.d/top_apps.sh")"
grep -Fq 'aggregate_process_rows cpu "$cpu_row_limit"' <<< "$collector_body" || fail 'live CPU path does not use fused aggregation/formatting'
! grep -Fq 'format_top_apps_cpu_rows_with_remainder_tsv' <<< "$collector_body" || fail 'live CPU path still launches the separate formatting pass'

# Exercise the actual get_top_apps wiring with deterministic system load and
# capacity so the JSON contains the same four apps plus residual row.
get_process_snapshot() { printf '%b' "$fixture"; }
get_cpu_capacity_percent() { printf -v "$1" '%s' "$capacity"; }
get_system_cpu_load_percent() { printf -v "$1" '%s' "$load"; }
output="$(get_top_apps 1 0 1 "$label")" || fail 'live get_top_apps CPU path failed'
jq -e --arg label "$label" '
  (.cpu | length == 5) and
  .cpu[0].name == "beta" and
  .cpu[4].name == $label and
  .cpu[4].processCount == 1 and
  (.cpu[4].ratio > 0.55 and .cpu[4].ratio < 0.56)
' <<< "$output" >/dev/null || fail "live get_top_apps output changed: $output"
output="$(get_top_apps 1 0 0)" || fail 'live get_top_apps no-remainder CPU path failed'
jq -e '.cpu | length == 5 and .[0].name == "beta" and (map(.name) | index("System remainder") == null)' \
  <<< "$output" >/dev/null || fail "live no-remainder output changed: $output"

echo 'Top Apps CPU aggregation, ranking, formatting and optional remainder share one AWK pass: OK'
