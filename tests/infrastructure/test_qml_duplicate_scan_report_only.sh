#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SCANNER="$ROOT/scripts/diagnostics/qml-duplicate-scan"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
[[ -x "$SCANNER" ]] || fail 'qml-duplicate-scan is not executable'

# The project scan is deliberately report-only: confirmed or potential
# duplicate groups must be surfaced, but must not fail CHECK by themselves.
# Parser/collector failures still fail because the scanner must complete the
# whole production inventory before publishing its report.
"$SCANNER" "$ROOT" >"$TMP/report.tsv" || fail 'production QML scan failed or produced an incomplete report'

qsw_assert_contains "$TMP/report.tsv" '# qml-duplicate-scan-tsv-v1; candidates only, not confirmed QML errors' \
    'production report preserves the candidate-only contract'
summary_count="$(grep -Ec '^# files_scanned=[0-9]+ members_collected=[0-9]+ duplicate_groups=[0-9]+ candidate_members=[0-9]+$' "$TMP/report.tsv" || true)"
[[ "$summary_count" == 1 ]] || fail "production report must contain exactly one completion summary (found $summary_count)"
summary="$(grep -E '^# files_scanned=[0-9]+ members_collected=[0-9]+ duplicate_groups=[0-9]+ candidate_members=[0-9]+$' "$TMP/report.tsv")"

read -r scanned members groups candidate_members < <(
    printf '%s\n' "$summary" | sed -E 's/^# files_scanned=([0-9]+) members_collected=([0-9]+) duplicate_groups=([0-9]+) candidate_members=([0-9]+)$/\1 \2 \3 \4/'
)
expected_files="$(find "$ROOT" -type f -name '*.qml' ! -path "$ROOT/tests/*" | wc -l | tr -d ' ')"
[[ "$scanned" == "$expected_files" ]] || fail "scanner completed $scanned files, expected $expected_files production QML files"
((scanned > 0)) || fail 'production QML inventory is empty'
((members > 0)) || fail 'production member inventory is empty'

# Validate report records and independently recompute group/member totals.
awk -F '\t' '
    /^#/ { next }
    NF != 11 { printf "malformed candidate row at report line %d (fields=%d)\n", NR, NF > "/dev/stderr"; bad=1; next }
    $1 != "CANDIDATE" { printf "unexpected report record at line %d: %s\n", NR, $1 > "/dev/stderr"; bad=1; next }
    $2 ~ /^\.\/tests\// { printf "test fixture leaked into production report at line %d\n", NR > "/dev/stderr"; bad=1 }
    $6 !~ /^[0-9]+$/ || $6 < 2 { printf "invalid occurrence count at line %d\n", NR > "/dev/stderr"; bad=1 }
    $10 !~ /^[1-9][0-9]*$/ || $11 !~ /^[1-9][0-9]*$/ { printf "invalid source coordinates at line %d\n", NR > "/dev/stderr"; bad=1 }
    {
        key=$2 SUBSEP $3 SUBSEP $5
        if (!(key in group_size)) { group_size[key]=$6; group_count++ }
        else if (group_size[key] != $6) { printf "inconsistent group count for %s\n", $5 > "/dev/stderr"; bad=1 }
        rows++
    }
    END {
        if (bad) exit 1
        printf "%d %d\n", group_count+0, rows+0
    }
' "$TMP/report.tsv" >"$TMP/recomputed.txt" || fail 'candidate report schema or internal grouping is invalid'
read -r actual_groups actual_rows <"$TMP/recomputed.txt"
[[ "$actual_groups" == "$groups" ]] || fail "summary reports $groups groups, candidate rows contain $actual_groups"
[[ "$actual_rows" == "$candidate_members" ]] || fail "summary reports $candidate_members candidate members, found $actual_rows"

printf 'QML duplicate scan report-only: scanned=%s members=%s candidate_groups=%s candidate_members=%s; candidates do not fail CHECK\n' \
    "$scanned" "$members" "$groups" "$candidate_members"
if ((candidate_members > 0)); then
    printf 'Candidate details (manual classification required):\n'
    awk -F '\t' '!/^#/ { printf "  %s:%s:%s  %s (%s; occurrences=%s)\n", $2, $10, $11, $5, $7, $6 }' "$TMP/report.tsv"
fi
