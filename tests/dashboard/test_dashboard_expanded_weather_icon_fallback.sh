#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"; START='// Weather keeps the current sample intact.'; END='// Wide Media lead separates track identity'
for fragment in 'visible: infoCard.expanded && infoCard.cardId === "weather"' 'visible: infoCard.weatherIconCode !== ""' 'WeatherIcon {' 'iconCode: infoCard.weatherIconCode' 'weatherDescription: infoCard.weatherIconDescription' 'anchors.fill: parent' 'Layout.preferredWidth: visible ? (infoCard.narrow ? 36 : 42) : 0' 'Layout.preferredHeight: visible ? (infoCard.narrow ? 36 : 42) : 0' 'columns: infoCard.wideLead ? 2 : 1' 'Layout.horizontalStretchFactor: infoCard.wideLead ? 42 : 1' 'Layout.horizontalStretchFactor: infoCard.wideLead ? 58 : 1' 'text: "Ощущается " + infoCard.comfortText' 'text: "Давление " + infoCard.pressureText + " мм рт. ст."'; do qsw_assert_section_contains "$DASH" "$START" "$END" "$fragment" 'expanded Weather fallback contract'; done
qsw_assert_section_not_contains "$DASH" "$START" "$END" 'expandedWeatherIcon' 'legacy provider-specific icon node is removed'
qsw_assert_section_not_contains "$DASH" "$START" "$END" 'Process {'
printf 'Dashboard expanded Weather icon shared monochrome SVG contract: OK\n'
