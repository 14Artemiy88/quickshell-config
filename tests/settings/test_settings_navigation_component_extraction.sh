#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
NAV="$ROOT/components/settings/SettingsNavigation.qml"
SEARCH="$ROOT/components/settings/SettingsSearchController.qml"
FOLDER="$ROOT/components/settings/primitives/SettingsNavigationFolder.qml"
fail() { echo "Settings navigation component extraction: FAIL: $*" >&2; exit 1; }

[[ -f "$NAV" ]] || fail 'SettingsNavigation.qml is missing'
grep -Fq 'SettingsNavigation {' "$WIDGET" || fail 'SettingsWidget does not mount the navigation component'
grep -Fq 'host: root' "$WIDGET" || fail 'navigation host is not passed explicitly'
grep -Fq 'navigationGroups: root.settingsNavigationGroups' "$WIDGET" || fail 'navigation groups are not passed explicitly'
grep -Fq 'searchQuery: root.settingsSearchQuery' "$WIDGET" || fail 'search query is not passed explicitly'
grep -Fq 'searchResults: root.settingsSearchResults' "$WIDGET" || fail 'search results are not passed explicitly'
grep -Fq 'onSearchQueryEdited: query => {' "$WIDGET" || fail 'query edit signal is not handled by the host'
grep -Fq 'root.updateSettingsSearchResults(query)' "$WIDGET" || fail 'query edits are not emitted to the host' 
grep -Fq 'settingsSearchController.searchInput = settingsNavigation.searchInput' "$WIDGET" || fail 'search controller is not connected to the extracted field after component creation'
grep -Fq 'property alias searchInput: settingsSearchInput' "$NAV" || fail 'component does not expose the search input'
grep -Fq 'signal searchQueryEdited(string query)' "$NAV" || fail 'component does not expose query edits'
grep -Fq 'model: root.navigationGroups' "$NAV" || fail 'group rendering is not owned by the extracted component'
grep -Fq 'SettingsNavigationFolder {' "$NAV" || fail 'multi-page groups do not use the shared folder primitive'
grep -Fq 'collapsed: root.host.settingsNavigationGroupCollapsed(groupId)' "$NAV" || fail 'collapse state is not bound to the folder primitive'
grep -Fq 'searchMatchCount: root.host.settingsSearchNavigationGroupMatchCount(groupId)' "$NAV" || fail 'group counters are not passed through the host API'
grep -Fq 'signal toggleRequested()' "$FOLDER" || fail 'folder primitive does not expose its toggle action'
grep -Fq 'default property alias contentData: navigationItems.data' "$FOLDER" || fail 'folder primitive does not expose an inner page content slot'
grep -Fq 'root.host.settingsSearchPageMatchCount(parent.modelData.id)' "$NAV" || fail 'page counters are not connected through host API'
grep -Fq 'ScrollBar.vertical: SettingsScrollBar' "$NAV" || fail 'navigation scroll bar was not extracted'
! grep -Fq 'id: mainSettingsTabs' "$WIDGET" || fail 'old inline sidebar still remains in SettingsWidget'
! grep -Fq 'id: settingsSearchInput' "$WIDGET" || fail 'search input remains duplicated in SettingsWidget'
grep -Fq 'Math.max(0, parent.width - settingsNavigation.width - settingsBody.spacing)' "$WIDGET" || fail 'page content width does not use the responsive component width'

source "$ROOT/tests/lib/assertions.sh"
for file in "$WIDGET" "$NAV" "$SEARCH" "$FOLDER"; do
    qsw_assert_delimiter_balance "$file" "Settings navigation component QML delimiters: ${file#$ROOT/}"
done
echo 'Settings navigation component extraction and explicit host API: OK'
