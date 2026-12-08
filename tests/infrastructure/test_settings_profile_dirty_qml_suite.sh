#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/reset_visibility.qml"
SETTINGS="$ROOT/Settings.qml"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
VISIBILITY="$ROOT/js/settings/SettingsResetVisibility.js"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
SHELL="$ROOT/shell.qml"

[[ -x "$RUNNER" ]] || { echo 'Settings profile dirty-state QML runner is missing' >&2; exit 1; }
[[ -f "$SUITE" && -f "$SETTINGS" && -f "$PERSISTENCE" && -f "$VISIBILITY" && -f "$WIDGET" && -f "$SHELL" ]] || { echo 'Settings profile dirty-state QML suite sources are missing' >&2; exit 1; }
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 11 ]] || { echo 'Dirty-state QML suite must contain eleven explicit cases' >&2; exit 1; }
grep -Fq 'Test.finish("settings-reset-visibility", 11)' "$SUITE" || { echo 'Dirty-state QML suite case count is not finalized' >&2; exit 1; }
grep -Fq 'Persistence.refreshResetOverridesCache(liveOwner, liveConfig)' "$SUITE" || { echo 'Dirty-state QML suite does not exercise live profile-diff refresh' >&2; exit 1; }
grep -Fq 'property var resetOverridesSnapshotProbe: root.loaded' "$SETTINGS" || { echo 'Settings root has no live profile snapshot probe' >&2; exit 1; }
grep -Fq 'function refreshResetOverridesCache(owner, config)' "$PERSISTENCE" || { echo 'Persistence live sparse-diff refresh helper is missing' >&2; exit 1; }
grep -Fq 'function refreshResetOverridesNow()' "$SETTINGS" || { echo 'Settings immediate dirty-state refresh entry point is missing' >&2; exit 1; }
grep -Fq 'return ScopeRegistry.hasChanges(root, scope, argument)' "$VISIBILITY" || { echo 'Save All does not use the canonical all-scope profile diff' >&2; exit 1; }
grep -Fq 'profileDirtyMonitoringEnabled: shell.settingsVisible' "$SHELL" || { echo 'Settings dirty-state polling is not gated by window visibility' >&2; exit 1; }
grep -Fq 'running: root.profileDirtyMonitoringEnabled && root.settings && root.settings.loaded' "$WIDGET" || { echo 'SettingsWidget does not poll live profile differences while open' >&2; exit 1; }
qsw_assert_delimiter_balance "$SUITE" 'Settings profile dirty-state QML suite delimiters'
qsw_assert_delimiter_balance "$SETTINGS" 'Settings.qml delimiters'
qsw_assert_delimiter_balance "$PERSISTENCE" 'Settings persistence JS delimiters'
qsw_assert_delimiter_balance "$VISIBILITY" 'Settings reset visibility JS delimiters'
qsw_assert_delimiter_balance "$WIDGET" 'SettingsWidget QML delimiters'
qsw_assert_delimiter_balance "$SHELL" 'shell.qml delimiters'
bash -n "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit 1; }
    printf 'SKIP: Settings profile dirty-state QML suite not executed: %s\n' "$binary"
fi
printf 'Settings profile dirty-state QML suite: eleven cases and live-profile-diff coverage registered: OK\n'
