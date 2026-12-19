#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/tooltip_primitive.qml"
CHECK="$ROOT/CHECK.sh"
PRIMITIVE="$ROOT/components/settings/primitives/SettingsToolTip.qml"

for file in "$RUNNER" "$SUITE" "$PRIMITIVE" "$CHECK"; do
    [[ -s "$file" ]] || { printf 'Settings tooltip suite: missing %s\n' "$file" >&2; exit 1; }
done
[[ -x "$RUNNER" ]] || { echo 'Settings tooltip QML runner is not executable' >&2; exit 1; }
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 5 ]] || {
    echo 'Settings tooltip QML suite must contain five cases' >&2; exit 1;
}
grep -Fq 'Test.finish("settings-tooltip-primitive", 5)' "$SUITE" || {
    echo 'Settings tooltip QML suite case count is not finalized' >&2; exit 1;
}
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_tooltip_primitive_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Settings tooltip suite must be registered exactly once' >&2; exit 1; }

qsw_assert_contains "$PRIMITIVE" 'property real maximumTextWidth' 'shared tooltip exposes a bounded width'
qsw_assert_contains "$PRIMITIVE" 'Config.settingsBackground' 'shared tooltip uses Settings surface palette'
qsw_assert_contains "$PRIMITIVE" 'Config.settingsBorder' 'shared tooltip uses Settings border palette'
qsw_assert_not_contains "$PRIMITIVE" 'Config.accent' 'shared tooltip has no accent stripe or accent-only decoration'
qsw_assert_not_contains "$PRIMITIVE" 'accentColor' 'shared tooltip does not expose an accent marker property'
qsw_assert_not_contains "$PRIMITIVE" 'anchors.left: parent.left' 'shared tooltip has no left-edge accent strip'
qsw_assert_contains "$PRIMITIVE" 'border.color: root.outlineColor' 'tooltip keeps its standard outline'
qsw_assert_contains "$PRIMITIVE" 'Config.settingsFontFamily' 'shared tooltip uses the Settings font'
qsw_assert_contains "$PRIMITIVE" 'Text.WordWrap' 'shared tooltip wraps explanatory text'
qsw_assert_contains "$PRIMITIVE" 'focus: false' 'tooltip never takes keyboard focus'
qsw_assert_contains "$PRIMITIVE" 'modal: false' 'tooltip never blocks interaction with its owner'
qsw_assert_contains "$PRIMITIVE" 'Popup.NoAutoClose' 'Escape and click routing remain owned by Settings'
qsw_assert_contains "$ROOT/components/primitives/HoverButtonSurface.qml" 'SettingsPrimitives.SettingsToolTip {' 'shared action-button tooltip uses common styling'
qsw_assert_contains "$ROOT/components/primitives/HoverButtonSurface.qml" 'property int toolTipDelay: 450' 'shared action-button tooltip keeps a configurable delay'
qsw_assert_contains "$ROOT/components/primitives/HoverButtonSurface.qml" 'delay: root.toolTipDelay' 'shared action-button tooltip applies its configured delay'
qsw_assert_not_contains "$ROOT/components/primitives/HoverButtonSurface.qml" 'ToolTip.visible:' 'action-button primitive has no native attached tooltip'
qsw_assert_contains "$ROOT/components/primitives/DragReorderHandle.qml" 'SettingsPrimitives.SettingsToolTip {' 'drag handle tooltip uses common styling'
qsw_assert_not_contains "$ROOT/components/primitives/DragReorderHandle.qml" 'ToolTip.visible:' 'drag handle has no native attached tooltip'
qsw_assert_contains "$ROOT/components/launcher/Launcher.qml" 'SettingsPrimitives.SettingsToolTip {' 'Launcher mode hints use common styling'
qsw_assert_contains "$ROOT/components/WeatherAttributionLink.qml" 'SettingsPrimitives.SettingsToolTip {' 'weather attribution hint uses common styling'
qsw_assert_contains "$ROOT/components/Dashboard.qml" 'SettingsPrimitives.SettingsToolTip {' 'Dashboard hints use common styling'
qsw_assert_delimiter_balance "$PRIMITIVE" 'Settings tooltip primitive delimiters'
qsw_assert_delimiter_balance "$ROOT/components/primitives/HoverButtonSurface.qml" 'hover button surface delimiters'
qsw_assert_delimiter_balance "$ROOT/components/primitives/DragReorderHandle.qml" 'drag reorder handle delimiters'
qsw_assert_delimiter_balance "$ROOT/components/WeatherAttributionLink.qml" 'weather attribution tooltip delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Settings tooltip QML suite delimiters'

for file in \
    "$ROOT/components/settings/primitives/SettingsSearchHighlight.qml" \
    "$ROOT/components/settings/primitives/SettingsInputField.qml" \
    "$ROOT/components/settings/primitives/SettingsComboBox.qml" \
    "$ROOT/components/settings/primitives/SettingsTabBase.qml" \
    "$ROOT/components/settings/primitives/SettingsGroup.qml" \
    "$ROOT/components/settings/primitives/SettingsNavigationFolder.qml" \
    "$ROOT/components/settings/primitives/SettingsButton.qml" \
    "$ROOT/components/settings/SettingsNavigation.qml" \
    "$ROOT/components/settings/sections/SettingsWindowSection.qml" \
    "$ROOT/components/settings/sections/SettingsLauncherSection.qml" \
    "$ROOT/components/settings/sections/SettingsNotificationsDndSection.qml" \
    "$ROOT/components/settings/sections/SettingsPlayerSection.qml" \
    "$ROOT/components/settings/sections/SettingsModulesSection.qml"; do
    qsw_assert_contains "$file" 'SettingsToolTip {' "shared tooltip adopted by ${file#"$ROOT/"}"
done

if rg -n 'ToolTip\.(visible|text|delay)' "$ROOT/components/settings" --glob '*.qml'; then
    echo 'Native attached ToolTip declarations remain inside Settings; migrate them to SettingsToolTip' >&2
    exit 1
fi
if rg -n 'ToolTip\.(visible|text|delay|timeout)' "$ROOT/components" --glob '*.qml'; then
    echo 'Native attached ToolTip declarations remain in components; migrate them to SettingsToolTip' >&2
    exit 1
fi

while IFS= read -r import_path; do
    [[ -n "$import_path" ]] || continue
    [[ -f "$(dirname "$SUITE")/$import_path" || -d "$(dirname "$SUITE")/$import_path" ]] || {
        printf 'Unresolved QML suite import: %s\n' "$import_path" >&2; exit 1;
    }
done < <(sed -nE 's/^import "([^"]+)"( as [A-Za-z_][A-Za-z0-9_]*)?$/\1/p' "$SUITE")
while IFS= read -r resource_path; do
    [[ -n "$resource_path" ]] || continue
    [[ -f "$(dirname "$SUITE")/$resource_path" ]] || {
        printf 'Unresolved QML FileView resource: %s\n' "$resource_path" >&2; exit 1;
    }
done < <(sed -nE 's/.*Qt\.resolvedUrl\("([^"]+)"\).*/\1/p' "$SUITE")

if resolved="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$resolved"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$resolved" >&2; exit "$status"; }
    printf 'SKIP: Settings tooltip QML runtime unavailable: %s\n' "$resolved"
fi
printf 'Settings tooltip primitive: five cases registered and source-guarded: OK\n'
