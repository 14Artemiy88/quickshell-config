#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
daemon="$ROOT/scripts/cpu_graph_daemon"
fail() { printf 'CPU graph PID temp fast path: FAIL: %s\n' "$*" >&2; exit 1; }

[[ -x "$daemon" ]] || fail 'CPU graph daemon is missing'
work="$(mktemp -d)"
daemon_pid=''
cleanup() {
    if [[ -n "$daemon_pid" ]]; then
        kill -TERM "$daemon_pid" 2>/dev/null || true
        wait "$daemon_pid" 2>/dev/null || true
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT

# Exercise the helper by itself first: exclusive creation, 0600 permissions,
# symlink/collision safety, and preserving the caller's noclobber setting.
helper_body="$(sed -n '/^create_private_state_temp() {/,/^}/p' "$daemon")"
[[ -n "$helper_body" ]] || fail 'private temp helper is missing'
eval "$helper_body"
umask 077
old_noclobber=0
[[ "$-" == *C* ]] && old_noclobber=1
private_file="$work/private.state"
create_private_state_temp "$private_file" || fail 'exclusive creation failed for a free path'
[[ -f "$private_file" ]] || fail 'exclusive creation did not create the file'
[[ "$(stat -c %a "$private_file")" == 600 ]] || fail 'private temp permissions are not 0600'
if (( old_noclobber )); then
    [[ "$-" == *C* ]] || fail 'helper disabled caller noclobber'
else
    [[ "$-" != *C* ]] || fail 'helper enabled caller noclobber'
fi
printf 'keep-me\n' > "$work/collision"
if create_private_state_temp "$work/collision" 2>/dev/null; then
    fail 'helper accepted an existing file path'
fi
[[ "$(cat "$work/collision")" == keep-me ]] || fail 'existing file was truncated'
printf 'target-keep\n' > "$work/symlink-target"
ln -s "$work/symlink-target" "$work/symlink-path"
if create_private_state_temp "$work/symlink-path" 2>/dev/null; then
    fail 'helper accepted an existing symlink path'
fi
[[ "$(cat "$work/symlink-target")" == target-keep ]] || fail 'symlink target was modified'

# Count only daemon launches. A normal tick must not spawn mktemp, but it must
# still publish the state through one atomic mv and leave no temp file behind.
mkdir -p "$work/bin" "$work/runtime"
real_mktemp="$(command -v mktemp)"
real_mv="$(command -v mv)"
cat > "$work/bin/mktemp" <<'WRAPPER'
#!/bin/sh
printf 'mktemp\n' >> "$CPU_GRAPH_TEST_COMMAND_LOG"
exec "$CPU_GRAPH_TEST_REAL_MKTEMP" "$@"
WRAPPER
cat > "$work/bin/mv" <<'WRAPPER'
#!/bin/sh
printf 'mv\n' >> "$CPU_GRAPH_TEST_COMMAND_LOG"
if [ ! -e "$CPU_GRAPH_TEST_MV_FAIL_ONCE" ]; then
    : > "$CPU_GRAPH_TEST_MV_FAIL_ONCE"
    exit 1
fi
exec "$CPU_GRAPH_TEST_REAL_MV" "$@"
WRAPPER
chmod +x "$work/bin/mktemp" "$work/bin/mv"
cat > "$work/proc-stat" <<'STAT'
cpu 100 0 100 700 0 0 0 0 0 0
STAT
: > "$work/commands.log"
PATH="$work/bin:$PATH" \
CPU_GRAPH_TEST_COMMAND_LOG="$work/commands.log" \
CPU_GRAPH_TEST_REAL_MKTEMP="$real_mktemp" \
CPU_GRAPH_TEST_REAL_MV="$real_mv" \
CPU_GRAPH_TEST_MV_FAIL_ONCE="$work/mv-failed-once" \
CPU_GRAPH_PROC_STAT="$work/proc-stat" \
CPU_GRAPH_STATE="$work/runtime/graph-state" \
CPU_GRAPH_INTERVAL=0.10 XDG_RUNTIME_DIR="$work/runtime" \
    "$daemon" > "$work/output" 2> "$work/error" &
daemon_pid=$!
for _ in {1..200}; do
    [[ -f "$work/runtime/graph-state" ]] && break
    sleep 0.01
done
[[ -f "$work/runtime/graph-state" ]] || fail 'daemon did not recover from a failed atomic rename'
kill -TERM "$daemon_pid" 2>/dev/null || true
wait "$daemon_pid" 2>/dev/null || true
daemon_pid=''

[[ -f "$work/runtime/graph-state" ]] || fail 'atomic state file was not published'
[[ "$(stat -c %a "$work/runtime/graph-state")" == 600 ]] || fail 'published state permissions are not 0600'
[[ "$(grep -c '^mktemp$' "$work/commands.log" || true)" == 0 ]] || fail 'normal CPU graph refresh launched mktemp'
[[ "$(grep -c '^mv$' "$work/commands.log" || true)" -ge 2 ]] || fail 'state was not atomically replaced on each sample'
[[ -f "$work/mv-failed-once" ]] || fail 'atomic rename failure path was not exercised'
if find "$work/runtime" -maxdepth 1 -type f -name 'graph-state.tmp.*' -print -quit | grep -q .; then
    fail 'temporary state file leaked after normal shutdown'
fi

printf 'CPU graph PID temp fast path: exclusive private files, atomic mv, no per-sample mktemp: OK\n'
