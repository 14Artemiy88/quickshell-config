#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASHBOARD="$ROOT/components/Dashboard.qml"
CARDS="$ROOT/js/dashboard/DashboardCards.js"
qsw_assert_count "$DASHBOARD" 'delegate: InfoCard {' 3 'three fixed-height InfoCard delegates are present'
for token in 'Layout.fillWidth: true' 'Layout.fillHeight: false' 'Layout.alignment: Qt.AlignTop'; do
  qsw_assert_all_brace_blocks_contain "$DASHBOARD" 'delegate: InfoCard {' "$token" "each InfoCard delegate keeps $token"
done
qsw_assert_count "$DASHBOARD" 'Layout.preferredHeight: DashboardCards.cardHeight(modelData.id, Config.dashboardCardSizes)' 1 'horizontal peer uses selected compact/expanded card height'
qsw_assert_count "$DASHBOARD" 'Layout.preferredHeight: modelData.id === cards.spanningCardId' 2 'spanning card height is shared by the two vertical delegates'
qsw_assert_marked_block_contains "$DASHBOARD" $'ColumnLayout {\n                                    id: horizontalPeerColumnSlot' 'Layout.alignment: Qt.AlignTop' 'shorter Bento peer columns stay top-aligned next to taller stacks'
qsw_assert_marked_block_contains "$DASHBOARD" $'Item {\n                Layout.fillHeight: !(infoCard.cardId === \"today\" && infoCard.wideLead)'  'Layout.fillHeight: !(infoCard.cardId === "today" && infoCard.wideLead)' 'card body retains its flexible leading spacer'
qsw_assert_contains "$CARDS" 'var COMPACT_CARD_HEIGHTS = { today: 164, system: 164, network: 164, weather: 164, media: 164 }' 'compact card heights remain consistent'
qsw_assert_contains "$CARDS" 'var EXPANDED_CARD_HEIGHTS = { today: 208, system: 208, network: 208, weather: 208, media: 208 }' 'expanded card heights remain consistent'
echo 'Dashboard shared card geometry, fixed card silhouettes and top-aligned stacks: PASS'