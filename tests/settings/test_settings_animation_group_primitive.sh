#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PRIM="$ROOT/components/settings/primitives/SettingsAnimationGroup.qml"
for token in 'default property alias extraContent: extraContentColumn.data' 'property var settings: Settings' 'property var changeKeys: null' 'import "../../primitives"' 'height: implicitHeight' 'property real duration: 180' 'property string profile: "ease-in-out"' 'model: ["X1", "Y1", "X2", "Y2"]' 'label: root.profileLabel' 'label: root.durationLabel' 'controlSpacing: 8' 'signal durationEdited(real value)' 'signal profileEdited(string value)' 'root.durationEdited(value)' 'root.profileEdited(selected)' 'root.updateBezierComponent(index, value)' 'function onProfileChanged()' 'visible: root.profile !== "none" || normalizedProgress > 0.001' 'fromGeometry: Qt.rect(0, 0, parent.width, 0)' 'property real detailsTopInset: Math.ceil(Config.settingsUiSize(11) / 2) + 3' 'toGeometry: Qt.rect(0, 0, parent.width, root.detailsTopInset + detailsGroup.implicitHeight)' 'y: root.detailsTopInset' 'progress: root.profile !== "none" ? 1 : 0' 'animationDuration: root.profile === "none" ? 0 : Config.animationDuration(180, "appearance")' 'animationEasing: Config.animationEasingType("ease-out", root.profile !== "none" ? "enter" : "exit")' 'heading: root.detailsHeading' 'Длительность перехода задаётся отдельно' 'Анимация внутренних переходов отключена' 'settings: root.settings' 'changeKeys: root.changeKeys'; do qsw_assert_contains "$PRIM" "$token"; done
for token in 'property bool animationsEnabled' 'SettingsCheckBox {' 'signal animationEnabledEdited(bool value)' 'function onAnimationsEnabledChanged()'; do qsw_assert_not_contains "$PRIM" "$token"; done
qsw_assert_count "$PRIM" 'SettingsRow {' 3
qsw_assert_count "$PRIM" 'SettingsNumberField {' 2
qsw_assert_count "$PRIM" 'SettingsComboBox {' 1
qsw_assert_before "$PRIM" 'SettingsGroup {' 'MorphGeometry {'
qsw_assert_before "$PRIM" 'SettingsComboBox {' 'MorphGeometry {'
qsw_assert_section_contains "$PRIM" 'MorphGeometry {' 'extraContentColumn' 'SettingsGroup {'
for name in player weather mopidy timer; do
    case "$name" in
      player) f="$ROOT/components/settings/sections/SettingsPlayerAnimationSection.qml" ;;
      weather) f="$ROOT/components/settings/sections/SettingsWeatherAnimationSection.qml" ;;
      mopidy) f="$ROOT/components/settings/sections/mopidy/SettingsMopidyAnimationSection.qml" ;;
      timer) f="$ROOT/components/settings/sections/SettingsTimersSection.qml" ;;
    esac
    for token in 'SettingsAnimationGroup {' 'onDurationEdited:' 'onProfileEdited:'; do qsw_assert_contains "$f" "$token"; done
    qsw_assert_not_contains "$f" 'onAnimationEnabledEdited:'
done
WEATHER="$ROOT/components/settings/sections/SettingsWeatherAnimationSection.qml"; TIMER="$ROOT/components/settings/sections/SettingsTimersSection.qml"; MOPIDY="$ROOT/components/settings/sections/mopidy/SettingsMopidyAnimationSection.qml"; PLAYER="$ROOT/components/settings/sections/SettingsPlayerAnimationSection.qml"
qsw_assert_contains "$WEATHER" 'text: "Почасовой прогноз (мс)"'
qsw_assert_not_contains "$WEATHER" 'visible: Config.animationWeatherMorphProfile !== "none"'
qsw_assert_not_contains "$WEATHER" 'height: visible ? 30 : 0'
qsw_assert_not_contains "$TIMER" 'text: Config.animationTimerMorphProfile === "none"'
qsw_assert_contains "$TIMER" 'Профиль управляет появлением и удалением строк'
qsw_assert_contains "$MOPIDY" 'heading: "Появление модуля"'
for token in 'heading: "Что управляется"' 'SettingsDescription {'; do qsw_assert_contains "$PLAYER" "$token"; qsw_assert_contains "$WEATHER" "$token"; done
qsw_assert_not_contains "$PLAYER" 'Config.settingsShowDescriptions' 'Player explainer markers remain available when global comments are hidden'
qsw_assert_not_contains "$WEATHER" 'Config.settingsShowDescriptions' 'Weather explainer markers remain available when global comments are hidden'
for token in 'heading: "Внутренние переходы таймера"' 'heading: "Иконки окна опций"' 'animationTimerOptionsVisibilityStyle'; do qsw_assert_contains "$TIMER" "$token"; done
echo 'SettingsAnimationGroup primitive: shared controls, live bindings, custom content slots, module scopes and independent visibility settings: OK'
