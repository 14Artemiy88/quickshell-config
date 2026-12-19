#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/mopidy/Mopidy.qml"
source "$ROOT/tests/lib/assertions.sh"

for token in \
  'property bool hasLastBrowseLocation: false' \
  'property string lastBrowseUri: ""' \
  'property string lastBrowseTitle: "Музыка"' \
  'property var lastBrowseStack: []'; do
  qsw_assert_contains "$FILE" "$token" "Mopidy remembers last folder state: $token"
done

for token in \
  'if (root.libraryMode !== "browse") return' \
  'root.lastBrowseUri = String(root.browseUri || "")' \
  'root.lastBrowseTitle = String(root.browseTitle || "Музыка")' \
  'root.lastBrowseStack = Array.isArray(root.browseStack) ? root.browseStack.slice(0) : []' \
  'root.hasLastBrowseLocation = true'; do
  qsw_assert_function_contains "$FILE" rememberLastBrowseLocation "$token" "Mopidy last-folder snapshot: $token"
done

for token in \
  '!root.hasLastBrowseLocation' \
  'root.browseUri = String(root.lastBrowseUri || "")' \
  'root.browseTitle = String(root.lastBrowseTitle || "Музыка")' \
  'root.browseStack = Array.isArray(root.lastBrowseStack) ? root.lastBrowseStack.slice(0) : []' \
  'browseProcess.running = true' \
  'return true'; do
  qsw_assert_function_contains "$FILE" restoreLastBrowseLocation "$token" "Mopidy last-folder restore: $token"
done

qsw_assert_function_contains "$FILE" toggleSearch 'root.rememberLastBrowseLocation()' 'closing Files stores its current folder'
qsw_assert_function_contains "$FILE" toggleSearch 'if (!root.restoreLastBrowseLocation())' 'reopening Files tries restoring the previous folder first'
qsw_assert_function_contains "$FILE" closeLibraryBrowserToQueue 'root.rememberLastBrowseLocation()' 'tab-based close also preserves the current folder'
qsw_assert_function_contains "$FILE" showSearch 'root.rememberLastBrowseLocation()' 'switching from folders to search preserves the last folder'
qsw_assert_function_contains "$FILE" showPlaylists 'root.rememberLastBrowseLocation()' 'switching from folders to playlists preserves the last folder'
qsw_assert_function_contains "$FILE" showBrowse 'if (wasBrowsing || !root.restoreLastBrowseLocation())' 'returning from another library tab restores the folder while an explicit folder reset stays rooted'

registered="$(grep -Fxc 'run_test "$ROOT/tests/mopidy/test_mopidy_browse_restore_last_folder.sh"' "$ROOT/CHECK.sh" || true)"
[[ "$registered" == 1 ]] || { echo 'Mopidy last-folder test must be registered exactly once in CHECK.sh' >&2; exit 1; }

printf 'test_mopidy_browse_restore_last_folder: OK\n'
