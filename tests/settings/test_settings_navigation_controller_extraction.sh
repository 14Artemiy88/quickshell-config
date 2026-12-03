#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
NAV="$ROOT/components/settings/SettingsNavigationController.qml"
[[ -f "$NAV" ]] || { echo 'SettingsNavigationController.qml is missing' >&2; exit 1; }
grep -Fq 'SettingsNavigationController {' "$WIDGET"
grep -Fq 'host: root' "$WIDGET"
grep -Fq 'property alias currentPageId: settingsNavigationController.currentPageId' "$WIDGET"
grep -Fq 'property alias currentPageSubTabIndex: settingsNavigationController.currentPageSubTabIndex' "$WIDGET"
grep -Fq 'function settingsTabLabelForId(id) { return settingsNavigationController.settingsTabLabelForId(id) }' "$WIDGET"
grep -Fq 'function resetCurrentSettingsPage() { return settingsNavigationController.resetCurrentSettingsPage() }' "$WIDGET"
grep -Fq 'root.host.resetSettingsPageScroll()' "$NAV"
grep -Fq 'root.currentPageSubTabIndex = 0' "$NAV"
grep -Fq 'Qt.callLater(root.host.rebuildSettingsSearchIndex)' "$NAV"
! grep -Fq 'function settingsSubTabChangeSpec(pageId, sub) {' "$WIDGET"
! grep -Fq 'var specs = {' "$WIDGET"
! grep -Fq 'onCurrentPageIdChanged:' "$WIDGET"
! grep -Fq 'function settingsTabOrderNormalized() {' "$WIDGET"

source "$ROOT/tests/lib/assertions.sh"
for file in "$WIDGET" "$NAV"; do
    qsw_assert_delimiter_balance "$file" "Settings navigation controller QML delimiters: ${file#$ROOT/}"
done
echo 'SettingsNavigationController extraction and host API: OK'
