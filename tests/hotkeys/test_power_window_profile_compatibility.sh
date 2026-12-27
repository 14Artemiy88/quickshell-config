#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/hotkeys/power_window_profile_compatibility.qml"
HELPER="$ROOT/js/power/PowerWindowActions.js"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" && -s "$PROFILES" && -s "$DEFAULTS" ]] || {
    printf 'Power Window profile-compatibility QML suite or production sources are missing\n' >&2
    exit 1
}
[[ "$(grep -Fc 'Test.runCase(' "$SUITE" || true)" -eq 13 ]] || {
    printf 'Power Window profile-compatibility suite must contain exactly thirteen cases\n' >&2
    exit 1
}
grep -Fq 'Test.finish("power-window-profile-compatibility", 13)' "$SUITE" || {
    printf 'Power Window profile-compatibility suite result marker is incorrect\n' >&2
    exit 1
}
qsw_assert_contains "$PROFILES" 'function completeLegacySnapshot(defaults, profile)' 'Legacy full snapshots inherit newly introduced settings'
qsw_assert_contains "$PROFILES" 'function expandProfile(owner, profile)' 'Sparse profile expansion remains the canonical profile path'
qsw_assert_contains "$HELPER" 'return result.length > 0 ? result : ACTION_IDS.slice()' 'Power Window cannot be left with an empty enabled-action list'
qsw_assert_not_contains "$HELPER" 'function isLegacyFullActionSet(values)' 'runtime normalization does not confuse four enabled actions with legacy data'
qsw_assert_contains "$PROFILES" 'function migrateLegacyPowerWindowHibernate(target)' 'pre-v9 profiles migrate the new hibernation action once'
qsw_assert_contains "$SUITE" 'schema-v9 migrates the old four-action default exactly once' 'hibernation migration and opt-out persistence have regression coverage'
qsw_assert_contains "$HELPER" 'for (var j = 0; j < ACTION_IDS.length; ++j)' 'Incomplete order arrays are completed deterministically'
qsw_assert_contains "$DEFAULTS" 'animationPowerWindowVisibilityStyle: "auto"' 'Power Window has a centralized independent window-animation default'
qsw_assert_contains "$DEFAULTS" 'animationPowerWindowVisibilityDuration: 300' 'Power Window window duration is centralized'
qsw_assert_contains "$PROFILES" 'function migratePowerWindowVisibilityFromDashboard(target)' 'One-time migration helper is versioned outside generic profile normalization'
qsw_assert_contains "$SUITE" 'schema-v4 profiles migrate the former shared Dashboard animation once' 'Legacy profiles preserve the former shared Dashboard transition'
qsw_assert_contains "$SUITE" 'schema-v5 Dashboard overrides do not leak into Power Window defaults' 'New sparse profiles keep Power Window independent from Dashboard'
qsw_assert_contains "$SUITE" 'Power Window visibility supports sparse overrides and clamps malformed settings' 'Sparse and malformed visibility settings are covered'
qsw_assert_not_contains "$HELPER" 'function normalizeButtonEntranceStyle(value)' 'Power action helper contains no per-button animation logic'

qsw_assert_contains "$SUITE" 'Profiles.expandStoredSettings(owner, {' 'The QML profile suite verifies one-time document migration'
qsw_assert_delimiter_balance "$SUITE" 'Power Window profile-compatibility QML suite delimiters'
qsw_assert_delimiter_balance "$HELPER" 'Power Window action helper delimiters'

registered="$(grep -Fxc 'run_test "$ROOT/tests/hotkeys/test_power_window_profile_compatibility.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    printf 'Power Window profile-compatibility test must be registered exactly once in CHECK.sh\n' >&2
    exit 1
}
bash -n "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit 1
    }
    printf 'SKIP: Power Window profile-compatibility runtime suite not executed: %s\n' "$binary"
fi
printf 'Power Window profile compatibility: thirteen QML cases registered and guarded: OK\n'
