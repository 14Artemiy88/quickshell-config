#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
WIDGET="$ROOT/components/settings/SettingsNavigation.qml"
CONTROLLER="$ROOT/components/settings/SettingsSearchController.qml"
fail() { echo "Settings search empty-state: FAIL: $*" >&2; exit 1; }

source "$ROOT/tests/lib/assertions.sh"
source_file="$WIDGET"
start='id: settingsSearchStatus'
end='id: mainSettingsTabs'
qsw_assert_contains "$source_file" "$start" 'settings search status item'
for token in 'Config.settingsSearchVisible && root.searchQuery.trim().length > 0 ? 17 : 0' '"Совпадений не найдено"' '"Найдено совпадений: "' 'Behavior on height' 'Behavior on opacity'; do
    qsw_assert_section_contains "$source_file" "$start" "$end" "$token" 'settings search status'
done
qsw_assert_contains "$source_file" 'settingsSearchStatus.height' 'inline search status height'
qsw_assert_not_contains "$source_file" 'settingsSearchPopup' 'obsolete search popup'
grep -Fq 'root.settingsSearchQuery = ""' "$CONTROLLER" || fail 'Escape does not clear the query'
grep -Fq 'root.settingsSearchResults = []' "$CONTROLLER" || fail 'Escape does not clear stale results'
grep -Fq 'root.searchInput.text = ""' "$CONTROLLER" || fail 'Escape does not clear the visible field'
grep -Fq 'root.applySettingsSearchHighlights()' "$CONTROLLER" || fail 'Escape does not remove stale highlight outlines'

echo 'settings search inline result status and Escape clear: OK'
