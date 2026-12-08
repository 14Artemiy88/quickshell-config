#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
BROWSER="$ROOT/components/mopidy/MopidyFileBrowser.qml"; LIBRARY="$ROOT/components/mopidy/MopidyLibraryView.qml"; SETTINGS="$ROOT/components/settings/sections/mopidy/SettingsMopidyTimeSection.qml"
qsw_assert_contains "$BROWSER" 'id: browseListView'
qsw_assert_contains "$BROWSER" 'height: controller.effectiveTrackRowHeight' 'browser list uses shared effective row height'
qsw_assert_section_contains "$LIBRARY" 'model: controller.playlists' 'text: "Плейлистов нет"' 'height: controller.effectiveTrackRowHeight' 'playlist list uses shared effective row height'
qsw_assert_contains "$SETTINGS" 'label: "Высота строки списка"'
printf 'Mopidy shared row height: OK\n'
