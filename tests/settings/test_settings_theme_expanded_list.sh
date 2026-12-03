#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/settings/sections/SettingsColorsSection.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'text: "Развернуть"' \
 'checked: root.themesExpanded' \
 'progress: root.themesExpanded ? 1 : 0' \
 'model: settings.themeNames' \
 'settings.themePreview(themeCard.themeName)' \
 'settings.applyTheme(themeCard.themeName)' \
 'settings.currentThemeModified' \
 'id: activeThemePreviewRow' \
 'visible: !root.themesExpanded && expandedThemeList.normalizedProgress <= 0.001' \
 'readonly property bool showThemeCombo: !root.themesExpanded' \
 '(!settings.currentThemeModified || !root.editingColors)'; do
 qsw_assert_contains "$FILE" "$needle" "expanded theme palette contract: $needle"
done
qsw_assert_before "$FILE" 'text: "Развернуть"' 'id: expandedThemeList' 'expand toggle precedes list'
qsw_assert_before "$FILE" 'id: expandedThemeList' 'id: themeSelectorSlot' 'theme list precedes fixed selector slot'
qsw_assert_before "$FILE" 'id: themeSelectorSlot' 'id: themeCombo' 'selector slot precedes compact combo'
echo 'Expanded theme palette list and compact selector compatibility: OK'
