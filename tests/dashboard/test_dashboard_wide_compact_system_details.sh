#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASHBOARD="$ROOT/components/Dashboard.qml"
START='// Compact wide System:'
END='// Compact wide Network:'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'visible: !infoCard.expanded && infoCard.wideLead && infoCard.cardId === "system"' 'compact wide System visibility'
qsw_assert_section_count "$DASHBOARD" "$START" "$END" 'UsageMeter {' 2 'CPU/RAM UsageMeter count'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'visible: infoCard.cpuLoadAverageText !== ""' 'CPU load visibility'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'text: infoCard.cpuLoadAverageText' 'CPU load text'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'visible: infoCard.swapCapacityText !== ""' 'swap capacity visibility'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'text: "Подкачка · " + infoCard.swapCapacityText' 'swap capacity text'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'infoCard.cpuCoreCount > 0' 'CPU core count guard'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'infoCard.ramCapacityText !== ""' 'RAM capacity guard'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" '" · пик " + infoCard.cpuCorePeak + "%"' 'hottest CPU core text'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'infoCard.cpuCorePeakId !== "" ? " · " + infoCard.cpuCorePeakId : ""' 'hottest CPU core id'
qsw_assert_section_contains "$DASHBOARD" "$START" "$END" 'infoCard.cpuCorePeak >= 0' 'hottest CPU peak availability guard'
qsw_assert_section_count "$DASHBOARD" "$START" "$END" 'maximumLineCount: 1' 8 'bounded single-line metrics count'
qsw_assert_section_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' '(infoCard.expanded || infoCard.wideLead) && infoCard.swapCapacityAccessibleText !== ""' 'swap capacity accessible guard'
qsw_assert_section_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' 'details.push(infoCard.swapCapacityAccessibleText)' 'swap capacity accessible text'
qsw_assert_section_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' '(infoCard.expanded || infoCard.wideLead) && infoCard.cpuLoadAverageAccessibleText !== ""' 'CPU load accessible guard'
qsw_assert_section_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' 'details.push(infoCard.cpuLoadAverageAccessibleText)' 'CPU load accessible text'
qsw_assert_section_not_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' 'if (infoCard.expanded && infoCard.swapCapacityAccessibleText !== "")' 'swap announcement not restricted to expanded cards'
qsw_assert_section_not_contains "$DASHBOARD" 'function accessibleDetails()' 'onActiveFocusChanged:' 'if (infoCard.expanded && infoCard.cpuLoadAverageAccessibleText !== "")' 'CPU load announcement not restricted to expanded cards'
qsw_assert_not_contains "$DASHBOARD" 'Process {' 'system detail expansion adds no polling process'
printf 'Dashboard wide compact System details: OK\n'
