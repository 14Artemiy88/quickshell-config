#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
HEADER="$ROOT/components/mopidy/MopidyAlbumHeader.qml"
MAIN="$ROOT/components/mopidy/Mopidy.qml"
source "$ROOT/tests/lib/assertions.sh"

qsw_assert_contains "$HEADER" 'color: stickyHeader ? Config.transparent : controller.hoverBackgroundColor(albumHovered)' 'sticky album title does not draw an opaque background'
qsw_assert_not_contains "$HEADER" 'stickyHeaderBackgroundColor' 'opaque sticky album mask is removed'
qsw_assert_contains "$MAIN" 'id: stickyAlbumLoader' 'queue owns a dedicated sticky album header loader'
qsw_assert_contains "$MAIN" 'height: root.effectiveAlbumHeaderHeight' 'sticky header loader is constrained to the album header height'
qsw_assert_contains "$MAIN" 'y: root.stickyAlbumY' 'sticky header keeps its push-off position during album transitions'
qsw_assert_contains "$MAIN" 'z: 20' 'sticky header remains above the scrolling queue'

qsw_assert_delimiter_balance "$HEADER" 'sticky album header delimiter balance'
printf 'test_mopidy_sticky_album_header_occlusion: OK\n'
