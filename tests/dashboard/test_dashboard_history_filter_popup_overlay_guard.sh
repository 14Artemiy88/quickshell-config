#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"; START='id: historyAppFilterPopup'; END='width: Math.min(300 * root.drawerUiScale, dashboardHistoryContent.width * root.drawerUiScale)'
for axis in x y; do qsw_assert_section_contains "$DASH" "$START" "$END" "$axis: {" "$axis popup geometry exists"; done
for fragment in 'var overlayItem = Overlay.overlay' 'var anchorItem = historyAppFilterButton' 'if (!overlayItem || !anchorItem) return 8' 'if (!point) return 8'; do qsw_assert_section_contains "$DASH" "$START" "$END" "$fragment" 'popup geometry null guard'; done
qsw_assert_section_before "$DASH" "$START" "$END" 'if (!overlayItem || !anchorItem) return 8' 'overlayItem.width' 'x null guard precedes overlay width access'
qsw_assert_section_before "$DASH" "$START" "$END" 'if (!overlayItem || !anchorItem) return 8' 'overlayItem.height' 'y null guard precedes overlay height access'
qsw_assert_section_contains "$DASH" 'x: {' 'y: {' 'overlayItem.width'
qsw_assert_section_contains "$DASH" 'y: {' "$END" 'overlayItem.height'
qsw_assert_section_not_contains "$DASH" "$START" "$END" 'Overlay.overlay.width'
qsw_assert_section_not_contains "$DASH" "$START" "$END" 'Overlay.overlay.height'
qsw_assert_section_contains "$DASH" "$START" "$END" 'Math.max(8 * popupScale,' 'scaled top margin preserved'
printf 'Dashboard history filter popup null-overlay geometry guards: OK\n'
