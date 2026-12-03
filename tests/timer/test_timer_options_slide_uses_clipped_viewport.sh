#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OPTIONS="$ROOT/components/TimerOptions.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'id: slideClip' 'anchors.fill: parent' 'clip: true' \
 'id: slideContent' 'width: root.width' 'height: root.height' \
 'transform: Translate {' 'id: popupTranslation' \
 'x: root.slideOffsetX' 'y: root.slideOffsetY' \
 $'Rectangle {\n        parent: slideContent' \
 $'MouseArea {\n        parent: slideContent' \
 $'Column {\n        parent: slideContent'; do
 qsw_assert_contains "$OPTIONS" "$needle" "timer options clipped viewport: $needle"
done
count="$(grep -F -o 'parent: slideContent' "$OPTIONS" | wc -l)"
[[ "$count" -ge 7 ]] || { echo "expected at least 7 clipped-content children, found $count" >&2; exit 1; }
qsw_assert_not_contains "$OPTIONS" $'target: root\n            property: "x"' 'slide animation must not translate root window'
qsw_assert_not_contains "$OPTIONS" $'target: root\n            property: "y"' 'slide animation must not translate root window'
qsw_assert_not_contains "$OPTIONS" 'popupCollapseScale' 'legacy scale-collapse effect must stay removed'
echo 'Timer options slide is clipped to its fixed viewport; card and controls translate together: OK'
