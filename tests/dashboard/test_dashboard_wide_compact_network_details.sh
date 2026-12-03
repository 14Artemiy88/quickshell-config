#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"
start='// Compact wide Network:'; end='// Compact wide Weather:'
for token in '!infoCard.expanded && infoCard.wideLead && infoCard.cardId === "network"' 'Layout.columnSpan: 2' 'text: infoCard.networkConnectionHeading.toUpperCase()' 'text: infoCard.networkConnectionDetails' 'wrapMode: Text.WrapAtWordBoundaryOrAnywhere' 'maximumLineCount: 2' 'elide: Text.ElideRight' 'textFormat: Text.PlainText' 'Layout.preferredHeight: 1' 'spacing: 3'; do qsw_assert_section_contains "$DASH" "$start" "$end" "$token" 'compact wide Network details'; done
for token in 'if (infoCard.expanded || infoCard.wideLead) {' 'if (infoCard.networkConnectionAccessibleText !== "")' '!infoCard.wideLead && infoCard.networkConnectionText !== ""' 'Process {'; do
  if [[ "$token" == 'Process {' ]]; then qsw_assert_not_contains "$DASH" "$token" 'no extra Dashboard polling process'; else qsw_assert_contains "$DASH" "$token"; fi
done
printf 'Dashboard compact wide Network details: wrapping, full-width heading, accessibility and shared sample: OK\n'
