#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FB="$ROOT/components/mopidy/MopidyFileBrowser.qml"; TP="$ROOT/components/mopidy/MopidyTopPanel.qml"
for file in "$FB" "$TP"; do qsw_assert_contains "$file" 'import "../primitives" as Primitives'; qsw_assert_delimiter_balance "$file"; done
[[ -f "$ROOT/components/primitives/MorphGeometry.qml" ]] || { echo 'shared MorphGeometry source file missing' >&2; exit 1; }
for token in 'id: fileFilterMorph' 'visible: controller.fileFilterOpen || normalizedProgress > 0.001' 'fromGeometry: Qt.rect(0, 0, parent.width, 0)' 'toGeometry: Qt.rect(0, 0, parent.width, 31)' 'progress: controller.fileFilterOpen ? 1 : 0' 'animationPhase: controller.fileFilterOpen ? "enter" : "exit"' 'animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")' 'animationProfile: Config.animationMopidyMorphProfile' 'height: Math.max(0, parent.height - 26 - fileFilterMorph.geometryHeight)' 'height: 27' 'placeholderText: "Фильтр файлов…"' 'onTextChanged: controller.fileFilterQuery = text' 'controller.closeFileFilter(true)' 'controller.closeFileFilter(false)' $'Column {\n        anchors.fill: parent\n        spacing: 0'; do qsw_assert_contains "$FB" "$token"; done
for token in 'visible: controller.fileFilterOpen\n' 'controller.fileFilterOpen ? 57 : 26'; do qsw_assert_not_contains "$FB" "$token"; done
for token in 'id: topPanelRevealMorph' 'visible: topPanelWrapper.topPanelRevealed || normalizedProgress > 0.001' 'fromGeometry: Qt.rect(0, 0, parent.width, 0)' 'toGeometry: Qt.rect(0, 0, parent.width, 24)' 'progress: topPanelWrapper.topPanelRevealed ? 1 : 0' 'animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled && Config.mopidyHideTopPanel, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")' 'animationProfile: Config.animationMopidyMorphProfile' 'animationPhase: topPanelWrapper.topPanelRevealed ? "enter" : "exit"' 'controller.toggleSearch()' 'controller.stopPlayback()' 'controller.clearQueue()' 'height: Config.mopidyHideTopPanel ? Config.mopidyTopPanelOffsetY : (24 + Config.mopidyTopPanelOffsetY)'; do qsw_assert_contains "$TP" "$token"; done
qsw_assert_section_contains "$TP" 'id: topPanelRow' 'readonly property var normalizedTopIconOrder' 'width: parent.width'
qsw_assert_section_contains "$TP" 'id: topPanelRow' 'readonly property var normalizedTopIconOrder' 'height: 24'
qsw_assert_before "$TP" 'height: 24' 'readonly property var normalizedTopIconOrder'
qsw_assert_not_contains "$TP" 'visible: topPanelWrapper.topPanelRevealed\n'
qsw_assert_contains "$ROOT/CHECK.sh" 'run_test "$ROOT/tests/mopidy/test_mopidy_morph_expansions_batch.sh"'
echo 'Mopidy file-filter and top-panel MorphGeometry batch: OK'
