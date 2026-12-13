#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
fail() { printf 'Top Apps RAM-only streaming fast path: FAIL: %s\n' "$*" >&2; exit 1; }
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/runtime" "$TMP/proc"
REAL_CAT="$(command -v cat)"
REAL_MKTEMP="$(command -v mktemp)"
export REAL_CAT REAL_MKTEMP
export XDG_RUNTIME_DIR="$TMP/runtime"
export TOP_APPS_PROC_ROOT="$TMP/proc"
export TOP_APPS_PROC_STAT="$TMP/proc/stat"
printf 'cpu 100 0 100 100 0 0 0 0 0 0\n' > "$TOP_APPS_PROC_STAT"
export MOCK_PS_FIXTURE="$TMP/ps-fixture"
export MOCK_PS_LOG="$TMP/ps-log"
: > "$MOCK_PS_LOG"
printf '101 1 4096 ram-app\n202 1 2048 second-app\n303 101 8192 app with spaces\ninvalid row\n' > "$MOCK_PS_FIXTURE"
export MOCK_CAT_LOG="$TMP/cat-log"
export MOCK_SNAPSHOT_MKTEMP_LOG="$TMP/snapshot-mktemp-log"
: > "$MOCK_CAT_LOG"
: > "$MOCK_SNAPSHOT_MKTEMP_LOG"

cat > "$TMP/bin/ps" <<'MOCK_PS'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MOCK_PS_LOG"
cat "$MOCK_PS_FIXTURE"
MOCK_PS
cat > "$TMP/bin/cat" <<'MOCK_CAT'
#!/usr/bin/env bash
for arg in "$@"; do
    case "$arg" in
        */top-apps-current.*) printf 'cat\n' >> "$MOCK_CAT_LOG" ;;
    esac
done
exec "$REAL_CAT" "$@"
MOCK_CAT
cat > "$TMP/bin/mktemp" <<'MOCK_MKTEMP'
#!/usr/bin/env bash
for arg in "$@"; do
    case "$arg" in
        */top-apps-previous.*|*/top-apps-current.*)
            printf '%s\n' "${arg##*/}" >> "$MOCK_SNAPSHOT_MKTEMP_LOG" ;;
    esac
done
exec "$REAL_MKTEMP" "$@"
MOCK_MKTEMP
chmod +x "$TMP/bin/ps" "$TMP/bin/cat" "$TMP/bin/mktemp"
PATH="$TMP/bin:$PATH"
export PATH
source "$ROOT/scripts/system_monitor.d/top_apps.sh"

uid="${UID:-$(id -u)}"
state="$XDG_RUNTIME_DIR/quickshell-top-apps-cpu-${uid}.tsv"
printf 'T\t999999\nP\t101\t12345\t800\n' > "$state"
snapshot="$(get_process_snapshot 0)" || fail 'RAM-only snapshot failed'
[[ "$snapshot" == $'ram-app\t0.0000\t4096\t101\t1\nsecond-app\t0.0000\t2048\t202\t1\napp with spaces\t0.0000\t8192\t303\t101' ]] || fail "RAM-only rows changed: $snapshot"
grep -Fq 'pid,ppid,rss,comm' "$MOCK_PS_LOG" || fail 'RAM-only fast path still requests cgroup metadata'
! grep -Fq 'pid,ppid,rss,cgroup,comm' "$MOCK_PS_LOG" || fail 'RAM-only fast path unexpectedly requests cgroup metadata'
[[ ! -s "$MOCK_CAT_LOG" ]] || fail 'RAM-only poll still launches cat to return an intermediate snapshot'
[[ ! -s "$MOCK_SNAPSHOT_MKTEMP_LOG" ]] || fail "RAM-only poll still creates CPU-only snapshot temp files: $(<"$MOCK_SNAPSHOT_MKTEMP_LOG")"
[[ "$(<"$state")" == $'T\t-1' ]] || fail "RAM-only poll did not reset the CPU baseline: $(<"$state")"

# Even an empty RAM-only snapshot must invalidate CPU history: retaining it
# would make the first CPU sample after a long inactive interval stale.
cat > "$TMP/bin/ps" <<'MOCK_EMPTY_PS'
#!/usr/bin/env bash
exit 0
MOCK_EMPTY_PS
chmod +x "$TMP/bin/ps"
printf 'T\t123\nP\t303\t555\t10\n' > "$state"
snapshot="$(get_process_snapshot 0)" || fail 'empty RAM-only snapshot returned an error'
[[ -z "$snapshot" ]] || fail "empty process inventory should remain empty: $snapshot"
[[ "$(<"$state")" == $'T\t-1' ]] || fail "empty RAM-only inventory did not invalidate the stale CPU baseline: $(<"$state")"
[[ ! -s "$MOCK_CAT_LOG" && ! -s "$MOCK_SNAPSHOT_MKTEMP_LOG" ]] || fail 'empty RAM-only poll launched cat or created CPU-only snapshot files'

# Re-enabling CPU after the empty RAM-only interval must establish a fresh
# baseline instead of calculating against the stale pre-disable process state.
mkdir -p "$TOP_APPS_PROC_ROOT/303"
printf '303 (reenabled-app) S 1 303 303 0 0 0 0 0 0 0 100 0 0 0 20 0 1 0 12345 8192 4\n' \
    > "$TOP_APPS_PROC_ROOT/303/stat"
printf '303 1 2048 reenabled-app\n' > "$MOCK_PS_FIXTURE"
cat > "$TMP/bin/ps" <<'MOCK_REENABLED_PS'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MOCK_PS_LOG"
cat "$MOCK_PS_FIXTURE"
MOCK_REENABLED_PS
chmod +x "$TMP/bin/ps"
reenabled_snapshot="$(get_process_snapshot 1)" || fail 'CPU snapshot failed after RAM-only mode'
grep -Fq 'pid,ppid,rss,comm' "$MOCK_PS_LOG" || fail 're-enabled CPU snapshot did not use lean ps inventory'
! grep -Fq 'cgroup' "$MOCK_PS_LOG" || fail 're-enabled CPU snapshot still requested per-process cgroup metadata'
printf '%s\n' "$reenabled_snapshot" | awk -F '\t' '$1 == "reenabled-app" && $2 == "0.0000" { found=1 } END { exit !found }' \
    || fail "re-enabled CPU poll reused an old interval instead of starting at zero: $reenabled_snapshot"
grep -Fqx $'P\t303\t12345\t100' "$state" || fail 're-enabled CPU poll did not publish a fresh process baseline'

echo 'Top Apps RAM-only streaming fast path: OK'
