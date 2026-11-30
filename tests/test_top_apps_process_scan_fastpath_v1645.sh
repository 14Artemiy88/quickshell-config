#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
fail() { printf 'Top Apps process scan fast path v1645: FAIL: %s\n' "$1" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || fail 'jq is required'
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/runtime" "$work/proc" "$work/bin"
export XDG_RUNTIME_DIR="$work/runtime"
export TOP_APPS_PROC_ROOT="$work/proc"
export TOP_APPS_PROC_STAT="$work/proc/stat"
cat > "$work/bin/ps" <<'PS'
#!/usr/bin/env bash
cat "$MOCK_PS_FIXTURE"
PS
chmod +x "$work/bin/ps"
export MOCK_PS_FIXTURE="$work/ps-fixture"
export PATH="$work/bin:$PATH"
cat > "$MOCK_PS_FIXTURE" <<'FIXTURE'
401 1 4096 /user.slice/user-1000.slice/app-foo.scope java process with spaces
402 1 2048 legacy-app
403 1 512 /system.slice/worker.scope worker service with spaces
404 1 256 /system.slice/missing.scope vanished process
FIXTURE

# A minimal valid /proc/<pid>/stat record. Field 14/15 are utime/stime and
# field 22 is starttime; all fixtures use stable, distinct PIDs.
for spec in '401 java 100 20 12345' '402 legacy-app 50 10 23456' '403 worker 70 30 34567'; do
    read -r pid comm utime stime starttime <<< "$spec"
    mkdir -p "$TOP_APPS_PROC_ROOT/$pid"
    printf '%s (%s) S 1 %s %s 0 0 0 0 0 0 0 %s %s 0 0 20 0 1 0 %s 8192 4\n' \
        "$pid" "$comm" "$pid" "$pid" "$utime" "$stime" "$starttime" \
        > "$TOP_APPS_PROC_ROOT/$pid/stat"
done
printf 'cpu 100 0 100 100 0 0 0 0 0 0\n' > "$TOP_APPS_PROC_STAT"

source "$ROOT/scripts/system_monitor.d/top_apps.sh"
snapshot="$(get_process_snapshot 1 2>"$work/stderr")" || fail 'CPU snapshot failed'
[[ ! -s "$work/stderr" ]] || fail "disappeared PID produced stderr noise: $(cat "$work/stderr")"

printf '%s\n' "$snapshot" | awk -F '\t' \
    '$1 == "java process with spaces" && $3 == 4096 && $4 == 401 && $5 == 1 && $6 == "/user.slice/user-1000.slice/app-foo.scope" { found=1 } END { exit !found }' \
    || fail "cgroup + spaced comm row was not preserved: $snapshot"
printf '%s\n' "$snapshot" | awk -F '\t' \
    '$1 == "legacy-app" && $3 == 2048 && $4 == 402 && $6 == "-" { found=1 } END { exit !found }' \
    || fail "four-column legacy ps row changed: $snapshot"
printf '%s\n' "$snapshot" | awk -F '\t' \
    '$1 == "worker service with spaces" && $3 == 512 && $4 == 403 && $6 == "/system.slice/worker.scope" { found=1 } END { exit !found }' \
    || fail "spaced process comm was not preserved: $snapshot"
if printf '%s\n' "$snapshot" | awk -F '\t' '$4 == 404 { found=1 } END { exit !found }'; then
    fail 'a process that disappeared before /proc stat read was included'
fi

state="$XDG_RUNTIME_DIR/quickshell-top-apps-cpu-${UID}.tsv"
[[ "$(awk -F '\t' '$1 == "P" { n++ } END { print n+0 }' "$state")" == 3 ]] \
    || fail "expected three valid process baselines in state: $(cat "$state")"

snapshot_body="$(sed -n '/^_get_process_snapshot_unlocked() {/,/^}/p' "$ROOT/scripts/system_monitor.d/top_apps.sh")"
grep -Fq 'read -r pid ppid rss cgroup comm <<< "$line"' <<< "$snapshot_body" \
    || fail 'process table fields are not parsed in one read'
! grep -Fq '[[ -r "$proc_root/$pid/stat" ]]' <<< "$snapshot_body" \
    || fail 'redundant readability probe was reintroduced before stat read'
! grep -Fq 'read -r pid ppid rss ps_remainder' <<< "$snapshot_body" \
    || fail 'two-step process table parsing was reintroduced'

echo 'Top Apps process scan single-read parsing, /proc race handling and legacy row compatibility: OK'
