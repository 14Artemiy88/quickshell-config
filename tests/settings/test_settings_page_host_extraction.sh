#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
HOST="$ROOT/components/settings/SettingsPageHost.qml"
CONTENT="$ROOT/components/settings/SettingsPageContent.qml"
NAV="$ROOT/components/settings/SettingsNavigationController.qml"
grep -Fq 'SettingsPageHost {' "$CONTENT"
grep -Fq 'host: root' "$WIDGET"
grep -Fq 'default property alias pageContent: otherColumn.data' "$HOST"
grep -Fq 'function resetScroll()' "$HOST"
grep -Fq 'visible: root.host.currentPageId !== "modules" && root.host.currentPageId !== "themes"' "$CONTENT"
grep -Fq 'objectName: "settings-search-page:calendar"' "$CONTENT"
grep -Fq 'objectName: "settings-search-page:notifications"' "$CONTENT"
grep -Fq 'root.host.settingsSubTabHasChanges(root.host.currentPageId, index)' "$HOST"
grep -Fq 'root.host.resetCurrentSettingsPage()' "$HOST"
! grep -Fq 'id: otherFlick' "$WIDGET"
! grep -Fq 'id: otherColumn' "$WIDGET"
grep -Fq 'SettingsPageContent {' "$WIDGET"
grep -Fq 'function resetScroll()' "$CONTENT"
grep -Fq 'root.host.currentPageId' "$CONTENT"
grep -Fq 'SettingsModulesSection {' "$CONTENT"
grep -Fq 'SettingsColorsSection {' "$CONTENT"
source "$ROOT/tests/lib/assertions.sh"
for file in "$WIDGET" "$HOST" "$CONTENT"; do
    qsw_assert_delimiter_balance "$file" "Settings page host QML delimiters: ${file#$ROOT/}"
done
echo 'Settings page assembly extraction: shared host, dedicated page content component, stable routing, and balanced QML delimiters: OK'
