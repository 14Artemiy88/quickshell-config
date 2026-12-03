#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
panel="$ROOT/components/mopidy/MopidyTopPanel.qml"
main="$ROOT/components/mopidy/Mopidy.qml"

# Preserve the exact per-object checks formerly performed by Python slicing.
for entry in \
    'topPanelRevealMorph|topPanelWrapper.topPanelRevealed ? "enter" : "exit"' \
    'queueDurationMorph|topPanelRow.queueDurationTargetVisible ? "enter" : "exit"' \
    'volumeControl|Config.mopidyShowVolumePercent ? "enter" : "exit"'; do
    id="${entry%%|*}"
    phase="${entry#*|}"
    qsw_assert_section_contains "$panel" "id: $id" $'\n            }' 'animationProfile: Config.animationMopidyMorphProfile' "Mopidy $id uses module motion profile"
    qsw_assert_section_contains "$panel" "id: $id" $'\n            }' "animationPhase: $phase" "Mopidy $id phase follows target state"
    qsw_assert_section_contains "$panel" "id: $id" $'\n            }' 'animationDuration: Config.animationDurationForProfile(' "Mopidy $id uses profile-aware duration"
    qsw_assert_section_contains "$panel" "id: $id" $'\n            }' 'Config.animationMopidyMorphDuration' "Mopidy $id uses module duration"
    qsw_assert_section_not_contains "$panel" "id: $id" $'\n            }' 'animationEasing: Config.animationEasingType("standard"' "Mopidy $id has no old standard easing override"
done
qsw_assert_section_contains "$main" 'id: addNoticeMorph' $'\n            }' 'animationProfile: Config.animationMopidyMorphProfile' 'add notice uses module motion profile'
qsw_assert_section_contains "$main" 'id: addNoticeMorph' $'\n            }' 'animationPhase: root.addNoticeVisible ? "enter" : "exit"' 'add notice phase follows target state'
qsw_assert_section_contains "$main" 'id: addNoticeMorph' $'\n            }' 'animationDuration: Config.animationDurationForProfile(' 'add notice uses profile-aware duration'
qsw_assert_section_contains "$main" 'id: addNoticeMorph' $'\n            }' 'Config.animationMopidyMorphDuration' 'add notice uses module duration'
qsw_assert_section_not_contains "$main" 'id: addNoticeMorph' $'\n            }' 'animationEasing: Config.animationEasingType("standard"' 'add notice has no old standard easing override'

for token in \
    'progress: topPanelWrapper.topPanelRevealed ? 1 : 0' \
    'progress: topPanelRow.queueDurationTargetVisible ? 1 : 0' \
    'progress: Config.mopidyShowVolumePercent ? 1 : 0' \
    'fromGeometry: Qt.rect(0, 0, parent.width, 0)' \
    'toGeometry: Qt.rect(0, 0, parent.width, 24)' \
    'return id === "volume" ? volumeControl.geometryWidth : 22'; do
    qsw_assert_contains "$panel" "$token" 'top panel visible-state and geometry contract remains intact'
done
for token in \
    'progress: root.addNoticeVisible ? 1 : 0' \
    'visible: root.addNoticeVisible || normalizedProgress > 0.001' \
    'opacity: addNoticeMorph.normalizedProgress' \
    'scale: 0.96 + 0.04 * addNoticeMorph.normalizedProgress'; do
    qsw_assert_contains "$main" "$token" 'Mopidy add notice visible-state and geometry contract remains intact'
done
printf 'Expressive Mopidy top-panel and notice morphs: OK\n'
