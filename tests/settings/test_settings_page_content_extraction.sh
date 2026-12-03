#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
CONTENT="$ROOT/components/settings/SettingsPageContent.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
PLAYER_PAGE="$ROOT/components/settings/pages/SettingsPlayerPage.qml"
MOPIDY_PAGE="$ROOT/components/settings/pages/SettingsMopidyPage.qml"
SEARCH_CONTROLLER="$ROOT/components/settings/SettingsSearchController.qml"
HOST="$ROOT/components/settings/SettingsPageHost.qml"

grep -Fq 'SettingsPageContent {' "$WIDGET"
grep -Fq 'host: root' "$WIDGET"
grep -Fq 'settings: root.settings' "$WIDGET"
grep -Fq 'function resetScroll()' "$CONTENT"
grep -Fq 'settingsPageContent.resetScroll()' "$WIDGET"
! grep -Eq 'Settings(Modules|Colors|Calendar|Weather|General|Player|Cava|CpuRam|Network|Volume|Timers|Launcher|Window|Notifications).*Section[[:space:]]*\{' "$WIDGET"
grep -Fq 'SettingsPages.SettingsPlayerPage {' "$CONTENT"
grep -Fq 'SettingsPages.SettingsMopidyPage {' "$CONTENT"
grep -Fq 'SettingsPageHost {' "$CONTENT"

source "$ROOT/tests/lib/assertions.sh"
for file in "$WIDGET" "$HOST" "$CONTENT"; do
    qsw_assert_delimiter_balance "$file" "Settings page content QML delimiters: ${file#$ROOT/}"
done
echo 'Settings page content extraction: stable-ID routing, searchable page roots and balanced QML delimiters: OK'
