#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"; CARDS="$ROOT/js/dashboard/DashboardCards.js"
qsw_assert_section_contains "$DASH" '// Ordinary compact cards keep their original stacked summary.' '// Compact wide System:' '!infoCard.expanded && !infoCard.wideLead && infoCard.cardId !== "today"'
SYS_START='// Compact wide System:'; SYS_END='// Compact wide Network:'
for fragment in '!infoCard.expanded && infoCard.wideLead && infoCard.cardId === "system"' 'label: "CPU"' 'label: "RAM"' 'dense: true' 'infoCard.cpuCoreCount' 'infoCard.cpuCorePeak' 'infoCard.ramCapacityText' 'infoCard.topResourceAppName' 'Layout.columnSpan: 2'; do qsw_assert_section_contains "$DASH" "$SYS_START" "$SYS_END" "$fragment"; done
qsw_assert_section_count "$DASH" "$SYS_START" "$SYS_END" 'dense: true' 2
NET_START='// Compact wide Network:'; NET_END='// Compact wide Weather:'
for fragment in '!infoCard.expanded && infoCard.wideLead && infoCard.cardId === "network"' 'ЗАГРУЗКА ↓' 'ОТДАЧА ↑' 'Всего · " + infoCard.detailPrimaryText' 'Всего · " + infoCard.detailSecondaryText' 'infoCard.networkConnectionHeading' 'infoCard.networkConnectionDetails'; do qsw_assert_section_contains "$DASH" "$NET_START" "$NET_END" "$fragment"; done
WEATHER_START='// Compact wide Weather:'; WEATHER_END='// Compact wide Media:'
for fragment in '!infoCard.expanded && infoCard.wideLead && infoCard.cardId === "weather"' 'Layout.horizontalStretchFactor: 42' 'Layout.horizontalStretchFactor: 58' 'iconCode: infoCard.weatherIconCode' 'infoCard.primaryText' 'infoCard.secondaryText' 'infoCard.comfortText' 'infoCard.windDirection' 'infoCard.pressureText'; do qsw_assert_section_contains "$DASH" "$WEATHER_START" "$WEATHER_END" "$fragment"; done
MEDIA_START='// Compact wide Media:'; MEDIA_END='// Wide System lead:'
for fragment in '!infoCard.expanded && infoCard.wideLead && infoCard.cardId === "media"' 'Layout.horizontalStretchFactor: 56' 'Layout.horizontalStretchFactor: 44' 'infoCard.primaryText' 'infoCard.secondaryText' 'infoCard.tertiaryText' 'infoCard.mediaProgressPercent' 'infoCard.mediaRemainingTime'; do qsw_assert_section_contains "$DASH" "$MEDIA_START" "$MEDIA_END" "$fragment"; done
for fragment in 'if ((infoCard.expanded || infoCard.wideLead) && infoCard.ramCapacityAccessibleText !== "")' 'infoCard.networkConnectionAccessibleText' 'infoCard.comfortText || "").trim()' 'infoCard.mediaProgressPercent >= 0' 'infoCard.expanded && infoCard.cardId === "system" && infoCard.wideLead' 'infoCard.expanded && infoCard.cardId === "network"' 'infoCard.expanded && infoCard.cardId === "weather"' 'infoCard.expanded && infoCard.cardId === "media"'; do qsw_assert_contains "$DASH" "$fragment"; done
qsw_assert_contains "$CARDS" 'var COMPACT_CARD_HEIGHTS'; qsw_assert_contains "$CARDS" 'var EXPANDED_CARD_HEIGHTS'; qsw_assert_not_contains "$DASH" 'Process {'
printf 'Dashboard compact wide-lead composition contracts: OK\n'
