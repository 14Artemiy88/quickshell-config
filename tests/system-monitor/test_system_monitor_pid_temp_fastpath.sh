#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/system_monitor"
fail() { printf 'System Monitor PID temp fast path: FAIL: %s\n' "$*" >&2; exit 1; }

[[ -x "$TARGET" ]] || fail 'System Monitor entrypoint is missing'
grep -Fq 'system_monitor_create_temp_files' "$TARGET" || fail 'exclusive temporary-file helper is missing'
grep -Fq '>| "$SYSTEM_MONITOR_TOP_FILE"' "$TARGET" || fail 'collector output does not use the reserved path'
grep -Fq 'rm -f -- "${SYSTEM_MONITOR_TEMP_FILES[@]}"' "$TARGET" || fail 'temporary files are not cleaned as one batch'
if grep -Fq 'mktemp -d' "$TARGET"; then
    fail 'per-poll temporary directory creation remains'
fi

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/root" "$work/bin" "$work/project/scripts/system_monitor.d" "$work/runtime" "$work/tmp"

# Test the production allocator in isolation: all four paths are private,
# reserved exclusively, and the caller's noclobber setting is preserved.
helper_body="$(sed -n '/^system_monitor_create_temp_files() {/,/^}/p' "$TARGET")"
[[ -n "$helper_body" ]] || fail 'could not extract the production allocator'
eval "$helper_body"
umask 077
SYSTEM_MONITOR_TEMP_FILES=()
SYSTEM_MONITOR_TOP_FILE=''
SYSTEM_MONITOR_NET_FILE=''
SYSTEM_MONITOR_VOLUME_FILE=''
SYSTEM_MONITOR_NETWORK_FILE=''
RANDOM=12345
collision_prefix="$work/root/.qsw-system-monitor-${BASHPID}-${RANDOM}${RANDOM}"
printf 'preserve-this\n' > "${collision_prefix}.top"
RANDOM=12345
if [[ "$-" == *C* ]]; then
    had_noclobber=1
else
    had_noclobber=0
fi
system_monitor_create_temp_files "$work/root" || fail 'allocator failed for a writable root'
[[ "${#SYSTEM_MONITOR_TEMP_FILES[@]}" == 4 ]] || fail 'allocator did not reserve exactly four files'
[[ "$(<"${collision_prefix}.top")" == 'preserve-this' ]] || fail 'allocator truncated a colliding pre-existing file'
[[ "${SYSTEM_MONITOR_TOP_FILE}" != "${collision_prefix}.top" ]] || fail 'allocator reused a colliding temporary prefix'
for path in "${SYSTEM_MONITOR_TEMP_FILES[@]}"; do
    [[ -f "$path" && ! -L "$path" ]] || fail "reserved path is missing or not a regular file: $path"
    [[ "$(stat -c %a "$path")" == 600 ]] || fail "temporary file is not mode 0600: $path"
done
if (( had_noclobber )); then
    [[ "$-" == *C* ]] || fail 'allocator disabled caller noclobber'
else
    [[ "$-" != *C* ]] || fail 'allocator enabled caller noclobber'
fi
rm -f -- "${SYSTEM_MONITOR_TEMP_FILES[@]}"

# A colliding symlink must also be rejected without touching its target.
RANDOM=54321
symlink_prefix="$work/root/.qsw-system-monitor-${BASHPID}-${RANDOM}${RANDOM}"
printf 'symlink-target-preserved\n' > "$work/symlink-target"
ln -s "$work/symlink-target" "${symlink_prefix}.top"
RANDOM=54321
system_monitor_create_temp_files "$work/root" || fail 'allocator did not recover from a symlink collision'
[[ "$(<"$work/symlink-target")" == 'symlink-target-preserved' ]] || fail 'allocator followed a colliding symlink'
[[ "$SYSTEM_MONITOR_TOP_FILE" != "${symlink_prefix}.top" ]] || fail 'allocator reused a symlink path'
rm -f -- "${SYSTEM_MONITOR_TEMP_FILES[@]}" "${symlink_prefix}.top"

# Run the real entrypoint with stub collectors and all modules disabled. The
# assembler records the four paths while they exist; the EXIT trap must remove
# them together, without starting mktemp or recursively deleting a directory.
cp "$TARGET" "$work/project/scripts/system_monitor"
: > "$work/project/scripts/env"
cat > "$work/project/scripts/system_monitor.d/common.sh" <<'STUB_COMMON'
system_monitor_assemble_payload() {
    printf '%s\n' "$@" > "$SYSTEM_MONITOR_TEST_PATHS"
    local path
    for path in "$@"; do
        [[ -f "$path" && ! -L "$path" ]] || return 1
        [[ "$(stat -c %a "$path")" == 600 ]] || return 1
    done
    [[ "$(<"$1")" == '{"cpu":[],"mem":[]}' ]] || return 1
    [[ "$(<"$2")" == '{"down":"0 B","up":"0 B","speed_down":"0 B/s","speed_up":"0 B/s","sample_ready":false,"speed_ready":false}' ]] || return 1
    [[ "$(<"$3")" == '[]' && "$(<"$4")" == '[]' ]] || return 1
    printf '{"temporary_files":4}\n'
}
STUB_COMMON
: > "$work/project/scripts/system_monitor.d/network_stat.sh"
: > "$work/project/scripts/system_monitor.d/top_apps.sh"
: > "$work/project/scripts/system_monitor.d/volumes.sh"
: > "$work/project/scripts/system_monitor.d/network_connections.sh"
real_rm="$(command -v rm)"
real_mktemp="$(command -v mktemp)"
cat > "$work/bin/rm" <<'WRAPPER_RM'
#!/usr/bin/env bash
printf 'rm\n' >> "$SYSTEM_MONITOR_TEST_COMMANDS"
exec "$SYSTEM_MONITOR_TEST_REAL_RM" "$@"
WRAPPER_RM
cat > "$work/bin/mktemp" <<'WRAPPER_MKTEMP'
#!/usr/bin/env bash
printf 'mktemp\n' >> "$SYSTEM_MONITOR_TEST_COMMANDS"
exec "$SYSTEM_MONITOR_TEST_REAL_MKTEMP" "$@"
WRAPPER_MKTEMP
chmod +x "$work/bin/rm" "$work/bin/mktemp"
export PATH="$work/bin:$PATH"
export TMPDIR="$work/tmp" XDG_RUNTIME_DIR="$work/runtime"
export SYSTEM_MONITOR_TEST_PATHS="$work/paths.log" SYSTEM_MONITOR_TEST_COMMANDS="$work/commands.log"
export SYSTEM_MONITOR_TEST_REAL_RM="$real_rm" SYSTEM_MONITOR_TEST_REAL_MKTEMP="$real_mktemp"
: > "$SYSTEM_MONITOR_TEST_COMMANDS"
output="$("$work/project/scripts/system_monitor" 0 0 0 0 0 0 0 'System/Other' 0 2000)" || fail 'real System Monitor entrypoint failed with collectors disabled'
[[ "$output" == '{"temporary_files":4}' ]] || fail "unexpected assembled output: $output"
[[ "$(grep -c '^mktemp$' "$SYSTEM_MONITOR_TEST_COMMANDS" || true)" == 0 ]] || fail 'normal poll spawned mktemp'
[[ "$(grep -c '^rm$' "$SYSTEM_MONITOR_TEST_COMMANDS" || true)" == 1 ]] || fail 'normal poll did not batch cleanup into one rm call'
[[ "$(wc -l < "$SYSTEM_MONITOR_TEST_PATHS")" == 4 ]] || fail 'assembler did not receive four collector paths'
while IFS= read -r path; do
    [[ ! -e "$path" && ! -L "$path" ]] || fail "temporary file survived the EXIT cleanup: $path"
done < "$SYSTEM_MONITOR_TEST_PATHS"

# An unavailable TMPDIR must still fall back to the existing XDG runtime root.
: > "$SYSTEM_MONITOR_TEST_COMMANDS"
export TMPDIR="$work/missing-tmp"
output="$("$work/project/scripts/system_monitor" 0 0 0 0 0 0 0 'System/Other' 0 2000)" || fail 'runtime-root fallback failed'
[[ "$output" == '{"temporary_files":4}' ]] || fail "fallback output was unexpected: $output"
[[ "$(grep -c '^mktemp$' "$SYSTEM_MONITOR_TEST_COMMANDS" || true)" == 0 ]] || fail 'fallback path spawned mktemp'
while IFS= read -r path; do
    [[ ! -e "$path" && ! -L "$path" ]] || fail "fallback temporary file survived cleanup: $path"
done < "$SYSTEM_MONITOR_TEST_PATHS"

echo 'System Monitor private PID temp-file fast path, fallback, permissions, batch cleanup, and no mktemp: OK'
