#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

FORECAST="$ROOT/components/WeatherForecastItem.qml"
PLAYER="$ROOT/components/Player.qml"
MOPIDY="$ROOT/components/mopidy/MopidyPlaylistDialog.qml"
NETWORK="$ROOT/components/NetworkStat.qml"
PLACEHOLDER="$ROOT/components/WeatherPlaceholder.qml"

qsw_assert_count "$FORECAST" 'animationProfile: Config.animationWeatherMorphProfile' 2 'forecast weather morph profiles'
qsw_assert_count "$FORECAST" 'animationPhase: root.hasHighTemperature ? "enter" : "exit"' 1 'high temperature phase'
qsw_assert_count "$FORECAST" 'animationPhase: root.hasLowTemperature ? "enter" : "exit"' 1 'low temperature phase'
qsw_assert_count "$FORECAST" 'Config.animationEasingType(Config.animationWeatherMorphProfile, root.hasHighTemperature ? "enter" : "exit")' 1 'high temperature easing'
qsw_assert_count "$FORECAST" 'Config.animationEasingType(Config.animationWeatherMorphProfile, root.hasLowTemperature ? "enter" : "exit")' 1 'low temperature easing'
qsw_assert_count "$FORECAST" 'readonly property int forecastMorphDuration: Config.animationDurationForProfile(Config.animationWeatherMorphEnabled, Config.animationWeatherMorphProfile, Config.animationWeatherMorphDuration, "appearance")' 1 'forecast morph duration'

qsw_assert_count "$PLAYER" 'animationProfile: Config.animationPlayerMorphProfile' 3 'player morph profiles'
qsw_assert_count "$PLAYER" 'animationPhase: root.playerMetadataExpanding ? "enter" : "exit"' 1 'player metadata phase'
qsw_assert_count "$PLAYER" 'animationPhase: root.playerNextControlVisible ? "enter" : "exit"' 1 'player next phase'
qsw_assert_count "$PLAYER" 'animationPhase: Config.playerShowProgress ? "enter" : "exit"' 1 'player progress phase'
qsw_assert_count "$PLAYER" 'Config.animationEasingType(Config.animationPlayerMorphProfile, root.playerMetadataExpanding ? "enter" : "exit")' 1 'player metadata easing'
qsw_assert_count "$PLAYER" 'Config.animationEasingType(Config.animationPlayerMorphProfile, root.playerNextControlVisible ? "enter" : "exit")' 1 'player next easing'
qsw_assert_count "$PLAYER" 'Config.animationEasingType(Config.animationPlayerMorphProfile, Config.playerShowProgress ? "enter" : "exit")' 1 'player progress easing'
qsw_assert_count "$PLAYER" 'animationDuration: Config.animationDurationForProfile(Config.animationPlayerMorphEnabled, Config.animationPlayerMorphProfile, Config.animationPlayerMorphDuration, "appearance")' 3 'player morph durations'

qsw_assert_count "$MOPIDY" 'animationProfile: Config.animationMopidyMorphProfile' 1 'Mopidy dialog morph profile'
qsw_assert_count "$MOPIDY" 'animationPhase: controller.playlistDialogVisible ? "enter" : "exit"' 1 'Mopidy dialog phase'
qsw_assert_count "$MOPIDY" 'animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")' 1 'Mopidy dialog duration'

# Forecast icons must retain the direct Image path: wrapping it in MorphGeometry
# previously made the icons disappear in live QML.
qsw_assert_contains "$FORECAST" $'Image {\n        id: forecastIconImage\n        x:' 'forecast icon remains a direct Image with explicit x geometry'
qsw_assert_contains "$FORECAST" 'Keep forecast icons on the original direct Image path' 'forecast icon regression rationale remains documented'

# Existing pilot components remain opt-in; there is no blanket conversion.
qsw_assert_count "$NETWORK" 'animationProfile: Config.animationNetworkMorphProfile' 2 'NetworkStat morph profiles'
qsw_assert_count "$PLACEHOLDER" 'animationProfile: Config.animationWeatherMorphProfile' 1 'WeatherPlaceholder morph profile'

echo 'Expressive component expansion (Weather forecast, Player, Mopidy dialog): OK'
