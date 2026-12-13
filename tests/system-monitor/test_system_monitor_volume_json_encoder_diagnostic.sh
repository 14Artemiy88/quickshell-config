#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
TARGET="$ROOT/scripts/diagnostics/compare-volume-json-encoder"
fail() { printf 'System monitor Volumes JSON encoder diagnostic: FAIL: %s\n' "$1" >&2; exit 1; }
[[ -x "$TARGET" ]] || fail 'comparison diagnostic is not executable'
"$TARGET" --help | grep -Fq 'VOLUME_JSON_COMPARE_RUNS' || fail 'help omits run-count control'
"$TARGET" --help | grep -Fq 'byte-identical JSON' || fail 'help omits byte identity contract'
"$TARGET" --help | grep -Fq 'VOLUME_JSON_COMPARE_FORCE_DATE' || fail 'help omits high-resolution date clock option'
if VOLUME_JSON_COMPARE_RUNS=0 "$TARGET" >/dev/null 2>&1; then
    fail 'zero measured pairs were accepted'
fi

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -m 700 "$TMP/bin"
cat > "$TMP/bin/pactl" <<'MOCK_PACTL'
#!/usr/bin/env bash
set -euo pipefail
[[ "${1:-}" == list && "${2:-}" == sink-inputs ]] || exit 2
cat "$VOLUME_JSON_TEST_FIXTURE"
MOCK_PACTL
chmod 700 "$TMP/bin/pactl"
cat > "$TMP/bin/date" <<'MOCK_DATE'
#!/usr/bin/env bash
[[ "${1:-}" == '+%s%N' ]] || exit 2
printf '1700000000000000000\n'
MOCK_DATE
chmod 700 "$TMP/bin/date"
cat > "$TMP/fixture" <<'FIXTURE'
Sink Input #42
    Properties:
        media.name = "Browser \\"Music\\" \\\\ Stream"
    Volume: front-left: 65536 / 100% / 0.00 dB
Sink Input #87
    Properties:
        media.name = "Video Player"
    Volume: front-left: 32768 / 50% / -18.06 dB
FIXTURE
PATH="$TMP/bin:$PATH" \
VOLUME_JSON_TEST_FIXTURE="$TMP/fixture" \
VOLUME_JSON_COMPARE_RUNS=3 \
VOLUME_JSON_COMPARE_WARMUPS=1 \
    "$TARGET" > "$TMP/report.txt"
grep -q 'replayed identically' "$TMP/report.txt" || fail 'fixed-snapshot diagnostic timing note missing'
grep -q 'Output equivalence: byte-for-byte identical' "$TMP/report.txt" || fail 'encoder output equality was not reported'
grep -q 'External launches per measured call: pactl=1 | awk=1 for both' "$TMP/report.txt" || fail 'command launch comparison missing'
PATH="$TMP/bin:$PATH" \
VOLUME_JSON_TEST_FIXTURE="$TMP/fixture" \
VOLUME_JSON_COMPARE_RUNS=2 \
VOLUME_JSON_COMPARE_WARMUPS=0 \
VOLUME_JSON_COMPARE_FORCE_DATE=1 \
    "$TARGET" > "$TMP/date-report.txt"
grep -q 'Clock: GNU date +%s%N (whole-call boundary reads)' "$TMP/date-report.txt" || fail 'forced high-resolution date clock was not selected'
grep -q 'Diagnostic clock subprocesses: 8 date calls for timed boundaries' "$TMP/date-report.txt" || fail 'date boundary launch count was not reported'
printf 'System monitor Volumes JSON encoder diagnostic CLI, fixed-snapshot replay, output equivalence and high-resolution clock contract: OK\n'
