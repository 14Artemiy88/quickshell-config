#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
cleanup() {
    if [[ -n "${cava_script_pid:-}" ]]; then
        kill -TERM "$cava_script_pid" 2>/dev/null || true
        wait "$cava_script_pid" 2>/dev/null || true
    fi
    if [[ -n "${cava_pid:-}" ]]; then
        kill -KILL "$cava_pid" 2>/dev/null || true
    fi
    rm -rf -- "$TMP"
}
trap cleanup EXIT
fail() { printf 'CAVA stubborn-child shutdown: FAIL: %s\n' "$*" >&2; exit 1; }

mkdir -p "$TMP/bin" "$TMP/tmp"
real_awk="$(command -v awk)"
real_sleep="$(command -v sleep)"
cat > "$TMP/bin/cava" <<'MOCK_CAVA'
#!/usr/bin/env bash
trap '' TERM
printf '%s\n' "$BASHPID" > "$CAVA_TEST_PID_FILE"
exec "$CAVA_TEST_REAL_SLEEP" 30
MOCK_CAVA
cat > "$TMP/bin/awk" <<'MOCK_AWK'
#!/usr/bin/env bash
printf '%s\n' "$BASHPID" > "$CAVA_TEST_AWK_PID_FILE"
exec "$CAVA_TEST_REAL_AWK" "$@"
MOCK_AWK
chmod +x "$TMP/bin/cava" "$TMP/bin/awk"

PATH="$TMP/bin:$PATH" TMPDIR="$TMP/tmp" \
CAVA_TEST_PID_FILE="$TMP/cava.pid" CAVA_TEST_AWK_PID_FILE="$TMP/awk.pid" \
CAVA_TEST_REAL_SLEEP="$real_sleep" CAVA_TEST_REAL_AWK="$real_awk" \
    "$ROOT/scripts/cava" 75 30 > "$TMP/output" 2> "$TMP/error" &
cava_script_pid=$!
for _ in {1..200}; do
    [[ -s "$TMP/cava.pid" && -s "$TMP/awk.pid" ]] && break
    command -p sleep 0.01
done
[[ -s "$TMP/cava.pid" && -s "$TMP/awk.pid" ]] || fail 'both CAVA children did not start'
cava_pid="$(<"$TMP/cava.pid")"
awk_pid="$(<"$TMP/awk.pid")"
cava_tmp_dir="$(find "$TMP/tmp" -mindepth 1 -maxdepth 1 -type d -name 'qsw-cava.*' -print -quit)"
[[ -n "$cava_tmp_dir" && -p "$cava_tmp_dir/raw" ]] || fail 'CAVA private FIFO directory is missing'

shutdown_started=$SECONDS
kill -TERM "$cava_script_pid"
if wait "$cava_script_pid"; then
    fail 'CAVA wrapper ignored SIGTERM'
else
    status=$?
    [[ "$status" -eq 143 ]] || fail "wrapper exited with $status instead of 143"
fi
cava_script_pid=""
for child_pid in "$cava_pid" "$awk_pid"; do
    if kill -0 "$child_pid" 2>/dev/null; then
        fail "CAVA child $child_pid survived bounded shutdown"
    fi
done
[[ $((SECONDS - shutdown_started)) -lt 3 ]] || fail 'shutdown exceeded bounded grace'
if find "$TMP/tmp" -mindepth 1 -maxdepth 1 -type d -name 'qsw-cava.*' -print -quit | grep -q .; then
    fail 'CAVA private FIFO/config directory remained after shutdown'
fi

printf 'CAVA stubborn-child shutdown: TERM-ignoring child is killed and FIFO directory removed: OK\n'
