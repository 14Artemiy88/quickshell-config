#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
BUTTON="$ROOT/components/settings/primitives/SettingsButton.qml"
RESET="$ROOT/components/settings/primitives/SettingsResetButton.qml"
DRAG="$ROOT/components/primitives/DragReorderHandle.qml"
ICON="$ROOT/components/primitives/HoverIconButton.qml"
for file in "$BUTTON" "$RESET" "$DRAG" "$ICON"; do test -f "$file"; done

grep -Fq 'property bool fillOnHover: false' "$BUTTON"
grep -Fq 'property color outlineColor: Config.baseColor' "$BUTTON" || { echo 'SettingsButton default outlineColor is undefined' >&2; exit 1; }
grep -Fq 'property bool borderEnabled: true' "$BUTTON" || { echo 'SettingsButton must keep borders enabled by default' >&2; exit 1; }
grep -Fq 'border.width: !root.borderEnabled ? 0' "$BUTTON" || { echo 'SettingsButton must support an explicitly borderless state, including keyboard focus' >&2; exit 1; }
grep -Fq 'root.emphasized || (root.borderOnHover && mouse.containsMouse)' "$BUTTON"
grep -Fq 'property bool fillOnHover: false' "$RESET"
grep -Fq 'backgroundColor: root.hoverMode === "frame" ? Config.settingsBackground : Config.transparent' "$ICON"
grep -Fq 'borderColor: root.hoverMode === "frame" ? Config.baseColor : Config.transparent' "$ICON"
grep -Fq 'hoverBorderEnabled: root.hoverMode === "frame"' "$ICON"
grep -Fq 'DragHandler {' "$DRAG"
grep -Fq 'Accessible.description:' "$DRAG"
grep -Fq 'Alt + ↑/↓' "$DRAG"
grep -Fq 'dropIndicator' "$DRAG"
echo 'Settings buttons and shared drag-reorder handle expose consistent hover, accessibility, and keyboard behavior: OK'
