#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/Dashboard.qml"; CARDS="$ROOT/js/dashboard/DashboardCards.js"
qsw_assert_contains "$QML" 'anchors.margins: 18'
qsw_assert_contains "$QML" $'            spacing: 14\n'
qsw_assert_contains "$CARDS" 'var COLUMN_GAP = 6'
qsw_assert_not_contains "$QML" 'ScrollBar.vertical:' 'Dashboard hides the internal vertical scrollbar'
qsw_assert_contains "$QML" 'WheelHandler {'
qsw_assert_contains "$QML" 'cardsFlickable.contentY = Math.max('
count="$(grep -Fo 'Layout.alignment: Qt.AlignTop' "$QML" | wc -l | tr -d ' ')"
(( count >= 3 )) || { printf 'expected at least three top alignments, got %s\n' "$count" >&2; exit 1; }
qsw_assert_not_contains "$QML" 'Math.max(horizontalBentoRowHeight,' 'external content height does not preserve old oversized row floor'
printf 'Dashboard external spacing, natural compact alignment and hidden scrollbar: PASS\n'
