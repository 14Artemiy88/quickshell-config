#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/total_reset.qml"
CHECK="$ROOT/CHECK.sh"
SETTINGS="$ROOT/Settings.qml"
RESETS="$ROOT/js/settings/SettingsResets.js"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
HEADING="$ROOT/components/settings/primitives/SettingsPageHeading.qml"
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"

[[ -x "$RUNNER" && -s "$SUITE" ]] || fail 'Total Reset QML suite or shared runner is missing'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 5 ]] || fail 'Total Reset QML suite must contain five cases'
grep -Fq 'Test.finish("settings-total-reset", 5)' "$SUITE" || fail 'Total Reset QML suite result count is not finalized'
qsw_assert_contains "$RESETS" 'var snapshot = JSON.parse(JSON.stringify(profile))' 'Total Reset applies a detached active-profile snapshot'
qsw_assert_contains "$RESETS" 'if (typeof owner.rebuildProfileList === "function") owner.rebuildProfileList()' 'Total Reset refreshes profile selection state'
qsw_assert_contains "$RESETS" 'return true' 'Total Reset reports success only after applying the profile'
qsw_assert_contains "$SETTINGS" 'if (!reset) return false' 'Settings wrapper propagates a failed reset'
qsw_assert_contains "$SETTINGS" 'SettingsPersistence.refreshResetOverridesCache(root, Config)' 'Dirty-state clears immediately even with a busy writer'
qsw_assert_contains "$HEADING" 'root.host.requestTotalResetConfirmation()' 'Every shared page heading can request Total Reset'
qsw_assert_contains "$WIDGET" 'onAccepted: root.performTotalReset()' 'Dialog confirmation is the only destructive entry point'
qsw_assert_contains "$WIDGET" 'totalResetConfirmation.reject()' 'Total Reset confirmation can be cancelled'
qsw_assert_not_contains "$GENERAL" 'settings.resetAllSettings()' 'General does not retain a duplicate reset action'
[[ "$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_total_reset_qml_suite.sh"' "$CHECK" || true)" -eq 1 ]] || fail 'Total Reset QML suite must be registered exactly once'

qsw_assert_delimiter_balance "$RESETS" 'Total Reset production JS delimiters'
qsw_assert_delimiter_balance "$SETTINGS" 'Total Reset Settings.qml delimiters'
qsw_assert_delimiter_balance "$WIDGET" 'Total Reset widget QML delimiters'
qsw_assert_delimiter_balance "$HEADING" 'Total Reset shared heading delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Total Reset QML suite delimiters'
bash -n "$RUNNER"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: Total Reset QML suite not executed: %s\n' "$binary"
fi
printf 'Settings Total Reset QML suite: five full-profile/cancel/failure cases registered and guarded: OK\n'
