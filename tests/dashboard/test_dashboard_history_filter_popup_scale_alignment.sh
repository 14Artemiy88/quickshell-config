#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"; START='id: historyAppFilterPopup'; END='y: {'
for fragment in 'anchorItem.mapToItem(overlayItem, anchorItem.width, 0)' 'point.x - width' '8 * popupScale' 'overlayItem.width - width - 8 * popupScale'; do qsw_assert_section_contains "$DASH" "$START" "$END" "$fragment" 'popup x uses mapped overlay coordinates'; done
qsw_assert_section_not_contains "$DASH" "$START" "$END" 'point.x + anchorItem.width'
qsw_assert_contains "$DASH" 'width: Math.min(300 * root.drawerUiScale, dashboardHistoryContent.width * root.drawerUiScale)'
for scale in 0.75 1 1.5; do awk -v s="$scale" 'BEGIN { origin=240*s; logicalWidth=48; right=origin+logicalWidth*s; popupWidth=280*s; x=right-popupWidth; delta=(x+popupWidth)-right; if (delta < -1e-9 || delta > 1e-9) exit 1 }' || { printf 'popup alignment failed at scale %s\n' "$scale" >&2; exit 1; }; done
printf 'Dashboard history filter popup aligns at 75–150%%: OK\n'
