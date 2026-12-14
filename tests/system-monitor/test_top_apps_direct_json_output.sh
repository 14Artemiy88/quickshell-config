#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'Top Apps direct JSON output: FAIL: %s\n' "$*" >&2; exit 1; }
source "$ROOT/scripts/system_monitor.d/top_apps.sh"
REAL_JQ="$(command -v jq)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
mkdir -p "$TMP/runtime"
export XDG_RUNTIME_DIR="$TMP/runtime"
cat > "$TMP/bin/jq" <<'WRAP'
#!/usr/bin/env bash
printf 'jq\n' >> "$TOP_APPS_JQ_LOG"
exec "$REAL_JQ" "$@"
WRAP
chmod 700 "$TMP/bin/jq"
export REAL_JQ TOP_APPS_JQ_LOG="$TMP/jq.log"
export PATH="$TMP/bin:$PATH"

# Include browser helpers, IDE cgroup ownership, UTF-8, quotes, backslashes
# and non-JSON control bytes. The latter must be escaped by the direct encoder.
get_process_snapshot() {
    printf 'app "alpha"\t70.3456\t2048\t101\t1\t-\t-\n'
    printf 'app\\path\t60.1250\t1024\t102\t1\t-\t-\n'
    printf 'приложение\t18.5000\t3072\t103\t1\t-\t-\n'
    printf 'ctrl\001name\t90.0000\t128\t104\t1\t-\t-\n'
    printf 'del\177name\t110.0000\t512\t105\t1\t-\t-\n'
    printf 'goland\t40.1250\t4194304\t200\t1\t/user.slice/ide-goland.scope\t/usr/bin/goland -Didea.paths.selector=goland\n'
    printf 'java\t8.5000\t1048576\t201\t200\t/user.slice/ide-goland.scope\t-\n'
    printf 'firefox\t20.1250\t3145728\t300\t1\t-\t-\n'
    printf 'Isolated Web Co\t3.2500\t524288\t301\t300\t-\t-\n'
}
get_cpu_capacity_percent() { printf -v "$1" '%s' '800.0000'; }
get_system_cpu_load_percent() { printf -v "$1" '%s' '45.0000'; }
get_total_memory_kib() { printf -v "$1" '%s' '16384'; }

# Direct AWK JSON is the production default and must avoid the jq child.
unset TOP_APPS_DIRECT_JSON || true
: > "$TOP_APPS_JQ_LOG"
direct="$(get_top_apps 1 1 0)" || fail 'default direct JSON CPU/RAM poll failed'
[[ ! -s "$TOP_APPS_JQ_LOG" ]] || fail 'default combined poll unexpectedly launched jq'

# Explicit rollback must reproduce the established TSV + Bash + jq output.
: > "$TOP_APPS_JQ_LOG"
TOP_APPS_DIRECT_JSON=0 legacy="$(get_top_apps 1 1 0)" || fail 'legacy combined CPU/RAM poll failed'
[[ "$direct" == "$legacy" ]] || fail 'default direct JSON differs byte-for-byte from Bash TSV + jq reference'
[[ "$(wc -l < "$TOP_APPS_JQ_LOG")" -eq 1 ]] || fail 'explicit legacy mode should use exactly one jq call'

# Explicitly selecting direct mode must keep the same output and avoid jq.
: > "$TOP_APPS_JQ_LOG"
TOP_APPS_DIRECT_JSON=1 explicit_direct="$(get_top_apps 1 1 0)" || fail 'explicit direct JSON poll failed'
[[ "$explicit_direct" == "$direct" ]] || fail 'explicit and default direct JSON differ'
[[ ! -s "$TOP_APPS_JQ_LOG" ]] || fail 'explicit direct JSON path unexpectedly launched jq'

# Default-path profiling must report one AWK and no jq for direct JSON.
: > "$TOP_APPS_JQ_LOG"
: > "$TMP/profile.tsv"
TOP_APPS_PROFILE_FILE="$TMP/profile.tsv"
TOP_APPS_PROFILE_RUN_ID=default_direct
unset TOP_APPS_DIRECT_JSON
get_top_apps 1 1 0 >/dev/null || fail 'profiled default direct JSON poll failed'
grep -Fqx $'default_direct\texec_awk\t1' "$TMP/profile.tsv" || fail 'default direct JSON profile did not count its AWK process'
! grep -Fq $'default_direct\texec_jq\t' "$TMP/profile.tsv" || fail 'default direct JSON profile unexpectedly counted jq'
grep -Eq $'^default_direct\tcombined_json_awk_us\t[0-9]+$' "$TMP/profile.tsv" || fail 'default direct JSON stage timing is missing'
unset TOP_APPS_PROFILE_FILE TOP_APPS_PROFILE_RUN_ID TOP_APPS_DIRECT_JSON
"$REAL_JQ" -e '
  (.cpu | length) == 5 and (.mem | length) == 5 and
  any(.cpu[]; .name == "app \"alpha\"") and
  any(.cpu[]; .name == "app \"alpha\"") and
  any(.cpu[]; .name == "app\\path") and
  any(.cpu[]; .name == "ctrl\u0001name") and
  any(.cpu[]; .name == "del\u007fname") and
  any(.cpu[]; .name == "goland") and
  any(.mem[]; .name == "приложение") and
  all(.cpu[]; (.processCount | type) == "number" and (.ratio | type) == "number") and
  all(.mem[]; (.processCount | type) == "number" and (.ratio | type) == "number")
' <<< "$direct" >/dev/null || fail "direct JSON schema/content invalid: $direct"

# Empty snapshots still produce the same two empty arrays in both modes.
get_process_snapshot() { :; }
: > "$TOP_APPS_JQ_LOG"
unset TOP_APPS_DIRECT_JSON
empty_direct="$(get_top_apps 1 1 1)" || fail 'empty default direct poll failed'
[[ "$empty_direct" == '{"cpu":[],"mem":[],"cpu_ready":false,"mem_ready":true}' ]] || fail 'empty default direct payload/readiness invalid'
[[ ! -s "$TOP_APPS_JQ_LOG" ]] || fail 'empty default direct path unexpectedly launched jq'
: > "$TOP_APPS_JQ_LOG"
TOP_APPS_DIRECT_JSON=0 empty_legacy="$(get_top_apps 1 1 1)" || fail 'empty legacy poll failed'
[[ "$empty_direct" == "$empty_legacy" ]] || fail 'empty legacy payload differs from default direct result'
[[ "$(wc -l < "$TOP_APPS_JQ_LOG")" -eq 1 ]] || fail 'empty explicit legacy path should use one jq call'

# Explicitly disabling the shared single-pass path must ignore the experimental
# direct encoder and fall back to the established JSON wrapper.
get_process_snapshot() {
    printf 'app-one\t12.0000\t2048\t11\t1\t-\t-\napp-two\t8.0000\t1024\t12\t1\t-\t-\n'
}
: > "$TOP_APPS_JQ_LOG"
TOP_APPS_COMBINED_SINGLE_PASS=0 TOP_APPS_DIRECT_JSON=1 fallback="$(get_top_apps 1 1 0)" || fail 'single-pass fallback poll failed'
[[ "$(wc -l < "$TOP_APPS_JQ_LOG")" -eq 1 ]] || fail 'direct JSON must not bypass the explicit legacy single-pass fallback'
"$REAL_JQ" -e '(.cpu|length)==2 and (.mem|length)==2' <<< "$fallback" >/dev/null || fail 'fallback payload invalid'

echo 'Top Apps direct JSON output: default AWK, explicit jq rollback, byte-identical, control/UTF-8 safe, fallback preserved'
