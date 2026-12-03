#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"
start='// Network expansion shows both live rate and accumulated transfer totals.'; end='// Weather keeps the current sample intact'
for token in 'spacing: infoCard.wideLead ? DashboardCards.WIDE_LEAD_GROUP_GAP : 12' 'infoCard.primaryText.replace("↓", "").trim()' 'infoCard.secondaryText.replace("↑", "").trim()' 'infoCard.wideLead ? "Всего · " + infoCard.detailPrimaryText : infoCard.detailPrimaryText' 'infoCard.wideLead ? "Всего · " + infoCard.detailSecondaryText : infoCard.detailSecondaryText'; do qsw_assert_section_contains "$DASH" "$start" "$end" "$token" 'wide Network transfer groups'; done
qsw_assert_section_count "$DASH" "$start" "$end" 'spacing: infoCard.wideLead ? 6 : 4' 2 'download/upload groups retain balanced internal spacing'
for token in 'readonly property string networkConnectionHeading:' 'readonly property string networkConnectionDetails:'; do qsw_assert_contains "$DASH" "$token"; done
start='// The wide lead gives active connection details their own full-width';
conn_start='// The wide lead gives active connection details their own full-width'; conn_end='// Weather keeps the current sample intact'
for token in 'infoCard.wideLead && infoCard.networkConnectionText !== ""' 'text: infoCard.networkConnectionHeading.toUpperCase()' 'text: infoCard.networkConnectionDetails' 'Layout.fillWidth: true' 'wrapMode: Text.WrapAtWordBoundaryOrAnywhere' 'maximumLineCount: 2' 'textFormat: Text.PlainText' '!infoCard.wideLead && infoCard.networkConnectionText !== ""'; do qsw_assert_section_contains "$DASH" "$conn_start" "$conn_end" "$token" 'active connection layout/accessibility'; done
qsw_assert_contains "$DASH" 'networkConnectionAccessibleText'
qsw_assert_not_contains "$DASH" 'Process {' 'no additional Network poll process'
printf 'Dashboard wide Network: paired rates, labelled totals and full-width connections: OK\n'
