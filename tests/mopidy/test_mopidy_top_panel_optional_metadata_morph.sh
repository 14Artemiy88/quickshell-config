#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PANEL="$ROOT/components/mopidy/MopidyTopPanel.qml"
[[ -f "$ROOT/components/primitives/MorphGeometry.qml" ]] || { echo 'shared MorphGeometry component missing' >&2; exit 1; }
qsw_assert_contains "$PANEL" 'import "../primitives" as Primitives'
QUEUE_START='id: queueDurationSlot'; QUEUE_END='Widgets.MopidyHoverIcon'
qsw_assert_contains "$PANEL" 'readonly property real queueDurationRightEdge: topIconStartX - (totalIconWidth() > 0 ? 6 : 0)'
qsw_assert_contains "$PANEL" 'import "../../js/mopidy/QueueDurationGeometry.js" as QueueDurationGeometry'
for token in 'id: queueDurationSlot' 'x: QueueDurationGeometry.slotX(Config.mopidyQueueDurationAlignment,' 'width: 60' 'visible: topPanelRow.queueDurationTargetVisible || queueDurationMorph.normalizedProgress > 0.001' 'x: 0' 'id: queueDurationMorph' 'fromGeometry: Config.mopidyQueueDurationAlignment === "left"' '? Qt.rect(-4, 0, 56, parent.height)' ': Qt.rect(4, 0, 56, parent.height)' 'toGeometry: Qt.rect(0, 0, 60, parent.height)' 'clip: false' 'id: queueDurationText' 'width: 60' 'scale: 0.96 + 0.04 * queueDurationMorph.normalizedProgress' 'transformOrigin: Config.mopidyQueueDurationAlignment === "left" ? Item.Left : Item.Right' 'animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")' 'animationProfile: Config.animationMopidyMorphProfile' 'animationPhase: topPanelRow.queueDurationTargetVisible ? "enter" : "exit"' 'Config.mopidyQueueDurationMode === "remaining" ? controller.formatDuration(controller.queueRemainingDuration, true) : controller.formatDuration(controller.queueTotalDuration, false)' 'horizontalAlignment: Config.mopidyQueueDurationAlignment === "left" ? Text.AlignLeft : Text.AlignRight'; do qsw_assert_section_contains "$PANEL" "$QUEUE_START" "$QUEUE_END" "$token"; done
for token in 'clip: true' 'opacity:' 'Behavior on opacity' 'volumeControl.geometryWidth' 'topIconStartX'; do qsw_assert_section_not_contains "$PANEL" "$QUEUE_START" "$QUEUE_END" "$token"; done
qsw_assert_not_contains "$PANEL" 'visible: topPanelRow.queueDurationTargetVisible\n'
qsw_assert_contains "$PANEL" 'readonly property real volumeCollapsedX: volumeXForWidth(22)'
qsw_assert_contains "$PANEL" 'readonly property real volumeExpandedX: volumeXForWidth(58)'
qsw_assert_contains "$PANEL" 'return id === "volume" ? volumeControl.geometryWidth : 22'
qsw_assert_contains "$PANEL" 'controller.toggleMixerMute()'
qsw_assert_contains "$PANEL" 'controller.adjustMixerVolume(wheel.angleDelta.y > 0 ? step : -step)'
for token in 'id: volumeControl' 'fromGeometry: Qt.rect(topPanelRow.volumeCollapsedX, 0, 22, parent.height)' 'toGeometry: Qt.rect(topPanelRow.volumeExpandedX, 0, 58, parent.height)' 'progress: Config.mopidyShowVolumePercent ? 1 : 0' 'visible: Config.mopidyShowVolumePercent || volumeControl.normalizedProgress > 0.001'; do qsw_assert_section_contains "$PANEL" 'id: volumeControl' 'id: volumeControlMouse' "$token"; done
qsw_assert_not_contains "$PANEL" 'width: Config.mopidyShowVolumePercent ? 58 : 22'
qsw_assert_not_contains "$PANEL" 'fromGeometry: Qt.rect(topPanelRow.iconXFor("volume")'
qsw_assert_not_contains "$PANEL" 'toGeometry: Qt.rect(topPanelRow.iconXFor("volume")'
qsw_assert_section_not_contains "$PANEL" 'function volumeXForWidth(volumeWidth) {' 'function iconXFor(id)' 'geometryWidth'
qsw_assert_section_not_contains "$PANEL" 'function volumeXForWidth(volumeWidth) {' 'function iconXFor(id)' 'iconXFor('
qsw_assert_not_contains "$PANEL" 'visible: Config.mopidyShowQueueTotalDuration && controller.queueAvailable && controller.tracks.length > 0'
qsw_assert_delimiter_balance "$PANEL"
qsw_assert_contains "$ROOT/CHECK.sh" 'test_mopidy_top_panel_optional_metadata_morph.sh'
echo 'Mopidy top-panel queue-duration and volume-percentage MorphGeometry: OK'
