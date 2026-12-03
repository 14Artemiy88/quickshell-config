#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/Networks.qml"
ROW="$ROOT/components/NetworkConnectionButton.qml"

source "$ROOT/tests/lib/assertions.sh"
widget="$WIDGET"; row="$ROW"
qsw_assert_contains "$widget" 'networkRows.append({' 'new connection appended to persistent UI model'
qsw_assert_contains "$widget" 'removing: false' 'new connection starts visible'
qsw_assert_not_contains "$widget" 'rowProgress: 0' 'progress must not be stored on model row'
qsw_assert_not_contains "$widget" 'networkRows.setProperty(i, "rowProgress"' 'model must not own visual progress'
qsw_assert_not_contains "$row" 'required property real rowProgress' 'progress is not a required model role'
for needle in 'property real rowProgress: 0' 'root.transitionInitialized = true' 'if (!root.transitionInitialized)' 'root.rowProgress = 0;' 'root.startEntryTransition();' 'id: exitAnimation' 'onFinished: root.finishExitTransition()'; do
 qsw_assert_contains "$row" "$needle" "$needle"
done
for needle in 'networkRows.remove(index)' 'root.finishNetworkRowRemoval(networkName)'; do qsw_assert_contains "$widget" "$needle" "$needle"; done
echo 'Networks delegate-local transition lifecycle: OK'
