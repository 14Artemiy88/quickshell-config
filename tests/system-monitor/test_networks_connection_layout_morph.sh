#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/Networks.qml"; ROW="$ROOT/components/NetworkConnectionButton.qml"
for token in 'implicitHeight: root.contentDrivenHeight' 'Behavior on implicitHeight' 'duration: root.internalAnimationDuration' 'Config.animationEasingType(Config.animationNetworkMorphProfile, root.contentDrivenHeight > root.implicitHeight ? "enter" : "exit")' 'ListModel {' 'model: networkRows' 'function syncNetworkRows()' 'root.findNetworkRow(name)' 'networkRows.setProperty(i, "removing", true)' 'networkRows.remove(index)' 'function finishNetworkRowRemoval(name)' 'onRemovalFinished: function(networkName)' 'move: Transition' 'properties: "x,y"' 'duration: root.internalAnimationDuration'; do qsw_assert_contains "$QML" "$token" 'network connection panel/row behavior'; done
for token in 'onFinished: root.finishExitTransition()' 'implicitHeight: 32' 'id: networkRowMorph' 'property real rowProgress: 0' 'progress: root.rowProgress' 'onClicked: root.toggleConnection()'; do qsw_assert_contains "$ROW" "$token"; done
printf 'Networks connection layout morph: stable model rows, delegate exit and animated panel: OK\n'
