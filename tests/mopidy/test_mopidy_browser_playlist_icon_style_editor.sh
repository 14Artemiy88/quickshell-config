#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SECTION="$ROOT/components/settings/sections/mopidy/SettingsMopidyIconsSection.qml"
BROWSER="$ROOT/components/mopidy/MopidyFileBrowser.qml"
PLAYLIST="$ROOT/components/mopidy/MopidyPlaylistContents.qml"

roles=(
  mopidyBrowseParentIcon mopidyBrowseFolderIcon mopidyBrowseTrackIcon
  mopidyPlaylistRenameIcon mopidyPlaylistHeaderDeleteIcon
)
visibility=(
  mopidyShowBrowseParentIcon mopidyShowBrowseFolderIcon mopidyShowBrowseTrackIcon
  mopidyShowPlaylistRenameIcon mopidyShowPlaylistHeaderDeleteIcon
)
qsw_assert_count "$SECTION" 'SettingsIconStyleEditor {' 16 'all existing Mopidy controls plus five new module roles use the shared icon editor'
for role in "${roles[@]}"; do
  qsw_assert_contains "$CONFIG" "property string $role:" "$role has a Config Glyph property"
  qsw_assert_contains "$CONFIG" "property int ${role}Size:" "$role has a Config size property"
  qsw_assert_contains "$CONFIG" "property string ${role}Color:" "$role has a Config color property"
  qsw_assert_contains "$CONFIG" "property int ${role}X:" "$role has a Config X property"
  qsw_assert_contains "$CONFIG" "property int ${role}Y:" "$role has a Config Y property"
  for key in "$role" "${role}Size" "${role}Color" "${role}X" "${role}Y"; do
    qsw_assert_contains "$DEFAULTS" "$key:" "$key has a profile default"
    qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted"
    qsw_assert_contains "$RESETS" "\"$key\"" "$key participates in Mopidy Reset"
  done
  qsw_assert_contains "$APPLY" 'mopidyBrowserAndPlaylistIconRoles' "$role is normalized through the shared Mopidy icon apply path"
  qsw_assert_contains "$SECTION" "iconProperty: \"$role\"" "$role is connected to its Glyph field"
  qsw_assert_contains "$SECTION" "sizeProperty: \"${role}Size\"" "$role is connected to its size field"
  qsw_assert_contains "$SECTION" "colorProperty: \"${role}Color\"" "$role is connected to its color field"
  qsw_assert_contains "$SECTION" "offsetXProperty: \"${role}X\"" "$role is connected to its X field"
  qsw_assert_contains "$SECTION" "offsetYProperty: \"${role}Y\"" "$role is connected to its Y field"
  qsw_assert_contains "$SECTION" "enabledProperty: \"mopidyShow${role#mopidy}\"" "$role is connected to its visibility field"
done
for key in "${visibility[@]}"; do
  qsw_assert_contains "$CONFIG" "property bool $key:" "$key has a Config visibility property"
  qsw_assert_contains "$DEFAULTS" "$key:" "$key has a profile default"
  qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted"
  qsw_assert_contains "$RESETS" "\"$key\"" "$key participates in Mopidy Reset"
  qsw_assert_contains "$SCOPES" "$key" "$key belongs to the Mopidy icon subtab scope"
done
for token in   'browseRow.browseIconGlyph' 'browseRow.browseIconSize' 'browseRow.browseIconCustomColor'   'browseRow.browseIconOffsetX' 'browseRow.browseIconOffsetY' 'browseRow.browseIconEnabled'   '!browseFolderCoverThumb.visible && browseRow.browseIconEnabled'; do
  qsw_assert_contains "$BROWSER" "$token" "file-browser icon rendering uses $token"
done
qsw_assert_contains "$PLAYLIST" 'Config.mopidyPlaylistRenameIcon' 'playlist rename action uses its configurable Glyph'
qsw_assert_contains "$PLAYLIST" 'Config.mopidyPlaylistHeaderDeleteIcon' 'playlist header delete action uses its configurable Glyph'
qsw_assert_contains "$PLAYLIST" 'controller.openRenamePlaylistDialog()' 'rename action remains connected'
qsw_assert_contains "$PLAYLIST" 'controller.openDeletePlaylistDialog()' 'delete action remains connected'
qsw_assert_delimiter_balance "$SECTION" 'Mopidy icon settings QML delimiters'
qsw_assert_delimiter_balance "$BROWSER" 'Mopidy file-browser QML delimiters'
qsw_assert_delimiter_balance "$PLAYLIST" 'Mopidy playlist QML delimiters'

echo 'Mopidy browser and playlist icon style editor: PASS'
