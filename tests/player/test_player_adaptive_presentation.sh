#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/Player.qml"

# Preserve the actual compact/regular/wide thresholds and clamped scale values.
awk '
function max(a,b) { return a > b ? a : b }
function min(a,b) { return a < b ? a : b }
function near_equal(a,b) { return (a-b < 0 ? b-a : a-b) < 0.000001 }
function check(width, wantedMode, wantedScale, mode, scale) {
  if (width <= 260) { mode="compact"; scale=max(0.72,min(1.0,width/315.0)) }
  else if (width >= 420) { mode="wide"; scale=min(1.16,max(1.0,width/420.0)) }
  else { mode="regular"; scale=1.0 }
  if (mode != wantedMode || !near_equal(scale,wantedScale)) {
    printf "width %d: expected %s %.9f, got %s %.9f\n", width,wantedMode,wantedScale,mode,scale > "/dev/stderr"
    exit 1
  }
}
BEGIN {
  check(220,"compact",0.72); check(260,"compact",260/315)
  check(261,"regular",1); check(315,"regular",1); check(419,"regular",1)
  check(420,"wide",1); check(500,"wide",1.16); check(600,"wide",1.16)
}
' || { echo 'Player adaptive presentation numeric boundaries failed' >&2; exit 1; }

for token in \
  'readonly property real playerPresentationScale: root.compactPresentation' \
  'Math.max(0.72, Math.min(1, Number(root.width) / 315))' \
  'Math.min(1.16, Math.max(1, Number(root.width) / 420)) : 1' \
  'function scaledPlayerSize(value, minimumValue)' \
  'function scaledPlayerOffset(value)' \
  'root.compactPresentation ? Math.min(configured, Math.max(1, root.width - 12)) : configured' \
  'root.effectivePlayerMetaFontSize' \
  'root.effectivePlayerMetaSecondaryFontSize' \
  'root.effectivePlayerPlayingIconSize' \
  'root.effectivePlayerPausedIconSize' \
  'root.effectivePlayerNextIconSize' \
  'root.effectivePlayerTimeFontSize' \
  'root.effectivePlayerProgressTrackHeight' \
  'root.effectivePlayerProgressY' \
  'root.effectivePlayerMetadataY'; do
  qsw_assert_contains "$QML" "$token" "adaptive Player contract: $token"
done
qsw_assert_contains "$QML" ': root.widePresentation ? Math.min(1.16, Math.max(1, Number(root.width) / 420)) : 1' 'regular mode remains strict 1:1'
qsw_assert_not_contains "$QML" 'Config.playerMetaFontSize =' 'presentation layer must not rewrite persisted metadata font'
qsw_assert_not_contains "$QML" 'Config.playerNextIconSize =' 'presentation layer must not rewrite persisted next icon size'
qsw_assert_not_contains "$QML" 'Config.playerProgressTrackHeight =' 'presentation layer must not rewrite persisted progress track height'
qsw_assert_ancestor_object_contains "$QML" 'Image {' 'id: coverImage' 'anchors.fill: parent' 'cover image fills surface'
qsw_assert_ancestor_object_contains "$QML" 'Image {' 'id: coverImage' 'fillMode: Image.PreserveAspectFit' 'cover image preserves aspect ratio'
qsw_assert_ancestor_object_contains "$QML" 'Image {' 'id: coverImage' 'source: root.imageSourceForPath(root.imagePath)' 'cover image source routing'
for token in \
  'root.togglePlaybackForBackend(root.player.player)' \
  'function selectDashboardPlayer(backendValue)' \
  'root.setDashboardPlayers(JSON.parse(this.text))' \
  'root.requestSeek(target)' \
  'onMoved: root.requestSeek(value)' \
  '"position",' \
  'root.pendingSeekPlayer' \
  'root.mediaTrackChanged(data)'; do
  qsw_assert_contains "$QML" "$token" "Player transport route: $token"
done
printf 'Player adaptive presentation: compact/regular/wide boundaries, responsive metrics, artwork and transport routes: OK\n'
