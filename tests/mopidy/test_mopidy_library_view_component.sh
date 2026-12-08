#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MAIN="$ROOT/components/mopidy/Mopidy.qml"
VIEW="$ROOT/components/mopidy/MopidyLibraryView.qml"

grep -Fq 'MopidyWidgets.MopidyLibraryView {' "$MAIN"
grep -Fq 'controller: root' "$MAIN"
grep -Fq 'property var controller' "$VIEW"
grep -Fq 'visible: controller.searchOpen' "$VIEW"
grep -Fq 'MopidyWidgets.MopidyFileBrowser {' "$VIEW"
grep -Fq 'MopidyWidgets.MopidyPlaylistContents {' "$VIEW"
grep -Fq 'visible: libraryRoot.controller.libraryMode === "browse"' "$VIEW"
grep -Fq 'visible: libraryRoot.controller.libraryMode === "playlistItems"' "$VIEW"
grep -Fq 'controller: libraryRoot.controller' "$VIEW"
if grep -Fq 'controller: controller' "$VIEW"; then echo 'Self-referential controller binding in MopidyLibraryView.qml' >&2; exit 1; fi
grep -Fq 'controller.addSearchResult(modelData.uri, modelData.name)' "$VIEW"
grep -Fq 'function focusBrowsePanel()' "$VIEW"
grep -Fq 'function focusFileFilter()' "$VIEW"
grep -Fq 'function clearFileFilterField()' "$VIEW"
grep -Fq 'function focusSearchField()' "$VIEW"
grep -Fq 'libraryView.focusBrowsePanel()' "$MAIN"
grep -Fq 'libraryView.focusSearchField()' "$MAIN"
if grep -Eq '\broot\.|controller: root' "$VIEW"; then
    echo 'Unexpected parent-local reference in MopidyLibraryView.qml' >&2
    exit 1
fi

source "$ROOT/tests/lib/assertions.sh"
qsw_assert_delimiter_balance "$VIEW" "test_mopidy_library_view_component delimiter balance"
printf 'test_mopidy_library_view_component: OK\n'
