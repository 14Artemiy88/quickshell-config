#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CONTENT="$ROOT/components/settings/SettingsPageContent.qml"
PLAYER="$ROOT/components/settings/pages/SettingsPlayerPage.qml"
MOPIDY="$ROOT/components/settings/pages/SettingsMopidyPage.qml"
fail() { echo "Settings composite pages extraction: FAIL: $*" >&2; exit 1; }

[[ -f "$PLAYER" ]] || fail 'Player page component is missing'
[[ -f "$MOPIDY" ]] || fail 'Mopidy page component is missing'
grep -Fq 'SettingsPages.SettingsPlayerPage {' "$CONTENT" || fail 'Player page is not mounted by SettingsPageContent'
grep -Fq 'SettingsPages.SettingsMopidyPage {' "$CONTENT" || fail 'Mopidy page is not mounted by SettingsPageContent'
grep -Fq 'objectName: "settings-search-page:player"' "$PLAYER" || fail 'Player stable search root is missing'
grep -Fq 'objectName: "settings-search-page:mopidy"' "$MOPIDY" || fail 'Mopidy stable search root is missing'
grep -Fq 'SettingsPlayerSection {' "$PLAYER" || fail 'Player section was not kept inside the Player page'
grep -Fq 'SettingsPlayerAnimationSection {' "$PLAYER" || fail 'Player animation section was not kept inside the Player page'
grep -Fq 'SettingsNumberField {' "$PLAYER" || fail 'Player update interval control was not moved into Player page'
for section in SettingsMopidySection SettingsMopidyTimeSection SettingsMopidyIconsSection SettingsMopidyStatusSection SettingsMopidyAnimationSection; do
    grep -Fq "MopidySettings.$section {" "$MOPIDY" || fail "$section is not owned by the Mopidy page"
done
! grep -Eq 'SettingsPlayerSection[[:space:]]*\{|MopidySettings\.SettingsMopidy(Animation|Time|Icons|Status)?Section[[:space:]]*\{' "$CONTENT" || fail 'composite page sections remain duplicated in SettingsPageContent'

ANIMATION="$ROOT/components/settings/sections/mopidy/SettingsMopidyAnimationSection.qml"
PLAYER_ANIMATION="$ROOT/components/settings/sections/SettingsPlayerAnimationSection.qml"
source "$ROOT/tests/lib/assertions.sh"
for file in "$CONTENT" "$PLAYER" "$MOPIDY" "$ANIMATION" "$PLAYER_ANIMATION"; do
    qsw_assert_delimiter_balance "$file" "Settings composite page QML delimiters: ${file#$ROOT/}"
done
echo 'Settings composite pages extraction: Player/Mopidy page ownership, stable search roots and balanced QML delimiters: OK'
