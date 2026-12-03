#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/Networks.qml"
ROW="$ROOT/components/NetworkConnectionButton.qml"

source "$ROOT/tests/lib/assertions.sh"
widget="$WIDGET"; row="$ROW"
for needle in 'ListModel {' 'model: networkRows' 'networkRows.setProperty(i, "removing", true)' 'function finishNetworkRowRemoval(name)' 'networkRows.remove(index)' 'networkRows.append({' 'networkRows.setProperty(existingIndex, "removing", false)' 'root.finishNetworkRowRemoval(networkName)'; do
 qsw_assert_contains "$widget" "$needle" "$needle"
done
for needle in 'required property bool removing' 'property real rowProgress: 0' 'progress: root.rowProgress' 'Component.onCompleted: {' 'root.startEntryTransition();' 'id: exitAnimation' 'onFinished: root.finishExitTransition()'; do
 qsw_assert_contains "$row" "$needle" "$needle"
done
echo 'Networks persistent tombstone and delegate-owned exit lifecycle: OK'
