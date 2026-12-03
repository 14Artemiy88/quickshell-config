#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"; start='// Weather keeps the current sample intact.'; end='// Wide Media lead separates track identity'
for token in 'columns: infoCard.wideLead ? 2 : 1' 'Layout.horizontalStretchFactor: infoCard.wideLead ? 42 : 1' 'Layout.horizontalStretchFactor: infoCard.wideLead ? 58 : 1' 'columns: 2' 'text: "Ощущается " + infoCard.comfortText' 'text: "Давление " + infoCard.pressureText + " мм рт. ст."' 'infoCard.windDirection === "Штиль"' '"Ветер " + infoCard.windDirection' 'Layout.alignment: infoCard.wideLead ? Qt.AlignVCenter : Qt.AlignTop'; do qsw_assert_section_contains "$DASH" "$start" "$end" "$token" 'wide Weather layout/data'; done
qsw_assert_contains "$DASH" 'details.push("Атмосферное давление " + pressure + " миллиметров ртутного столба")' 'screen reader pressure details remain available'
printf 'Dashboard wide Weather: 42/58 grouping, supporting metrics and accessibility: OK\n'
