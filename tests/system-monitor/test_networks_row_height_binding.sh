#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/Networks.qml"
ROW="$ROOT/components/NetworkConnectionButton.qml"

source "$ROOT/tests/lib/assertions.sh"
widget="$WIDGET"; row="$ROW"
qsw_assert_contains "$widget" 'rowHeight: root.effectiveRowHeight' 'configured row height reaches delegate'
qsw_assert_contains "$row" 'property int rowHeight: 32' 'row height default'
qsw_assert_contains "$row" 'height: root.rowHeight' 'morph content natural height'
echo 'Networks row height binding: parent height reaches delegate content: OK'
