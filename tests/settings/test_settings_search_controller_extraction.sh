#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
NAV="$ROOT/components/settings/SettingsNavigation.qml"
CONTROLLER="$ROOT/components/settings/SettingsSearchController.qml"
fail() { echo "Settings search controller extraction: FAIL: $*" >&2; exit 1; }

[[ -f "$CONTROLLER" ]] || fail 'SettingsSearchController.qml is missing'
grep -Fq 'SettingsSearchController {' "$WIDGET" || fail 'SettingsWidget does not instantiate the controller'
grep -Fq 'host: root' "$WIDGET" || fail 'controller does not receive the navigation host'
grep -Fq 'searchRoot: root' "$WIDGET" || fail 'controller does not receive the complete searchable tree'
grep -Fq 'settingsSearchController.searchInput = settingsNavigation.searchInput' "$WIDGET" || fail 'search field is not assigned to the controller after component creation'
grep -Fq 'property alias searchInput: settingsSearchInput' "$NAV" || fail 'navigation component does not expose its search input'
for state in settingsSearchIndex settingsSearchResults settingsSearchQuery; do
    grep -Fq "property alias $state: settingsSearchController.$state" "$WIDGET" || fail "$state compatibility alias is missing"
    grep -Eq "property [A-Za-z]+ $state" "$CONTROLLER" || fail "$state is not owned by the controller"
done
for method in settingsSearchPageInfo settingsSearchSiblingLabel settingsSearchItemLabel settingsSearchGroupHeading settingsSearchSubTabIndex collectSettingsSearchItems clearSettingsSearchHighlights applySettingsSearchHighlights rebuildSettingsSearchIndex updateSettingsSearchResults settingsSearchPageHasMatches settingsSearchNavigationGroupHasMatches settingsSearchSubTabHasMatches openSettingsSearchResult handleSettingsSearchKey; do
    grep -Fq "function $method(" "$CONTROLLER" || fail "$method was not moved to the controller"
done
! grep -Eq 'function (settingsSearchPageInfo|settingsSearchSiblingLabel|settingsSearchItemLabel|settingsSearchGroupHeading|settingsSearchSubTabIndex|collectSettingsSearchItems|clearSettingsSearchHighlights|applySettingsSearchHighlights)\(' "$WIDGET" || fail 'search implementation remains duplicated in SettingsWidget'
for method in rebuildSettingsSearchIndex updateSettingsSearchResults openSettingsSearchResult handleSettingsSearchKey; do
    grep -Fq "settingsSearchController.$method(" "$WIDGET" || fail "SettingsWidget no longer delegates $method"
done

source "$ROOT/tests/lib/assertions.sh"
for file in "$WIDGET" "$NAV" "$CONTROLLER"; do
    qsw_assert_delimiter_balance "$file" "Settings search controller QML delimiters: ${file#$ROOT/}"
done
echo 'Settings search controller extraction: state ownership, in-place highlighting, delegated routing and balanced QML delimiters: OK'
