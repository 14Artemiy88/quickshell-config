#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/settings/primitives/SettingsGroup.qml"
for pair in \
 'anchors.topMargin: root.hasHeading ? 8 : 0|framed top edge moves under legend' \
 'id: headingBorderCutout|explicit border cutout' \
 'x: headingLabel.x - 5|cutout extends text bounds' \
 'y: 8 - root.borderWidth|cutout covers top stroke' \
 'color: root.headingBackgroundColor|cutout follows surface color' \
 'property color headingBackgroundColor:|surface color override' \
 'y: 2|legend remains within item geometry'; do
 IFS='|' read -r needle label <<< "$pair"; qsw_assert_contains "$source_file" "$needle" "$label"
done
echo 'SettingsGroup title interrupts the top border and remains within layout bounds: OK'
