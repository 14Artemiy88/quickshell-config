#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
weather="$ROOT/components/WeatherNow.qml"
timer="$ROOT/components/TimerWidget.qml"
calendar="$ROOT/components/CalendarWidget.qml"
network="$ROOT/components/NetworkStat.qml"

qsw_assert_count "$weather" 'animationProfile: Config.animationWeatherMorphProfile' 3
qsw_assert_count "$weather" 'animationPhase: weatherComfortLabel.shouldShow ? "enter" : "exit"' 1
qsw_assert_count "$weather" 'animationPhase: root.hasData && root.normalizedIconCode !== "" && Config.weatherIconPlacement !== "off" ? "enter" : "exit"' 1
qsw_assert_count "$weather" 'animationPhase: root.hasData ? "enter" : "exit"' 1
qsw_assert_count "$timer" 'animationProfile: Config.animationTimerMorphProfile' 3
qsw_assert_count "$timer" 'animationPhase: Config.timerIconEnabled && root.controlsMode === 0 ? "enter" : "exit"' 1
qsw_assert_count "$timer" 'animationPhase: Config.timerAlarmIconEnabled && root.controlsMode === 0 ? "enter" : "exit"' 1
qsw_assert_count "$calendar" 'animationProfile: Config.animationCalendarMorphProfile' 1
qsw_assert_count "$calendar" 'animationPhase: root.noteOverlayMode !== "" ? "enter" : "exit"' 1
qsw_assert_count "$timer" 'animationProfile: Config.animationTimerVisibilityProfile' 2
qsw_assert_count "$network" 'animationProfile: Config.animationNetworkMorphProfile' 2
qsw_assert_count "$ROOT/components/WeatherPlaceholder.qml" 'animationProfile: Config.animationWeatherMorphProfile' 1
qsw_assert_count "$ROOT/components/WeatherForecastItem.qml" 'animationProfile: Config.animationWeatherMorphProfile' 2
qsw_assert_count "$ROOT/components/Player.qml" 'animationProfile: Config.animationPlayerMorphProfile' 3
qsw_assert_count "$ROOT/components/mopidy/MopidyPlaylistDialog.qml" 'animationProfile: Config.animationMopidyMorphProfile' 1
printf 'Expressive morph expansion 2 (WeatherNow, Timer, Calendar): OK\n'
