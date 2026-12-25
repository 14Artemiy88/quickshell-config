#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/modules_reset_scope.qml"
CHECK="$ROOT/CHECK.sh"
VISIBILITY="$ROOT/js/settings/SettingsResetVisibility.js"
RESET_FUNCTIONS="$ROOT/js/settings/SettingsResets.js"
MODULES_SECTION="$ROOT/components/settings/sections/SettingsModulesSection.qml"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
SETTINGS="$ROOT/Settings.qml"
CONTROLLER="$ROOT/components/settings/SettingsProfileController.qml"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
METADATA="$ROOT/js/settings/SettingsMetadata.js"
SOURCES=(
    "$VISIBILITY"
    "$RESET_FUNCTIONS"
    "$PROFILES"
    "$ROOT/js/settings/SettingsScopeRegistry.js"
    "$PERSIST"
    "$METADATA"
    "$MODULES_SECTION"
    "$SETTINGS"
    "$CONTROLLER"
)

[[ -x "$RUNNER" && -f "$SUITE" ]] || {
    echo 'Modules reset-scope QML suite or runner is missing' >&2
    exit 1
}
for file in "${SOURCES[@]}"; do
    [[ -s "$file" ]] || { printf 'Missing Modules reset source: %s\n' "$file" >&2; exit 1; }
done
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 20 ]] || {
    echo 'Modules reset-scope QML suite must contain twenty cases' >&2
    exit 1
}
grep -Fq 'Test.finish("settings-modules-reset-scope", 20)' "$SUITE" || {
    echo 'Modules reset-scope suite case count is not finalized' >&2
    exit 1
}
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_modules_reset_scope_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Modules reset-scope QML suite must be registered exactly once' >&2
    exit 1
}
qsw_assert_contains "$SUITE" 'CAVA row Reset restores overview controls without touching CAVA page preferences' 'CAVA overview reset isolation is covered'
qsw_assert_contains "$SUITE" 'Modules page Reset ignores fields owned by other pages' 'non-overview settings are excluded from page Reset'
qsw_assert_contains "$SUITE" 'Modules page Reset restores every visible row and preserves non-overview state' 'all overview rows are reset without touching other pages'
qsw_assert_contains "$SUITE" 'Modules Save scope matches only the visible overview controls' 'page Save uses the same explicit overview scope'
qsw_assert_contains "$SUITE" 'Notifications row Reset falls back to profile or defaults and rejects unknown rows' 'Notifications legacy widths and unsupported reset targets are handled'
qsw_assert_contains "$SUITE" 'individual row Reset works for every visible Modules row' 'every individual row reset is covered'
qsw_assert_contains "$SUITE" 'Modules page Reset restores Launcher overview fields and stays page-scoped' 'page-level module reset covers Launcher overview values'
qsw_assert_contains "$ROOT/js/settings/SettingsScopeRegistry.js" 'if (scope === "moduleRow")' 'canonical scope registry has a dedicated Modules-row scope'
qsw_assert_contains "$RESET_FUNCTIONS" 'function resetModuleRow(owner, config, moduleName)' 'production reset logic has an overview-only module-row handler'
qsw_assert_contains "$RESET_FUNCTIONS" 'if (overviewNames.indexOf(name) < 0) return' 'unsupported reset targets cannot mutate unrelated settings'
qsw_assert_contains "$ROOT/js/settings/SettingsScopeRegistry.js" 'if (root === "modules" && rowName === "launcher") return false' 'Launcher enablement is tracked as its own scalar config value'
qsw_assert_contains "$ROOT/js/settings/SettingsScopeRegistry.js" 'if (root === "modules" && rowName === "launcher") return false' 'scoped Save/Reset excludes a nonexistent modules.launcher field'
qsw_assert_contains "$PROFILES" 'if (root === "modules" && overviewName === "launcher") continue' 'root map replacement respects Launcher scalar storage'
qsw_assert_contains "$METADATA" 'var moduleOverviewNames = moduleNames.concat(["launcher", "bar"])' 'the overview inventory includes widget rows plus separate Launcher and Bar' 
qsw_assert_contains "$MODULES_SECTION" 'canSaveScope("moduleRow", moduleRow.moduleName)' 'widget row Save follows the same overview-only scope as Reset'
qsw_assert_contains "$MODULES_SECTION" 'saveScope("moduleRow", moduleRow.moduleName)' 'widget row Save persists only overview values'
qsw_assert_contains "$MODULES_SECTION" 'canSaveScope("moduleRow", "launcher")' 'Launcher row Save is overview-scoped'
qsw_assert_contains "$MODULES_SECTION" 'saveScope("moduleRow", "launcher")' 'Launcher row Save persists only overview values'
qsw_assert_contains "$PROFILES" 'if (scope === "moduleRow")' 'profile Save has a production row-specific scope'
qsw_assert_contains "$PROFILES" 'function hasSaveChanges(owner, scope, argument)' 'Save visibility uses the same matcher as scoped persistence'
qsw_assert_contains "$PROFILES" 'function changedPathsFromDelta(delta)' 'dirty paths are materialized once for Save bindings'
qsw_assert_contains "$SETTINGS" 'readonly property var resetOverridePaths: SettingsProfiles.changedPathsFromDelta(resetOverrides)' 'Settings caches dirty paths once per override update'
qsw_assert_contains "$CONTROLLER" 'settings.hasSaveChanges(key, argument)' 'Save availability is separate from Reset visibility'
qsw_assert_contains "$PROFILES" 'output.push([root, rowName])' 'root replacements preserve row-scoped deletions'
qsw_assert_contains "$PERSIST" 'function resetVisibilityOverrides(owner, config, currentSnapshot)' 'dirty cache uses row-level deleted-key paths'
qsw_assert_contains "$PERSIST" 'out[key] = { __reset_deleted__: true }' 'removed map keys remain distinguishable by row'
qsw_assert_not_contains "$MODULES_SECTION" 'canResetScope(moduleRow.moduleName === "dashboard" ? "dashboardModule" : "module", moduleRow.moduleName)' 'Modules-row Reset no longer observes dedicated page settings'
qsw_assert_delimiter_balance "$SUITE" 'Modules reset-scope QML suite delimiters'
qsw_assert_delimiter_balance "$VISIBILITY" 'Modules reset visibility helper delimiters'
qsw_assert_delimiter_balance "$RESET_FUNCTIONS" 'Settings reset helper delimiters'
qsw_assert_delimiter_balance "$CONTROLLER" 'Settings profile controller delimiters'
qsw_assert_delimiter_balance "$SETTINGS" 'Settings singleton delimiters'
bash -n "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit "$status"
    }
    printf 'SKIP: Modules reset-scope QML suite not executed: %s\n' "$binary"
fi
printf 'Modules reset-scope QML suite: twenty cases registered and guarded: OK\n'
