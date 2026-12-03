#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FILE="$ROOT/components/mopidy/Mopidy.qml"
BROWSER="$ROOT/components/mopidy/MopidyFileBrowser.qml"
LIBRARY="$ROOT/components/mopidy/MopidyLibraryView.qml"

for token in \
  'property bool fileFilterOpen: false' \
  'property string fileFilterQuery: ""' \
  'readonly property var filteredBrowseDisplayEntries:' \
  'root.fileFilterOpen = true' \
  'MopidyWidgets.MopidyLibraryView {' \
  'controller: root'; do
  qsw_assert_contains "$FILE" "$token" "Mopidy root file-filter contract: $token"
done

for token in \
  'MopidyWidgets.MopidyFileBrowser {' \
  'controller: libraryRoot.controller' \
  'Совпадений нет' \
  'function focusBrowsePanel()' \
  'function focusFileFilter()' \
  'function clearFileFilterField()' \
  'function focusSearchField()' \
  'model: controller.searchResults'; do
  qsw_assert_contains "$LIBRARY" "$token" "Mopidy library filter contract: $token"
done

for token in \
  'event.text === "/"' \
  'controller.closeFileFilter(true)' \
  'controller.closeFileFilter(false)' \
  'property var controller' \
  'controller.fileFilterOpen' \
  'controller.fileFilterQuery' \
  'model: controller.filteredBrowseDisplayEntries' \
  'fileFilterField.forceActiveFocus()' \
  'controller.addBrowseFolder(modelData.uri, modelData.name)' \
  'controller.browseUriAt(modelData.uri, modelData.name)' \
  'modelData.type === "track" && (mouse.button === Qt.LeftButton || mouse.button === Qt.RightButton)' \
  'controller.addSearchResult(modelData.uri, modelData.name)'; do
  qsw_assert_contains "$BROWSER" "$token" "Mopidy browser filter contract: $token"
done

qsw_assert_not_contains "$BROWSER" 'root.' 'extracted Mopidy browser must not reference root'
qsw_assert_not_contains "$LIBRARY" 'root.' 'extracted Mopidy library view must not reference root'
qsw_assert_not_contains "$FILE" 'fileFilterField' 'Mopidy root must not access browser internals'
printf 'Mopidy file filter/browser component: OK\n'
