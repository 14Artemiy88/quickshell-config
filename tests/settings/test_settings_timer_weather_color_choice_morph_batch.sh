#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TIMERS="$ROOT/components/settings/sections/SettingsTimersSection.qml"; WEATHER="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
for file in "$TIMERS" "$WEATHER"; do qsw_assert_contains "$file" 'import "../../primitives"'; done
TITLE='id: timerFinishedTitleColorMorph'; BG='id: timerFinishedBackgroundColorMorph'
for token in 'visible: !Config.timerFinishedTitleUsesTimerColor || normalizedProgress > 0.001' 'progress: !Config.timerFinishedTitleUsesTimerColor ? 1 : 0' 'animationDuration: Config.animationDuration(180, "appearance")' 'animationEasing: Config.animationEasingType("ease-out", !Config.timerFinishedTitleUsesTimerColor ? "enter" : "exit")' 'label: "Свой цвет заголовка"' 'targetProperty: "timerFinishedTitleColor"' 'saveOnEdit: true'; do qsw_assert_ancestor_object_contains "$TIMERS" 'MorphGeometry {' "$TITLE" "$token" "Timer title-color morph: $token"; done
qsw_assert_ancestor_object_count "$TIMERS" 'MorphGeometry {' "$TITLE" 'visible:' 1
for token in 'visible: !Config.timerFinishedBackgroundUsesTimerColor || normalizedProgress > 0.001' 'progress: !Config.timerFinishedBackgroundUsesTimerColor ? 1 : 0' 'animationDuration: Config.animationDuration(180, "appearance")' 'animationEasing: Config.animationEasingType("ease-out", !Config.timerFinishedBackgroundUsesTimerColor ? "enter" : "exit")' 'label: "Свой цвет фона"' 'targetProperty: "timerFinishedBackgroundColor"' 'saveOnEdit: true'; do qsw_assert_ancestor_object_contains "$TIMERS" 'MorphGeometry {' "$BG" "$token" "Timer background-color morph: $token"; done
qsw_assert_ancestor_object_count "$TIMERS" 'MorphGeometry {' "$BG" 'visible:' 1
WEATHER_ID='id: weatherComfortOptionsMorph'
for token in 'visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1' '&& (Config.weatherShowComfort || normalizedProgress > 0.001)' 'toGeometry: Qt.rect(0, 0, parent.width, weatherComfortOptionsContent.implicitHeight)' 'progress: Config.weatherShowComfort ? 1 : 0' 'animationDuration: Config.animationDuration(180, "appearance")' 'animationEasing: Config.animationEasingType("ease-out", Config.weatherShowComfort ? "enter" : "exit")' 'id: weatherComfortOptionsContent' 'label: "Цвет обводки"' 'targetProperty: "weatherComfortOutlineColor"' 'targetProperty: "weatherComfortOutlineWidth"' 'id: weatherComfortYField' 'id: weatherComfortOffsetXField'; do qsw_assert_ancestor_object_contains "$WEATHER" 'MorphGeometry {' "$WEATHER_ID" "$token" "Weather comfort morph: $token"; done
qsw_assert_ancestor_object_not_contains "$WEATHER" 'MorphGeometry {' "$WEATHER_ID" 'visible: Config.weatherShowComfort'
qsw_assert_ancestor_object_contains "$WEATHER" 'SettingsCheckBox {' 'id: weatherShowComfortCheckBox' 'checked: Config.weatherShowComfort'
qsw_assert_ancestor_object_contains "$WEATHER" 'SettingsCheckBox {' 'id: weatherShowComfortCheckBox' 'Config.weatherShowComfort = checked; settings.save()'
qsw_assert_contains "$ROOT/CHECK.sh" 'test_settings_timer_weather_color_choice_morph_batch.sh'
qsw_assert_delimiter_balance "$TIMERS"; qsw_assert_delimiter_balance "$WEATHER"
echo 'Timer title/background colors + Weather comfort options MorphGeometry: OK'
