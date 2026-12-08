#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
bash "$ROOT/tests/mopidy/test_mopidy_queue_artist_line_morph.sh"
bash "$ROOT/tests/mopidy/test_mopidy_search_result_metadata_morph.sh"
qsw_assert_delimiter_balance "$ROOT/components/mopidy/MopidyQueueTrackRow.qml"
qsw_assert_delimiter_balance "$ROOT/components/mopidy/MopidyLibraryView.qml"
printf 'Mopidy artist metadata MorphGeometry batch: OK\n'
