#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PLAYER="$ROOT/components/Player.qml"
start=$'Primitives.MorphGeometry {\n        id: playerNextMorph'
end='property real pendingSeekPercent'
for needle in \
  'id: playerNextMorph' \
  'root.effectivePlayerNextIconSize + 2' \
  'Math.max(0, root.effectivePlayerNextIconSize),' \
  'root.playerNextControlVisible || normalizedProgress > 0.001' \
  'interactionEnabled: root.playerNextControlVisible' \
  '"next", root.player.player || ""' \
  'opacity: playerNextMorph.normalizedProgress' \
  'scale: 0.96 + 0.04 * playerNextMorph.normalizedProgress'; do
  qsw_assert_section_contains "$PLAYER" "$start" "$end" "$needle" "Player next morph: $needle"
done
for backend in deadbeef mopidy spotify; do qsw_assert_contains "$PLAYER" "$backend" "supported next backend: $backend"; done
qsw_assert_contains "$PLAYER" 'root.playerNextMorphProgress = root.playerNextControlVisible ? 1 : 0' 'next morph progress follows backend support and icon visibility'
printf 'Player Next Morph: backend lifecycle, independent geometry, visibility and action route: OK\n'
