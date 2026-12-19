#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
source="$ROOT/components/launcher/Launcher.qml"
check="$ROOT/CHECK.sh"
for token in \
    'Accessible.role: Accessible.Button' \
    'Accessible.name: String(modelData.label || "Режим Launcher")' \
    'Accessible.description: "Переключает режим Launcher"' \
    'Accessible.onPressAction: root.setMode(modeButton.modelData.mode)' \
    'onClicked: root.setMode(modeButton.modelData.mode)'; do
    qsw_assert_ancestor_object_contains "$source" 'delegate: Item {' 'Accessible.name: String(modelData.label || "Режим Launcher")' "$token" 'mode tabs expose equivalent accessible and pointer actions'
done
for token in \
    'Accessible.role: outputTargetable ? Accessible.Button : Accessible.StaticText' \
    'Accessible.name: outputTargetable ? "Выбрать монитор " + outputName : outputLabel' \
    'Accessible.onPressAction: {' \
    'root.wallpaperSelectScreen(modelData, index)' \
    'onClicked: root.wallpaperSelectScreen(parent.modelData, parent.index)' \
    'enabled: parent.outputTargetable'; do
    qsw_assert_ancestor_object_contains "$source" 'delegate: Rectangle {' 'Accessible.name: outputTargetable ? "Выбрать монитор " + outputName : outputLabel' "$token" 'monitor selector exposes equivalent safe accessible and pointer actions'
done
for pair in 'Все:all' 'Избранное:favorites' 'Недавние:recent'; do
    label="${pair%%:*}"; scope="${pair#*:}"
    qsw_assert_contains "$source" "Accessible.name: \"Область обоев: $label\"" "$label wallpaper scope has an accessible name"
    qsw_assert_contains "$source" "Accessible.onPressAction: root.setWallpaperScope(\"$scope\")"
    qsw_assert_contains "$source" "onClicked: root.setWallpaperScope(\"$scope\")"
done
qsw_assert_contains "$check" 'test_launcher_accessible_mode_and_wallpaper_controls.sh' 'accessibility test remains registered'
printf 'Launcher mode, monitor and wallpaper-scope accessible actions: OK\n'
