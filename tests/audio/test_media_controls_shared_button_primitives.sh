#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PLAYER="$ROOT/components/Player.qml"
VOLUMES="$ROOT/components/Volumes.qml"
ICON_BUTTON="$ROOT/components/primitives/HoverIconButton.qml"
SURFACE="$ROOT/components/primitives/HoverButtonSurface.qml"
CHECK="$ROOT/CHECK.sh"

for file in "$PLAYER" "$VOLUMES" "$ICON_BUTTON" "$SURFACE"; do test -f "$file"; done

grep -Fq 'Primitives.HoverIconButton {' "$PLAYER"
grep -Fq 'iconText: Config.playerNextIcon' "$PLAYER"
grep -Fq 'iconSize: root.effectivePlayerNextIconSize' "$PLAYER"
grep -Fq 'hoverMode: "none"' "$PLAYER"
grep -Fq 'cursorShape: Qt.PointingHandCursor' "$PLAYER"
grep -Fq 'readonly property bool playerNextSupported:' "$PLAYER"
grep -Fq 'interactionEnabled: root.playerNextControlVisible' "$PLAYER"
grep -Fq 'baseColor: String(Config.playerNextIconColor || "").trim().length > 0 ? Config.playerNextIconColor : Config.text' "$PLAYER"
grep -Fq 'id: playerNextMorph' "$PLAYER"
grep -Fq '"next", root.player.player || ""' "$PLAYER"

# The mute glyph uses the generic button surface, not its own MouseArea.
grep -Fq 'Primitives.HoverButtonSurface {' "$VOLUMES"
grep -Fq 'id: mainVolumeIcon' "$VOLUMES"
grep -Fq 'Quickshell.shellDir + "/scripts/set_mute"' "$VOLUMES"
grep -Fq 'root.expectMainMuteState(nextMuted)' "$VOLUMES"
grep -Fq 'verticalAlignment: Text.AlignVCenter' "$VOLUMES"

# Drag-sensitive main and stream volume controls must keep their specialized handlers.
grep -Fq 'onPressed: mouse => {' "$VOLUMES"
grep -Fq 'onPositionChanged: mouse =>' "$VOLUMES"
grep -Fq 'onReleased:' "$VOLUMES"
grep -Fq 'onWheel: wheel =>' "$VOLUMES"


source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$PLAYER" 'Player QML delimiter balance'
qsw_assert_delimiter_balance "$VOLUMES" 'Volumes QML delimiter balance'
qsw_assert_ancestor_object_contains "$PLAYER" 'Primitives.MorphGeometry {' 'id: playerNextMorph' '"next", root.player.player || ""' 'Player Next keeps its backend-aware command route'
qsw_assert_ancestor_object_not_contains "$PLAYER" 'Primitives.MorphGeometry {' 'id: playerNextMorph' 'MouseArea {' 'Player Next delegates its surface interaction to shared primitive'
qsw_assert_ancestor_object_contains "$VOLUMES" 'Primitives.HoverButtonSurface {' 'id: mainVolumeIcon' 'Quickshell.shellDir + "/scripts/set_mute"' 'mute action stays inside the shared surface'
qsw_assert_ancestor_object_not_contains "$VOLUMES" 'Primitives.HoverButtonSurface {' 'id: mainVolumeIcon' 'MouseArea {' 'mute button does not create a duplicate mouse area'
qsw_assert_contains "$VOLUMES" 'volumeMuteRefreshTimer.restart()' 'mute confirmation uses delayed refresh'
qsw_assert_section_not_contains "$VOLUMES" 'id: mainVolumeIcon' 'id: mainTrack' 'volumePoll.running = false' 'mute click must not restart polling immediately'
qsw_assert_not_contains "$VOLUMES" 'root.mainBackendMuted = root.mainMuted' 'mute click must not fake backend-confirmed state'
for token in mainMuteHasPending mainMutePendingUntil mainPendingMuted; do qsw_assert_contains "$VOLUMES" "$token" "mute pending state: $token"; done
[[ $(grep -c 'MouseArea {' "$VOLUMES") -ge 2 ]] || { echo 'Main and per-stream volume slider handlers must remain separate' >&2; exit 1; }
qsw_assert_contains "$CHECK" 'test_media_controls_shared_button_primitives.sh' 'media controls primitive test is registered'
printf 'Player Next + Volume mute use shared button primitives; volume sliders retain specialized drag/wheel handling: OK\n'
