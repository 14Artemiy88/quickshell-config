#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/CalendarWidget.qml"
for token in 'import "primitives" as Primitives' 'id: noteOverlayMorph' 'fromGeometry: Qt.rect(0, 0, root.width, root.height)' 'toGeometry: Qt.rect(0, 0, root.width, root.height)' 'fromRadius: Config.frameRadius + 4' 'toRadius: Config.frameRadius' 'progress: root.noteOverlayMode !== "" ? 1 : 0' 'visible: root.noteOverlayMode !== "" || root.noteOverlayOpacityProgress > 0.001' 'animationDuration: Config.animationDurationForProfile(true, Config.animationCalendarMorphProfile, Config.animationCalendarMorphDuration, "appearance")' 'animationProfile: Config.animationCalendarMorphProfile'; do qsw_assert_contains "$QML" "$token"; done
for token in 'property real noteOverlayOpacityProgress: noteOverlayMode !== "" ? 1 : 0' 'Behavior on noteOverlayOpacityProgress' 'easing.type: Easing.Linear'; do qsw_assert_contains "$QML" "$token"; done
start='Primitives.MorphGeometry {
        id: noteOverlayMorph'; end=$'\n    function shiftMonth'
for token in 'opacity: root.noteOverlayOpacityProgress' 'scale: 0.90 + 0.10 * noteOverlayMorph.animatedProgress' 'animationEasing: Config.animationEasingType(Config.animationCalendarMorphProfile' 'animationBezierCurve: Config.animationBezierCurve(Config.animationCalendarMorphProfile' 'transformOrigin: Item.Center' 'MouseArea {' 'acceptedButtons: Qt.AllButtons' 'Flickable {' 'id: noteOverlayScroll' 'ScrollBar.vertical: ScrollBar {' 'color: "#e6000000"' 'radius: noteOverlayMorph.geometryRadius' 'TextArea {' 'readOnly: root.noteOverlayMode === "view"'; do qsw_assert_section_contains "$QML" "$start" "$end" "$token" 'calendar date overlay geometry/editor'; done
for id in noteOverlayCloseButton noteSaveButton noteDeleteButton calendarMarkButton; do qsw_assert_section_contains "$QML" "$start" "$end" "id: $id" "overlay action $id"; done
qsw_assert_section_contains "$QML" "$start" "$end" 'visible: root.noteOverlayMode === "edit"' 'edit-only calendar actions stay out of the read-only viewer'
qsw_assert_section_contains "$QML" "$start" "$end" 'clip: true' 'only the inner scroll viewport clips overflowing content'
qsw_assert_section_count "$QML" "$start" "$end" 'fromGeometry: Qt.rect(0, 0, root.width, root.height)' 1
qsw_assert_section_count "$QML" "$start" "$end" 'toGeometry: Qt.rect(0, 0, root.width, root.height)' 1
printf 'Calendar note/timer overlay MorphGeometry, scroll viewport and editor actions: OK\n'
