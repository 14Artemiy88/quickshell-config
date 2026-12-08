#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/settings/sections/SettingsPlayerSection.qml"

qsw_assert_contains "$QML" 'import "../../primitives"' 'shared MorphGeometry import missing'
for token in \
  'id: playerProgressOptionsMorph' \
  'id: playerProgressOptionsContent' \
  'visible: Config.playerShowProgress || normalizedProgress > 0.001' \
  'fromGeometry: Qt.rect(0, 0, parent.width, 0)' \
  'toGeometry: Qt.rect(0, 0, parent.width, playerProgressOptionsContent.implicitHeight)' \
  'progress: Config.playerShowProgress ? 1 : 0' \
  'animationDuration: Config.animationDuration(180, "appearance")' \
  'animationEasing: Config.animationEasingType("ease-out", Config.playerShowProgress ? "enter" : "exit")'; do
  qsw_assert_ancestor_object_contains "$QML" 'MorphGeometry {' 'id: playerProgressOptionsMorph' "$token" "player progress morph: $token"
done
for token in \
  'value: Config.playerProgressY' \
  'value: Config.playerProgressTrackHeight' \
  'value: Config.playerProgressTrackOffsetY' \
  'targetProperty: "playerProgressTrack"' \
  'targetProperty: "playerProgressFill"' \
  'label: "Цвет дорожки"' \
  'label: "Цвет заполнения"'; do
  qsw_assert_ancestor_object_contains "$QML" 'MorphGeometry {' 'id: playerProgressOptionsMorph' "$token" "player progress dependent setting: $token"
done
qsw_assert_not_contains "$QML" 'visible: Config.playerShowProgress &&' 'child controls must remain alive during exit morph'
qsw_assert_section_contains "$QML" 'text: "Показывать прогресс"' 'MorphGeometry {' 'checked: Config.playerShowProgress' 'progress toggle remains outside morph'
qsw_assert_section_contains "$QML" 'text: "Показывать прогресс"' 'MorphGeometry {' 'Config.playerShowProgress=checked; settings.save()' 'progress toggle save path remains outside morph'
printf 'Player progress settings MorphGeometry integration: OK\n'
