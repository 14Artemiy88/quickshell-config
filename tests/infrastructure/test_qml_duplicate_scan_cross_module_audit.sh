#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SCANNER="$ROOT/scripts/diagnostics/qml-duplicate-scan"
COLLECTOR="$ROOT/scripts/diagnostics/qml-member-collector"
ATTACHED_AUDIT="$ROOT/scripts/diagnostics/qml-attached-handler-audit"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

fail() { printf 'QML cross-module audit: %s\n' "$*" >&2; exit 1; }
for tool in "$SCANNER" "$COLLECTOR" "$ATTACHED_AUDIT"; do
    [[ -x "$tool" ]] || fail "required tool is not executable: ${tool##*/}"
done

# Scope IDs are local to one source file. Two files can both have root scope 1;
# file identity must remain part of the duplicate grouping key.
mkdir -p "$TMP/project/components"
cat > "$TMP/project/components/one.qml" <<'QML'
import QtQuick
Item {
    property int sharedAcrossFiles: 1
    property int sharedAcrossFiles: 2
}
QML
cat > "$TMP/project/components/two.qml" <<'QML'
import QtQuick
Item {
    property int sharedAcrossFiles: 3
}
QML
"$SCANNER" "$TMP/project" >"$TMP/synthetic.tsv" || fail 'synthetic cross-file scan failed'
[[ "$(awk -F '\t' '$1 == "CANDIDATE" { n++ } END { print n + 0 }' "$TMP/synthetic.tsv")" == 2 ]] \
    || fail 'same root scope IDs in different files were merged or local duplicate was lost'
awk -F '\t' '$1 == "CANDIDATE" { if ($2 != "./components/one.qml" || $3 != 1 || $5 != "sharedAcrossFiles" || $6 != 2) bad=1; rows++ } END { exit !(rows == 2 && !bad) }' \
    "$TMP/synthetic.tsv" || fail 'cross-file isolation report has unexpected file/scope/group data'

# Snapshot source hashes before any analysis.
find "$ROOT" -type f -name '*.qml' ! -path "$ROOT/tests/*" -print | LC_ALL=C sort | xargs sha256sum >"$TMP/qml-before.sha256"

# Run the complete production scan twice. Exact output equality is the
# reproducibility contract; candidate presence itself is deliberately allowed.
"$SCANNER" "$ROOT" >"$TMP/production-first.tsv" || fail 'first production scan failed'
"$SCANNER" "$ROOT" >"$TMP/production-second.tsv" || fail 'second production scan failed'
cmp -s "$TMP/production-first.tsv" "$TMP/production-second.tsv" \
    || fail 'production candidate report is not byte-for-byte deterministic'

summary="$(grep -E '^# files_scanned=[0-9]+ members_collected=[0-9]+ duplicate_groups=[0-9]+ candidate_members=[0-9]+$' "$TMP/production-first.tsv" || true)"
[[ -n "$summary" ]] || fail 'production scan completion summary is missing'
read -r scanned members groups candidate_members < <(
    printf '%s\n' "$summary" | sed -E 's/^# files_scanned=([0-9]+) members_collected=([0-9]+) duplicate_groups=([0-9]+) candidate_members=([0-9]+)$/\1 \2 \3 \4/'
)
expected_files="$(find "$ROOT" -type f -name '*.qml' ! -path "$ROOT/tests/*" | wc -l | tr -d ' ')"
[[ "$scanned" == "$expected_files" ]] \
    || fail "production file coverage is $scanned/$expected_files"
((scanned > 0)) || fail 'production QML inventory is empty'
((members > 0)) || fail 'production member count is empty'

# Independently derive attached-handler records from the main member collector
# and compare them with the separate audit implementation for all files.
"$ATTACHED_AUDIT" "$ROOT" >"$TMP/attached-audit.tsv" \
    || fail 'independent attached-handler audit failed'
: >"$TMP/collector-members.tsv"
while IFS= read -r file; do
    "$COLLECTOR" "$file" >>"$TMP/collector-members.tsv" \
        || fail "member collection failed for ${file#"$ROOT"/}"
done < <(cd "$ROOT" && find . -type f -name '*.qml' ! -path './tests/*' -print | LC_ALL=C sort)
awk -F '\t' '$1 == "MEMBER" && $5 == "ATTACHED_HANDLER" { print $2 "\t" $3 "\t" $4 "\t" $6 "\t" $9 }' \
    "$TMP/collector-members.tsv" | LC_ALL=C sort >"$TMP/collector-attached.tsv"
awk -F '\t' '$1 == "ATTACHED_HANDLER" { print $2 "\t" $3 "\t" $4 "\t" $5 "\t" $7 }' \
    "$TMP/attached-audit.tsv" | LC_ALL=C sort >"$TMP/oracle-attached.tsv"
cmp -s "$TMP/collector-attached.tsv" "$TMP/oracle-attached.tsv" \
    || fail 'main member collector and independent attached audit disagree across production files'

oracle_summary="$(grep -E '^# files_scanned=[0-9]+ attached_handlers=[0-9]+ same_scope_qualified_name_groups=[0-9]+$' "$TMP/attached-audit.tsv" || true)"
[[ -n "$oracle_summary" ]] || fail 'attached-handler audit completion summary is missing'
read -r oracle_files attached_count attached_groups < <(
    printf '%s\n' "$oracle_summary" | sed -E 's/^# files_scanned=([0-9]+) attached_handlers=([0-9]+) same_scope_qualified_name_groups=([0-9]+)$/\1 \2 \3/'
)
[[ "$oracle_files" == "$scanned" ]] || fail 'attached audit and duplicate scan cover different file counts'
[[ "$attached_count" == "$(wc -l <"$TMP/oracle-attached.tsv" | tr -d ' ')" ]] \
    || fail 'attached audit summary count differs from its records'
candidate_attached_groups="$(awk -F '\t' '$1 == "CANDIDATE" && $7 == "ATTACHED_HANDLER" { key=$2 SUBSEP $3 SUBSEP $5; if (!(key in seen)) { seen[key]=1; n++ } } END { print n + 0 }' "$TMP/production-first.tsv")"
[[ "$candidate_attached_groups" == "$attached_groups" ]] \
    || fail 'attached-handler duplicate groups disagree between main scan and independent audit'

# Read-only contract: no production QML source may be altered by either scan.
find "$ROOT" -type f -name '*.qml' ! -path "$ROOT/tests/*" -print | LC_ALL=C sort | xargs sha256sum >"$TMP/qml-after.sha256"
cmp -s "$TMP/qml-before.sha256" "$TMP/qml-after.sha256" \
    || fail 'production QML contents changed during the read-only scan'

printf 'QML cross-module audit: files=%s members=%s attached_handlers=%s duplicate_groups=%s; deterministic, scope-isolated and read-only\n' \
    "$scanned" "$members" "$attached_count" "$groups"
