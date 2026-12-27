#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SURFACE="$ROOT/components/primitives/HoverButtonSurface.qml"
PRIMITIVE="$ROOT/components/primitives/HoverIconButton.qml"
MOPIDY="$ROOT/components/mopidy/MopidyHoverIcon.qml"
NETWORKS="$ROOT/components/Networks.qml"
NETWORK_BUTTON="$ROOT/components/NetworkConnectionButton.qml"

for file in "$SURFACE" "$PRIMITIVE" "$MOPIDY" "$NETWORKS" "$NETWORK_BUTTON"; do
    test -f "$file"
done

# The low-level primitive owns button hit-testing, hover surface and tooltip.
grep -Fq 'default property alias contentData: contentHost.data' "$SURFACE"
grep -Fq 'readonly property bool hovered: mouseArea.containsMouse' "$SURFACE"
grep -Fq 'signal clicked()' "$SURFACE"
grep -Fq 'property int cursorShape: Qt.PointingHandCursor' "$SURFACE"
grep -Fq 'cursorShape: root.interactionEnabled ? root.cursorShape : Qt.ArrowCursor' "$SURFACE"
grep -Fq 'SettingsPrimitives.SettingsToolTip {' "$SURFACE"
grep -Fq 'visible: root.toolTipText.length > 0 && (root.hovered || root.keyboardFocused)' "$SURFACE"
grep -Fq 'root.hovered && root.hoverBackgroundEnabled' "$SURFACE"
grep -Fq 'root.hovered && root.hoverBorderEnabled' "$SURFACE"

# Icon-only controls share the same lower-level hover/click primitive.
grep -Fq 'Primitives.HoverButtonSurface {' "$PRIMITIVE"
grep -Fq 'root.hoverMode === "background"' "$PRIMITIVE"
grep -Fq 'root.hoverMode === "frame"' "$PRIMITIVE"
grep -Fq 'root.hoverMode === "text"' "$PRIMITIVE"
grep -Fq 'root.hoveredIconColor.a > 0.001 ? root.hoveredIconColor' "$PRIMITIVE"
grep -Fq 'transform: Translate { x: root.iconX; y: root.iconY }' "$PRIMITIVE"
if grep -Eq '^[[:space:]]+y: root.iconY$' "$PRIMITIVE"; then echo 'icon Y offset must not be assigned directly to an anchored Text item' >&2; exit 1; fi
grep -Fq 'Primitives.HoverIconButton {' "$MOPIDY"
grep -Fq 'hoverMode: Config.mopidyHoverMode' "$MOPIDY"
grep -Fq 'hoverColor: Config.mopidyHoverColor' "$MOPIDY"
grep -Fq 'iconX: root.iconX' "$MOPIDY"
grep -Fq 'iconY: root.iconY' "$MOPIDY"

# Full-width Networks connection rows use the same surface but supply their own content.
grep -Fq 'delegate: NetworkConnectionButton {' "$NETWORKS"
grep -Fq 'ListModel {' "$NETWORKS"
grep -Fq 'model: networkRows' "$NETWORKS"
grep -Fq 'function syncNetworkRows()' "$NETWORKS"
grep -Fq 'required property string name' "$NETWORK_BUTTON"
grep -Fq 'required property string type' "$NETWORK_BUTTON"
grep -Fq 'required property string status' "$NETWORK_BUTTON"
grep -Fq 'required property bool removing' "$NETWORK_BUTTON"
grep -Fq 'networkRows.setProperty(existingIndex, "status", status)' "$NETWORKS"
grep -Fq 'Primitives.HoverButtonSurface {' "$NETWORK_BUTTON"
grep -Fq 'backgroundColor: root.active ? Config.activeNetworkBackground : Config.transparent' "$NETWORK_BUTTON"
grep -Fq 'hoverBorderEnabled: true' "$NETWORK_BUTTON"
grep -Fq 'hoverBorderColor: Config.accent' "$NETWORK_BUTTON"
grep -Fq 'onClicked: root.toggleConnection()' "$NETWORK_BUTTON"
grep -Fq 'root.active ? "down" : "up"' "$NETWORK_BUTTON"
grep -Fq 'verticalAlignment: Text.AlignVCenter' "$NETWORK_BUTTON"
grep -Fq 'horizontalAlignment: Text.AlignHCenter' "$NETWORK_BUTTON"
grep -Fq 'width: Math.max(0, parent.width - typeIcon.width - parent.spacing)' "$NETWORK_BUTTON"
if grep -Fq 'anchors.verticalCenterOffset: -3' "$NETWORK_BUTTON"; then
    echo 'Network type icon still uses a manual vertical offset' >&2
    exit 1
fi

# Consumers should not duplicate visual/interaction layers now owned by the primitive.
if grep -Eq 'MouseArea|ToolTip|Rectangle[[:space:]]*\{' "$PRIMITIVE" "$NETWORK_BUTTON"; then
    echo 'HoverIconButton or Networks connection row duplicates the shared surface primitive' >&2
    exit 1
fi
if grep -Eq 'MouseArea|ToolTip|Rectangle[[:space:]]*\{' "$MOPIDY"; then
    echo 'HoverIconButton adapter duplicates primitive rendering/interaction' >&2
    exit 1
fi


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$SURFACE" "test_hover_icon_button_primitive delimiter balance"
qsw_assert_delimiter_balance "$PRIMITIVE" "test_hover_icon_button_primitive delimiter balance"
qsw_assert_delimiter_balance "$MOPIDY" "test_hover_icon_button_primitive delimiter balance"
qsw_assert_delimiter_balance "$NETWORKS" "test_hover_icon_button_primitive delimiter balance"
qsw_assert_delimiter_balance "$NETWORK_BUTTON" "test_hover_icon_button_primitive delimiter balance"
printf 'test_hover_icon_button_primitive: OK\n'
