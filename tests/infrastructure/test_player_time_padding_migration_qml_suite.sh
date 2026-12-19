#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/profile_legacy_schema_matrix.qml"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -f "$SUITE" && -f "$SCHEMA" && -f "$PROFILES" && -f "$APPLY" ]] || {
    echo 'Player remaining-time migration QML suite sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 9 ]] || {
    echo 'Legacy profile schema QML suite must contain nine explicit cases' >&2
    exit 1
}
grep -Fq 'Player remaining-time right padding migrates into X without changing placement' "$SUITE" || {
    echo 'QML suite is missing Player remaining-time migration coverage' >&2
    exit 1
}
grep -Fq 'Test.finish("settings-profile-legacy-schema-matrix", 9)' "$SUITE" || {
    echo 'Legacy profile schema QML suite case count is not finalized' >&2
    exit 1
}
grep -Fq 'malformed sparse profile entries are removed before schema migration' "$SUITE" || { echo 'QML suite is missing malformed sparse profile recovery coverage' >&2; exit 1; }
grep -Fq 'invalidProfileEntriesMigrationPending' "$PROFILES" || { echo 'Sparse profile catalog validation is missing' >&2; exit 1; }
grep -Fq 'invalidProfileOverridesMigrationPending' "$PROFILES" || { echo 'Sparse profile override-map validation is missing' >&2; exit 1; }
grep -Fq 'malformedOverridesSnapshot' "$SUITE" || { echo 'QML suite is missing malformed override-map recovery coverage' >&2; exit 1; }
grep -Fq 'delete p.playerTimeRightPadding' "$SCHEMA" || { echo 'Profile normalization does not remove legacy Player padding' >&2; exit 1; }
grep -Fq 'var transitionSuffixes = ["ShowAnimationStyle", "HideAnimationStyle"]' "$SCHEMA" || { echo 'OSD profile normalization must declare transition suffixes separately to avoid automatic-semicolon-insertion errors' >&2; exit 1; }
grep -Fq 'migrateLegacyPlayerTimeRightPadding' "$PROFILES" || { echo 'Sparse profile/override migration is missing' >&2; exit 1; }
grep -Fq 'legacyPlayerTimeX - legacyPlayerTimePadding' "$APPLY" || { echo 'Legacy root snapshot migration is missing' >&2; exit 1; }
qsw_assert_delimiter_balance "$SUITE" 'Player remaining-time migration QML suite delimiters'
bash -n "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit 1; }
    printf 'SKIP: Player remaining-time migration QML suite not executed: %s\n' "$binary"
fi
printf 'Profile legacy-schema migration: nine QML cases, OSD transition normalization, invalid-entry recovery and legacy compatibility registered: OK\n'
