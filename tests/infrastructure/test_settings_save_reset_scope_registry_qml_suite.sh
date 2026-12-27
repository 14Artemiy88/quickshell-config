#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/save_reset_scope_registry.qml"
CHECK="$ROOT/CHECK.sh"
REGISTRY="$ROOT/js/settings/SettingsScopeRegistry.js"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
VISIBILITY="$ROOT/js/settings/SettingsResetVisibility.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
CONTROLLER="$ROOT/components/settings/SettingsProfileController.qml"
[[ -x "$RUNNER" && -s "$SUITE" && -s "$REGISTRY" && -s "$RESETS" ]] || fail 'scope registry QML suite or production registry is missing'
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 17 ]] || fail 'scope registry suite must contain seventeen cases'
grep -Fq 'Test.finish("settings-save-reset-scope-registry", 17)' "$SUITE" || fail 'scope registry suite result count is not finalized'
grep -Fq 'return ScopeRegistry.pathMatches(owner, scope, argument, path)' "$PROFILES" || fail 'scoped profile Save bypasses the canonical registry'
grep -Fq 'return ScopeRegistry.hasChanges(root, scope, argument)' "$VISIBILITY" || fail 'Reset visibility bypasses the canonical registry'
grep -Fq '.import "SettingsScopeRegistry.js" as ScopeRegistry' "$RESETS" || fail 'Reset operations do not import the canonical registry'
grep -Fq 'return !context || ScopeRegistry.pathMatches(owner, context.scope, context.argument, path)' "$RESETS" || fail 'Reset writes do not use the canonical scope matcher'
grep -Fq 'var previous = activeResetScopeContext' "$RESETS" || fail 'Reset scope context is not safely nested'
grep -Fq 'settingsShowDescriptions' "$REGISTRY" || fail 'Settings description toggle is missing from canonical scope ownership'
grep -Fq '"calendarAlwaysVisible"' "$RESETS" || fail 'Calendar always-visible preference is missing from its Reset operation'
grep -Fq 'Power Window scoped Save persists action and window-visibility animation without Hotkeys' "$SUITE" || fail 'Power Window scoped Save regression case is missing'
grep -Fq 'animationPowerWindowVisibilityStyle' "$SUITE" || fail 'Power Window window-animation Save/Reset coverage is missing'
grep -Fq 'Power Window scoped Save is a no-op when only another page changed' "$SUITE" || fail 'Power Window scoped no-op Save regression case is missing'
grep -Fq 'Power Window Reset restores profile values and preserves every unrelated setting' "$SUITE" || fail 'Power Window scoped Reset regression case is missing'
grep -Fq 'resetScopeAllows(owner, ["moduleBlurEnabled", "settings"])' "$RESETS" || fail 'Settings-window blur Reset targets the wrong map entry'
grep -Fq 'function resetThemesSettings(owner, config, themes, colorNames)' "$RESETS" || fail 'Themes page has no scope-aware Reset handler'
grep -Fq 'function resetThemesSettings() { SettingsResets.resetThemesSettings(root, Config, SettingsThemes, colorNames)' "$ROOT/Settings.qml" || fail 'Settings root does not expose the Themes Reset handler'
grep -Fq 'case "themes": settings.resetThemesSettings(); break' "$ROOT/components/settings/SettingsNavigationController.qml" || fail 'Themes page Reset button is not routed'
grep -Fq 'canonical scope-path catalog' "$CONTROLLER" || fail 'Save/Reset controller does not document shared scope ownership'
[[ "$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_save_reset_scope_registry_qml_suite.sh"' "$CHECK" || true)" -eq 1 ]] || fail 'scope registry suite must be registered exactly once'
qsw_assert_delimiter_balance "$REGISTRY" 'scope registry delimiters'
qsw_assert_delimiter_balance "$RESETS" 'reset operations delimiters'
qsw_assert_delimiter_balance "$SUITE" 'scope registry QML suite delimiters'
bash -n "$RUNNER"
if binary="$($RUNNER --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: scope registry QML suite not executed: %s\n' "$binary"
fi
printf 'Settings Save/Reset scope registry suite: seventeen parity/operation cases registered and guarded: OK\n'
