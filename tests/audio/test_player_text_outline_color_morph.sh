#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
QML="$ROOT/components/settings/sections/SettingsPlayerSection.qml"
source "$ROOT/tests/lib/assertions.sh"
for token in \
    'import "../../primitives"' \
    'id: playerTextOutlineColorMorph' \
    'id: playerTextOutlineColorContent' \
    'visible: Config.playerTextOutlineEnabled || normalizedProgress > 0.001' \
    'fromGeometry: Qt.rect(0, 0, parent.width, 0)' \
    'toGeometry: Qt.rect(0, 0, parent.width, playerTextOutlineColorContent.implicitHeight)' \
    'progress: Config.playerTextOutlineEnabled ? 1 : 0' \
    'animationDuration: Config.animationDuration(180, "appearance")' \
    'animationEasing: Config.animationEasingType("ease-out", Config.playerTextOutlineEnabled ? "enter" : "exit")'; do
    qsw_assert_contains "$QML" "$token" 'player text outline shared morph contract'
done
for token in \
    'label: "Цвет обводки"' \
    'value: Config.playerTextOutlineColor' \
    'targetProperty: "playerTextOutlineColor"' \
    'saveOnEdit: true' \
    'allowAlpha: false' \
    'allowTransparent: false'; do
    qsw_assert_ancestor_object_contains "$QML" 'MorphGeometry {' 'id: playerTextOutlineColorMorph' "$token" 'outline color editor remains within the morph block'
done
qsw_assert_ancestor_object_not_contains "$QML" 'MorphGeometry {' 'id: playerTextOutlineColorMorph' 'visible: Config.playerTextOutlineEnabled &&' 'color content stays alive during exit morph'
qsw_assert_preceding_window_contains "$QML" 'id: playerTextOutlineColorMorph' 900 'text: "Обводка текста"' 'outline checkbox remains before its morph'
qsw_assert_preceding_window_contains "$QML" 'id: playerTextOutlineColorMorph' 900 'checked: Config.playerTextOutlineEnabled' 'outline checkbox binding remains intact'
qsw_assert_preceding_window_contains "$QML" 'id: playerTextOutlineColorMorph' 900 'Config.playerTextOutlineEnabled = checked; settings.save()' 'outline checkbox save path remains intact'
echo 'Player text outline color MorphGeometry integration: OK'
