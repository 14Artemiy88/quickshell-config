#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/compare-top-apps-cpu-ps"
fail() { printf 'Top Apps CPU ps cgroup comparison: FAIL: %s\n' "$1" >&2; exit 1; }

[[ -x "$TARGET" ]] || fail 'comparison diagnostic is missing or not executable'
"$TARGET" --help | grep -Fq 'TOP_APPS_PS_COMPARE_RUNS' \
    || fail 'help does not expose pair-count controls'

work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/bin" "$work/tmp"
cat > "$work/bin/ps" <<'PS'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == -e ]]; then
    printf '  PID TTY          TIME CMD\n  101 ?        00:00:00 mock\n'
    exit 0
fi
[[ "${3:-}" == -eo && -n "${4:-}" ]] || exit 2
printf '%s\n' "$4" >> "$MOCK_PS_LOG"
case "$4" in
    pid,ppid,rss,cgroup,comm)
        printf '101 1 2048 /user.slice/user-1000.slice/app-mock.scope mock process with spaces\n'
        printf '102 1 1024 /system.slice/mock.service worker\n'
        ;;
    pid,ppid,rss,comm)
        printf '101 1 2048 mock process with spaces\n'
        printf '102 1 1024 worker\n'
        ;;
    *) exit 3 ;;
esac
PS
chmod +x "$work/bin/ps"
export MOCK_PS_LOG="$work/ps-formats.log"
: > "$MOCK_PS_LOG"
PATH="$work/bin:$PATH" TMPDIR="$work/tmp" TOP_APPS_PROFILE_FORCE_UPTIME=1 \
    TOP_APPS_PS_COMPARE_RUNS=3 TOP_APPS_PS_COMPARE_WARMUPS=2 \
    "$TARGET" > "$work/report.txt" 2> "$work/stderr.txt" \
    || fail 'comparison diagnostic failed against stable mock process inventories'

for metric in with_cgroup without_cgroup 'Paired cgroup cost' \
    'Median difference relative to no-cgroup variant' 'process rows:'; do
    grep -Fq "$metric" "$work/report.txt" || fail "report is missing $metric"
done
grep -Fq 'Clock: /proc/uptime (monotonic, 10 ms resolution)' "$work/report.txt" \
    || fail 'forced procfs clock was not selected'

mapfile -t formats < "$MOCK_PS_LOG"
[[ "${#formats[@]}" == 10 ]] || fail "expected 10 measured/warm-up ps calls, got ${#formats[@]}"
expected=(
    pid,ppid,rss,cgroup,comm pid,ppid,rss,comm
    pid,ppid,rss,comm pid,ppid,rss,cgroup,comm
    pid,ppid,rss,cgroup,comm pid,ppid,rss,comm
    pid,ppid,rss,comm pid,ppid,rss,cgroup,comm
    pid,ppid,rss,cgroup,comm pid,ppid,rss,comm
)
for i in "${!expected[@]}"; do
    [[ "${formats[$i]}" == "${expected[$i]}" ]] \
        || fail "ps format/order at call $((i + 1)) is ${formats[$i]}, expected ${expected[$i]}"
done

if TOP_APPS_PS_COMPARE_RUNS=0 TOP_APPS_PS_COMPARE_WARMUPS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured pairs were accepted'
fi
if TOP_APPS_PS_COMPARE_RUNS=1 TOP_APPS_PS_COMPARE_WARMUPS=101 "$TARGET" >/dev/null 2>&1; then
    fail 'out-of-range warm-up count was accepted'
fi
[[ -z "$(find "$work/tmp" -mindepth 1 -maxdepth 1 -print -quit)" ]] \
    || fail 'comparison diagnostic left temporary files behind'

echo 'Top Apps CPU ps cgroup/no-cgroup paired timing, alternating order and row reporting: OK'
