#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
ROW="$ROOT/components/NetworkConnectionButton.qml"
WIDGET="$ROOT/components/Networks.qml"
source "$ROOT/tests/lib/assertions.sh"
row="$ROW"
widget="$WIDGET"
for token in 'id: networkRowMorph' 'property real rowProgress: 0' 'Component.onCompleted: {' 'root.startEntryTransition();' 'toGeometry: Qt.rect(0, 0, parent.width, parent.height)' 'rowAnimationProfile === "none" ? 0 : Config.animationNetworkMorphDuration' 'id: entryAnimation' 'id: exitAnimation' 'onFinished: root.finishExitTransition()' 'interactionEnabled: !root.removing' 'onClicked: root.toggleConnection()' 'required property bool removing'; do
    qsw_assert_contains "$row" "$token" 'Network row lifecycle contract'
done
qsw_assert_contains "$widget" 'networkRows.append({' 'stable append model'
qsw_assert_contains "$widget" 'removing: false' 'non-removing new rows'
qsw_assert_contains "$widget" 'model: networkRows' 'stable backing model'
qsw_assert_not_contains "$widget" 'rowProgress: 0' 'delegate-owned transition progress'
