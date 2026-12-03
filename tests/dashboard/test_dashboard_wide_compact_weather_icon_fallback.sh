#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"; start='// Compact wide Weather:'; end='// Compact wide Media:'
for token in '!infoCard.expanded && infoCard.wideLead && infoCard.cardId === "weather"' 'visible: infoCard.iconSource !== ""' 'id: compactWeatherIconImage' 'source: infoCard.iconSource' 'asynchronous: true' 'visible: compactWeatherIconImage.status !== Image.Ready' 'text: "☁"' 'Layout.preferredWidth: visible ? 38 : 0' 'Layout.preferredHeight: visible ? 38 : 0' 'Layout.maximumWidth: visible ? 38 : 0' 'Layout.maximumHeight: visible ? 38 : 0' 'text: infoCard.primaryText' 'text: infoCard.secondaryText' 'text: "Ощущается " + infoCard.comfortText' 'text: "Давление " + infoCard.pressureText + " мм рт. ст."'; do qsw_assert_section_contains "$DASH" "$start" "$end" "$token" 'compact wide Weather fallback'; done
qsw_assert_not_contains "$DASH" 'Process {' 'weather icon fallback must not add a polling process'
printf 'Dashboard compact wide Weather icon fallback: loading/error placeholder and fixed geometry: OK\n'
