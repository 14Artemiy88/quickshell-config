#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ROW="$ROOT/components/NetworkConnectionButton.qml"
WIDGET="$ROOT/components/Networks.qml"

source "$ROOT/tests/lib/assertions.sh"
row="$ROW"; widget="$WIDGET"
for needle in \
 'fromGeometry: Qt.rect(0, parent.height / 2, parent.width, 0)' \
 'toGeometry: Qt.rect(0, 0, parent.width, parent.height)' 'clip: true' \
 'rowAnimationProfile === "none" ? 0 : Config.animationNetworkMorphDuration' \
 'easing.type: Config.animationEasingType(root.rowAnimationProfile, "exit")' \
 'onFinished: root.finishExitTransition()' 'height: root.rowHeight' \
 'y: (networkRowMorph.height - height) / 2' 'id: rowContent' \
 'implicitHeight: 32'; do
 qsw_assert_contains "$row" "$needle" "$needle"
done
qsw_assert_contains "$widget" 'height: root.effectiveRowHeight' 'delegate uses adaptive row height'
qsw_assert_contains "$widget" 'onRemovalFinished: function(networkName)' 'removal callback'
qsw_assert_contains "$widget" 'networkRows.setProperty(i, "removing", true)' 'tombstone remains before callback'
qsw_assert_contains "$widget" 'networkRows.remove(index)' 'deferred row removal'
qsw_assert_not_contains "$row" 'opacity: networkRowMorph.normalizedProgress' 'fade-based row disappearance'
qsw_assert_not_contains "$row" 'scale: 0.96 + 0.04 * networkRowMorph.normalizedProgress' 'scale-based row disappearance'
echo 'Networks row exit geometry morph: delegate-owned center collapse and deferred model removal: OK'
