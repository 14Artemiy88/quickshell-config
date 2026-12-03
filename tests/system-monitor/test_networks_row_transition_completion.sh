#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ROW="$ROOT/components/NetworkConnectionButton.qml"
WIDGET="$ROOT/components/Networks.qml"

source "$ROOT/tests/lib/assertions.sh"
row="$ROW"; widget="$WIDGET"
for needle in 'property real rowProgress: 0' 'progress: root.rowProgress' 'id: entryAnimation' 'id: exitAnimation' 'root.startEntryTransition()' 'Component.onCompleted: {' 'root.transitionInitialized = true' 'onFinished: root.finishExitTransition()' 'root.removalFinished(root.name)' 'if (root.removing)' 'root.startExitTransition()' 'interactionEnabled: !root.removing' 'if (!root.transitionInitialized)'; do
 qsw_assert_contains "$row" "$needle" "$needle"
done
qsw_assert_contains "$widget" 'networkRows.setProperty(i, "removing", true)' 'model row remains marked until completion'
qsw_assert_contains "$widget" 'networkRows.remove(index)' 'model row is removed after completion'
echo 'Network row transition completion: delegate-owned, initialized, reversible explicit exit: OK'
