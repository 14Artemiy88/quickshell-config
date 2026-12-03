#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/settings/sections/SettingsTimersSection.qml"
qsw_assert_contains "$QML" 'import "../../primitives"'
for token in 'id: timerFinishedImageOptionsMorph' 'id: timerFinishedImageOptionsContent' 'visible: Config.timerFinishedImageEnabled || normalizedProgress > 0.001' 'fromGeometry: Qt.rect(0, 0, parent.width, 0)' 'toGeometry: Qt.rect(0, 0, parent.width, timerFinishedImageOptionsContent.implicitHeight)' 'progress: Config.timerFinishedImageEnabled ? 1 : 0' 'animationDuration: Config.animationDuration(180, "appearance")' 'animationEasing: Config.animationEasingType("ease-out", Config.timerFinishedImageEnabled ? "enter" : "exit")'; do qsw_assert_contains "$QML" "$token"; done
MORPH_START='id: timerFinishedImageOptionsMorph'; MORPH_END='id: timerFinishedImageOptionsContent'
for label in 'Ширина изображения' 'Отступ изображения' 'Цвет заголовка' 'Свой цвет заголовка' 'Размер заголовка' 'Шрифт заголовка' 'Расположение заголовка'; do qsw_assert_section_count "$QML" "$MORPH_START" 'label: "Цвет рамки окна"' "label: \"$label\"" 1; done
qsw_assert_section_count "$QML" "$MORPH_START" 'label: "Цвет рамки окна"' 'visible:' 2
qsw_assert_section_contains "$QML" "$MORPH_START" 'label: "Цвет рамки окна"' 'visible: !Config.timerFinishedTitleUsesTimerColor'
for prop in timerFinishedImageWidth timerFinishedImageMargin timerFinishedTitleColor timerFinishedTitleFontSize timerFinishedTitleFont timerFinishedTitleAlignment; do qsw_assert_section_contains "$QML" "$MORPH_START" 'label: "Цвет рамки окна"' "$prop"; done
for token in 'text: "Показывать изображение"' 'checked: Config.timerFinishedImageEnabled' 'Config.timerFinishedImageEnabled = checked'; do qsw_assert_section_contains "$QML" 'text: "Оформление и показ"' "$MORPH_START" "$token"; done
qsw_assert_section_contains "$QML" 'label: "Путь к изображению"' "$MORPH_START" 'enabled: Config.timerFinishedImageEnabled'
qsw_assert_contains "$QML" 'label: "Цвет рамки окна"'
qsw_assert_delimiter_balance "$QML"
echo 'Timer finished-image options MorphGeometry integration: OK'
