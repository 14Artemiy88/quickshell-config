#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
REGISTRY="$ROOT/tests/qml/settings/navigation_registry.qml"
NORMALIZATION="$ROOT/tests/qml/settings/navigation_normalization.qml"
MODELS="$ROOT/tests/qml/settings/navigation_models.qml"
COMPATIBILITY="$ROOT/tests/qml/settings/navigation_order_compatibility.qml"
HELPERS="$ROOT/tests/qml/settings/reorder_navigation_helpers.qml"
WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"
HANDLE="$ROOT/components/primitives/DragReorderHandle.qml"
REGISTRY_JS="$ROOT/js/settings/SettingsPageRegistry.js"
CONTROLLER="$ROOT/components/settings/SettingsNavigationController.qml"
CHECK="$ROOT/CHECK.sh"

for path in "$RUNNER" "$REGISTRY" "$NORMALIZATION" "$MODELS" "$COMPATIBILITY" "$HELPERS" "$WINDOW" "$HANDLE" "$REGISTRY_JS" "$CONTROLLER" "$CHECK"; do
    [[ -s "$path" ]] || { printf 'Settings navigation ordering source is missing: %s\n' "$path" >&2; exit 1; }
done
[[ -x "$RUNNER" ]] || { echo 'Settings navigation QML test runner is not executable' >&2; exit 1; }

# This was the regression that made the pointer fall through to the window
# drag surface instead of starting an item reorder.
qsw_assert_not_contains "$WINDOW" 'interactionEnabled: !settingsGroupOrderRow.modelData.standalone' \
    'Standalone tabs must keep their top-level drag handle enabled'
qsw_assert_contains "$WINDOW" 'listRepeater: settingsNavigationGroupsOrderRepeater' \
    'Folder and standalone rows share the same top-level reorder list'
qsw_assert_contains "$WINDOW" 'itemIndex: settingsGroupOrderRow.index' \
    'Top-level row handle uses its actual Repeater index'
qsw_assert_contains "$WINDOW" 'settingsWindowColumn.host.moveSettingsNavigationGroupTo(' \
    'Top-level drag commits the moved folder or standalone token'
qsw_assert_contains "$WINDOW" 'Перетаскивайте папки и отдельные вкладки панели настроек за маркер' \
    'Order editor explains that standalone tabs are draggable'
qsw_assert_contains "$HANDLE" 'enabled: root.interactionEnabled && (root.listRepeater !== null || root.reorderAdapter !== null)' \
    'Drag handle is enabled when it receives the shared top-level Repeater'
qsw_assert_contains "$REGISTRY_JS" 'groupId.indexOf("standalone:") === 0' \
    'Navigation registry recognizes standalone tokens in the persisted top-level order'
qsw_assert_contains "$CONTROLLER" 'function moveSettingsNavigationGroupTo(id, toIndex)' \
    'Navigation controller commits top-level reorder indices'

for suite in "$REGISTRY" "$NORMALIZATION" "$MODELS" "$COMPATIBILITY" "$HELPERS"; do
    qsw_assert_delimiter_balance "$suite" "Settings navigation QML suite delimiters: $(basename "$suite")"
done
qsw_assert_delimiter_balance "$WINDOW" 'SettingsWindowSection QML delimiters'
qsw_assert_delimiter_balance "$HANDLE" 'DragReorderHandle QML delimiters'

expected_cases=(7 8 8 4 4)
suites=("$REGISTRY" "$NORMALIZATION" "$MODELS" "$COMPATIBILITY" "$HELPERS")
for index in "${!suites[@]}"; do
    suite="${suites[$index]}"
    expected="${expected_cases[$index]}"
    actual="$(grep -c 'Test\.runCase(' "$suite" || true)"
    [[ "$actual" -eq "$expected" ]] || {
        printf '%s must contain %s cases (found %s)\n' "$(basename "$suite")" "$expected" "$actual" >&2
        exit 1
    }
done
grep -Fq 'Test.finish("settings-navigation-registry", 7)' "$REGISTRY"
grep -Fq 'Test.finish("settings-navigation-normalization", 8)' "$NORMALIZATION"
grep -Fq 'Test.finish("settings-navigation-models", 8)' "$MODELS"
grep -Fq 'Test.finish("settings-navigation-order-compatibility", 4)' "$COMPATIBILITY"
grep -Fq 'Test.finish("settings-reorder-navigation-helpers", 4)' "$HELPERS"

registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_navigation_order_qml_suites.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Settings navigation order QML suite guard must be registered exactly once in CHECK.sh' >&2; exit 1; }
bash -n "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    for suite in "${suites[@]}"; do
        "$RUNNER" "$suite"
    done
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit 1; }
    printf 'SKIP: Settings navigation QML suites not executed: %s\n' "$binary"
fi
printf 'Settings navigation order QML suites: 31 cases, Bar standalone routing and v2268 migration, standalone drag-handle enablement, mixed folder/tab persistence and Modules Order subtab routing guarded: OK\n'
