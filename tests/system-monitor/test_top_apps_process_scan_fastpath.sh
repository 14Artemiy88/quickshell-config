#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
fail() { printf 'Top Apps process scan fast path: FAIL: %s\n' "$1" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || fail 'jq is required'
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/runtime" "$work/proc" "$work/bin"
export XDG_RUNTIME_DIR="$work/runtime"
export TOP_APPS_PROC_ROOT="$work/proc"
export TOP_APPS_PROC_STAT="$work/proc/stat"
cat > "$work/bin/ps" <<'PS'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MOCK_PS_LOG"
cat "$MOCK_PS_FIXTURE"
PS
chmod +x "$work/bin/ps"
cat > "$work/bin/getconf" <<'GETCONF'
#!/usr/bin/env bash
printf '%s\n' "$1" >> "$GETCONF_LOG"
case "${1:-}" in
    CLK_TCK) printf '100\n' ;;
    PAGESIZE) printf '4096\n' ;;
    *) exit 2 ;;
esac
GETCONF
chmod +x "$work/bin/getconf"
export GETCONF_LOG="$work/getconf-log"
: > "$GETCONF_LOG"
export MOCK_PS_FIXTURE="$work/ps-fixture"
export MOCK_PS_LOG="$work/ps-log"
: > "$MOCK_PS_LOG"
export PATH="$work/bin:$PATH"
cat > "$MOCK_PS_FIXTURE" <<'FIXTURE'
401 1 4096 java process with spaces
402 1 2048 legacy-app
403 1 512 worker service with spaces
404 1 256 vanished process
405 401 1024 compiler-parent
406 405 512 compiler-leaf
FIXTURE

# The CPU fast path derives PID/PPID/RSS/comm from each /proc stat file.
write_stat() {
    local pid="$1" comm="$2" ppid="$3" utime="$4" stime="$5" starttime="$6" rss_pages="$7"
    mkdir -p "$TOP_APPS_PROC_ROOT/$pid"
    printf '%s (%s) S %s %s %s 0 0 0 0 0 0 0 %s %s 0 0 20 0 1 0 %s 8192 %s\n' \
        "$pid" "$comm" "$ppid" "$pid" "$pid" "$utime" "$stime" "$starttime" "$rss_pages" \
        > "$TOP_APPS_PROC_ROOT/$pid/stat"
}
write_stat 401 'java' 1 100 20 12345 1024
write_stat 402 'legacy-app' 1 50 10 23456 512
write_stat 403 'worker service with spaces' 1 70 30 34567 128
# PID 404 intentionally has no stat file: the glob cannot include a vanished entry.
write_stat 405 'compiler-parent' 401 40 10 45678 64
write_stat 406 'compiler-leaf' 405 30 10 56789 32
write_stat 407 'worker ) service' 1 20 5 67890 16
printf '0::/user.slice/user-1000.slice/app-foo.scope\n' > "$TOP_APPS_PROC_ROOT/401/cgroup"
printf '7:name=systemd:/system.slice/worker.scope\n' > "$TOP_APPS_PROC_ROOT/403/cgroup"
printf '0::/user.slice/user-1000.slice/app-foo.scope\n' > "$TOP_APPS_PROC_ROOT/405/cgroup"
printf '0::/user.slice/user-1000.slice/app-foo.scope\n' > "$TOP_APPS_PROC_ROOT/406/cgroup"
printf 'cpu 100 0 100 100 0 0 0 0 0 0\n' > "$TOP_APPS_PROC_STAT"

source "$ROOT/scripts/system_monitor.d/top_apps.sh"
export TOP_APPS_PROFILE_FILE="$work/profile.tsv"
export TOP_APPS_PROFILE_RUN_ID=procfs-cgroup
snapshot="$(get_process_snapshot 1 2>"$work/stderr")" || fail 'CPU snapshot failed'
unset TOP_APPS_PROFILE_FILE TOP_APPS_PROFILE_RUN_ID
[[ ! -s "$work/stderr" ]] || fail "disappeared PID produced stderr noise: $(cat "$work/stderr")"

printf '%s\n' "$snapshot" | awk -F '\t' \
    '$1 == "java" && $3 == 4096 && $4 == 401 && $5 == 1 && $6 == "/user.slice/user-1000.slice/app-foo.scope" { found=1 } END { exit !found }' \
    || fail "procfs-resolved cgroup + spaced comm row was not preserved: $snapshot"
printf '%s\n' "$snapshot" | awk -F '\t' \
    '$1 == "legacy-app" && $3 == 2048 && $4 == 402 && $6 == "-" { found=1 } END { exit !found }' \
    || fail "four-column legacy ps row changed: $snapshot"
printf '%s\n' "$snapshot" | awk -F '\t' \
    '$1 == "worker service with spaces" && $3 == 512 && $4 == 403 && $6 == "/system.slice/worker.scope" { found=1 } END { exit !found }' \
    || fail "spaced process comm was not preserved: $snapshot"
printf '%s\n' "$snapshot" | awk -F '\t' \
    '$1 == "worker ) service" && $4 == 407 { found=1 } END { exit !found }' \
    || fail "comm containing a closing parenthesis was not parsed: $snapshot"
if printf '%s\n' "$snapshot" | awk -F '\t' '$4 == 404 { found=1 } END { exit !found }'; then
    fail 'a process that disappeared before /proc stat read was included'
fi

state="$XDG_RUNTIME_DIR/quickshell-top-apps-cpu-${UID}.tsv"
[[ "$(awk -F '\t' '$1 == "P" { n++ } END { print n+0 }' "$state")" == 6 ]] \
    || fail "expected five valid process baselines in state: $(cat "$state")"
[[ "$(awk -F '\t' '$2 == "cgroup_lookups" { print $3; exit }' "$work/profile.tsv")" == 6 ]] \
    || fail "cgroup lookups should cover every valid process stat row: $(cat "$work/profile.tsv")"
[[ ! -s "$MOCK_PS_LOG" ]] || fail 'default CPU procfs inventory unexpectedly launched ps'

printf '%s\n' "$snapshot" | awk -F '\t' '$1 == "compiler-parent" && $5 == 401 && $6 == "/user.slice/user-1000.slice/app-foo.scope" { found=1 } END { exit !found }' \
    || fail "a live parent process lost its cgroup metadata: $snapshot"
printf '%s\n' "$snapshot" | awk -F '\t' '$1 == "compiler-leaf" && $5 == 405 && $6 == "/user.slice/user-1000.slice/app-foo.scope" { found=1 } END { exit !found }' \
    || fail "an ordinary leaf lost its cgroup fallback metadata: $snapshot"

# A second sample must compute a positive interval delta from the AWK-loaded
# prior PID baseline, rather than emitting lifetime CPU or zero for every PID.
# Once the next state is atomically moved into place, no per-poll rm process is
# needed for that consumed temporary path.
sleep 0.15
printf '%s (%s) S 1 %s %s 0 0 0 0 0 0 0 150 30 0 0 20 0 1 0 %s 8192 4\n' \
    401 java 401 401 12345 > "$TOP_APPS_PROC_ROOT/401/stat"
export TOP_APPS_PROFILE_FILE="$work/second-profile.tsv"
export TOP_APPS_PROFILE_RUN_ID=second-poll
snapshot_after="$(get_process_snapshot 1)" || fail 'second CPU snapshot failed'
unset TOP_APPS_PROFILE_FILE TOP_APPS_PROFILE_RUN_ID
printf '%s\n' "$snapshot_after" | awk -F '\t' '$4 == 401 && $2 + 0 > 0 { found=1 } END { exit !found }' \
    || fail "AWK process scan did not calculate the PID CPU delta: $snapshot_after"
[[ "$(awk -F '\t' '$2 == "exec_rm" { total += $3 } END { print total + 0 }' "$work/second-profile.tsv")" == 0 ]] \
    || fail 'normal snapshot still launches rm for the state path already consumed by mv'
[[ "$(wc -l < "$GETCONF_LOG")" == 2 ]] || fail 'CLK_TCK/page size were not cached after the first procfs poll'

# When the stat inventory has no possible IDE root, cgroup ownership cannot
# be used by the aggregator. Keep cgroup files present in the fixture and
# verify the collector skips all per-PID cgroup opens in this common case.
mkdir -p "$work/no-ide-proc" "$work/no-ide-runtime"
write_stat_no_ide() {
    local pid="$1" comm="$2" ppid="$3"
    mkdir -p "$work/no-ide-proc/$pid"
    printf '%s (%s) S %s %s %s 0 0 0 0 0 0 0 10 2 0 0 20 0 1 0 12346 8192 8\n' \
        "$pid" "$comm" "$ppid" "$pid" "$pid" > "$work/no-ide-proc/$pid/stat"
    printf '0::/user.slice/user-1000.slice/app-plain.scope\n' > "$work/no-ide-proc/$pid/cgroup"
}
write_stat_no_ide 601 plain-worker 1
write_stat_no_ide 602 plain-child 601
saved_proc_root="$TOP_APPS_PROC_ROOT"
saved_runtime_dir="$XDG_RUNTIME_DIR"
export TOP_APPS_PROC_ROOT="$work/no-ide-proc" XDG_RUNTIME_DIR="$work/no-ide-runtime"
export TOP_APPS_PROFILE_FILE="$work/no-ide-profile.tsv" TOP_APPS_PROFILE_RUN_ID=no-ide
no_ide_snapshot="$(get_process_snapshot 1)" || fail 'no-IDE procfs snapshot failed'
unset TOP_APPS_PROFILE_FILE TOP_APPS_PROFILE_RUN_ID
export TOP_APPS_PROC_ROOT="$saved_proc_root" XDG_RUNTIME_DIR="$saved_runtime_dir"
[[ "$(awk -F '\t' '$2 == "cgroup_lookups" { print $3; exit }' "$work/no-ide-profile.tsv")" == 0 ]] \
    || fail "no-IDE scan should skip cgroup lookups: $(cat "$work/no-ide-profile.tsv")"
printf '%s\n' "$no_ide_snapshot" | awk -F '\t' 'NF >= 7 && $6 != "-" { bad=1 } END { exit bad }' \
    || fail "no-IDE rows should carry the neutral cgroup marker: $no_ide_snapshot"


snapshot_body="$(sed -n '/^_get_process_snapshot_unlocked() {/,/^}/p' "$ROOT/scripts/system_monitor.d/top_apps.sh")"
grep -Fq 'calculate_process_cpu_snapshot_from_procfs' <<< "$snapshot_body" \
    || fail 'CPU process scan does not use the direct procfs AWK scanner'
! grep -Fq '[[ -r "$proc_root/$pid/stat" ]]' <<< "$snapshot_body" \
    || fail 'redundant readability probe was reintroduced before stat read'
! grep -Fq 'read -r pid ppid rss ps_remainder' <<< "$snapshot_body" \
    || fail 'two-step process table parsing was reintroduced'

printf '%s\n' "$snapshot" | awk -F '\t' '$1 == "legacy-app" && $6 == "-" { found=1 } END { exit !found }' \
    || fail "missing cgroup file was not handled safely: $snapshot"

# Keep the old ps inventory as an explicit fallback/A-B mode.
mkdir -p "$work/ps-runtime"
ps_snapshot="$(TOP_APPS_CPU_INVENTORY=ps XDG_RUNTIME_DIR="$work/ps-runtime" get_process_snapshot 1)" \
    || fail 'legacy ps inventory fallback failed'
printf '%s\n' "$ps_snapshot" | awk -F '\t' \
    '$1 == "java process with spaces" && $3 == 4096 && $4 == 401 { found=1 } END { exit !found }' \
    || fail "legacy ps fallback changed its inventory contract: $ps_snapshot"
[[ -s "$MOCK_PS_LOG" ]] || fail 'explicit ps fallback did not invoke ps'

echo 'Top Apps AWK process scan, per-process cgroup fallback, /proc race handling and legacy row compatibility: OK'
