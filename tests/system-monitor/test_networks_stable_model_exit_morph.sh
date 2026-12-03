#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WIDGET="$ROOT/components/Networks.qml"
ROW="$ROOT/components/NetworkConnectionButton.qml"
for needle in \
  'ListModel {' \
  'model: networkRows' \
  'function findNetworkRow(name)' \
  'networkRows.get(i).name === name' \
  'networkRows.setProperty(existingIndex, "status", status)' \
  'networkRows.setProperty(existingIndex, "type", type)' \
  'networkRows.setProperty(i, "removing", true)' \
  'onRemovalFinished: function(networkName)' \
  'networkRows.remove(index)' \
  'function onDataChanged() { root.syncNetworkRows() }'; do
  qsw_assert_contains "$WIDGET" "$needle" "Networks persistent model: $needle"
done
for needle in 'model: root.networkModel' 'model: root.monitor.data.network'; do
  qsw_assert_not_contains "$WIDGET" "$needle" "Networks must not expose transient monitor model"
done
for needle in 'property real rowProgress: 0' 'Component.onCompleted: {' 'root.startEntryTransition();' 'onFinished: root.finishExitTransition()' 'root.removalFinished(root.name)'; do
  qsw_assert_contains "$ROW" "$needle" "Network row-owned exit morph: $needle"
done
qsw_assert_not_contains "$ROW" 'required property real rowProgress' 'row progress is optional'
printf 'Networks stable model and delegate-owned exit morph: OK\n'
