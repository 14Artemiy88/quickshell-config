#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
RESET="$ROOT/components/settings/primitives/SettingsResetButton.qml"
BUTTON="$ROOT/components/settings/primitives/SettingsButton.qml"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
for file in "$RESET" "$BUTTON" "$WIDGET"; do test -f "$file"; done

grep -Fq 'SettingsButton {' "$RESET" || { echo 'Reset button does not use the standard SettingsButton primitive' >&2; exit 1; }
grep -Fq 'readonly property bool hovered: button.hovered' "$RESET" || { echo 'Reset button hover state is not connected to SettingsButton' >&2; exit 1; }
grep -Fq 'fillOnHover: root.fillOnHover' "$RESET" || { echo 'Reset button does not delegate standard hover fill behavior' >&2; exit 1; }
grep -Fq 'borderOnHover: root.borderOnHover' "$RESET" || { echo 'Reset button does not delegate standard button border styling' >&2; exit 1; }
grep -Fq 'tooltip: root.tooltip' "$RESET" || { echo 'Tooltip was not delegated to SettingsButton' >&2; exit 1; }
grep -Fq 'disabledBorderColor: root.emphasized ? "#ff593d3d" : Config.baseColor' "$RESET" || { echo 'Disabled destructive button must use a muted red border' >&2; exit 1; }
grep -Fq 'disabledTextColor: root.emphasized ? "#ff9999" : Config.textMuted' "$RESET" || { echo 'Disabled destructive button text must use the muted idle red shade' >&2; exit 1; }
grep -Fq 'property color emphasizedColor: "#ff9999"' "$RESET" || { echo 'Default destructive idle color must preserve #ff9999' >&2; exit 1; }
grep -Fq 'property color emphasizedHoverColor: "#ff6666"' "$RESET" || { echo 'Default destructive hover color must preserve #ff6666' >&2; exit 1; }
grep -Fq '(root.hovered ? root.emphasizedHoverColor : root.emphasizedColor)' "$RESET" || { echo 'Destructive button must use configurable idle/hover colors' >&2; exit 1; }
grep -Fq 'property bool fontBold: true' "$RESET" || { echo 'Reset arrow should stay bold regardless of hover state' >&2; exit 1; }
if grep -Eq 'MouseArea|ToolTip|Rectangle[[:space:]]*\{' "$RESET"; then
    echo 'Reset button duplicates rendering or hover interaction already owned by HoverButtonSurface' >&2; exit 1
fi
grep -Fq 'spacing: width < 440 ? 10 : 16' "$WIDGET" || { echo 'Settings sidebar/content gutter is not responsive' >&2; exit 1; }
grep -Fq 'Math.max(0, parent.width - settingsNavigation.width - settingsBody.spacing)' "$WIDGET" || { echo 'Settings content width does not account for the responsive sidebar gutter' >&2; exit 1; }

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/settings/primitives/SettingsResetButton.qml"
[[ -f "$source_file" ]] || source_file="$ROOT/components/settings/primitives/SettingsButton.qml"
for needle in 'SettingsButton {' 'onClicked: root.clicked()' 'root.clicked()' 'property bool fillOnHover: false' 'emphasized: root.emphasized && (!root.emphasizedHoverOnly || root.hovered)' 'disabledBorderColor: root.emphasized ? "#ff593d3d" : Config.baseColor'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
echo 'Reset button uses border-only hover styling and responsive settings sidebar spacing: OK'
