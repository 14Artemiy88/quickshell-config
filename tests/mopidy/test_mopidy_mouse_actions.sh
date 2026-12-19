#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
GROUP="$ROOT/components/settings/groups/SettingsMouseActionsGroup.qml"
SECTION="$ROOT/components/settings/sections/mopidy/SettingsMopidyMouseActionsSection.qml"

contexts=(mopidyQueue mopidyAlbum mopidyPlaylistItem mopidyBrowseItem mopidyPlaylist mopidySearchResult mopidyVolume mopidyUnavailable)
for context in "${contexts[@]}"; do
    for button in Left Middle Right; do
        key="${context}Mouse${button}Action"
        qsw_assert_contains "$CONFIG" "property string $key: SettingsDefaults.value(\"$key\")" "$key is exposed by Config"
        qsw_assert_contains "$DEFAULTS" "$key:" "$key has a default"
        qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted"
        qsw_assert_contains "$SCOPES" "\"$key\"" "$key belongs to the Mopidy settings scope"
        qsw_assert_contains "$RESETS" "\"$key\"" "$key is restored by Mopidy reset"
        qsw_assert_contains "$GROUP" "function on${key^}Changed()" "$key refreshes its selector after profile changes"
    done
done

qsw_assert_contains "$SCHEMA" 'mopidyQueue: { left: "play_track", middle: "remove_track", right: "none"' 'queue actions are normalized'
qsw_assert_contains "$APPLY" 'mopidyPlaylistItem: { left: "add_track", middle: "remove_track", right: "add_track" }' 'playlist item defaults are applied'
qsw_assert_contains "$SECTION" 'heading: "Очередь — трек — действия мыши"' 'queue action settings are visible on Mopidy page'
qsw_assert_contains "$SECTION" 'heading: "Обзор — папки и треки — действия мыши"' 'browse action settings are visible on Mopidy page'
qsw_assert_contains "$SECTION" 'heading: "Mopidy недоступен — действия мыши"' 'unavailable Mopidy action settings are visible in the dedicated subtab'
qsw_assert_contains "$SECTION" 'currentPageSubTabIndex === 5' 'all Mopidy mouse settings are routed to the dedicated subtab'
qsw_assert_contains "$ROOT/components/settings/pages/SettingsMopidyPage.qml" 'SettingsMopidyMouseActionsSection {' 'dedicated mouse actions section is registered on the page'
qsw_assert_contains "$SECTION" 'Переключать Mopidy по ПКМ на Player' 'Player right-click behavior is grouped with mouse actions'

for pair in \
    'MopidyQueueTrackRow.qml|Config.mopidyQueueMouseLeftAction|play_track' \
    'MopidyAlbumHeader.qml|Config.mopidyAlbumMouseMiddleAction|remove_album' \
    'MopidyPlaylistContents.qml|Config.mopidyPlaylistItemMouseMiddleAction|remove_track' \
    'MopidyFileBrowser.qml|Config.mopidyBrowseItemMouseRightAction|add_item' \
    'MopidyLibraryView.qml|Config.mopidyPlaylistMouseMiddleAction|delete_playlist' \
    'MopidyLibraryView.qml|Config.mopidySearchResultMouseLeftAction|add_track' \
    'MopidyTopPanel.qml|Config.mopidyVolumeMouseLeftAction|toggle_mute'; do
    IFS='|' read -r file config action <<< "$pair"
    qsw_assert_contains "$ROOT/components/mopidy/$file" "$config" "$file dispatches configured actions"
    qsw_assert_contains "$ROOT/components/mopidy/$file" "\"$action\"" "$file supports $action"
done

qsw_assert_delimiter_balance "$SECTION" 'Mopidy mouse settings section delimiters'
qsw_assert_delimiter_balance "$ROOT/components/settings/sections/mopidy/SettingsMopidyStatusSection.qml" 'Mopidy status section delimiters'
qsw_assert_delimiter_balance "$SECTION" 'Mopidy mouse actions section delimiters'
qsw_assert_delimiter_balance "$GROUP" 'mouse action group delimiters'
qsw_assert_delimiter_balance "$APPLY" 'Mopidy mouse action profile apply delimiters'
qsw_assert_contains "$ROOT/components/mopidy/Mopidy.qml" 'Config.mopidyUnavailableMouseLeftAction' 'unavailable overlay uses configurable start actions'
qsw_assert_contains "$ROOT/components/mopidy/Mopidy.qml" 'action === "start_mopidy"' 'unavailable overlay can disable starting Mopidy'
qsw_assert_contains "$ROOT/js/mouse/MouseActions.js" 'button === 1' 'numeric Qt LeftButton enum dispatches the configured left action'
qsw_assert_contains "$ROOT/js/mouse/MouseActions.js" 'button === 4' 'numeric Qt MiddleButton enum dispatches the configured middle action'
qsw_assert_contains "$ROOT/js/mouse/MouseActions.js" 'button === 2' 'numeric Qt RightButton enum dispatches the configured right action'
qsw_assert_contains "$ROOT/components/mopidy/MopidyFileBrowser.qml" 'actionForButton(mouse.button,' 'Files dispatches the raw MouseArea button enum through the shared mapper'
printf 'Mopidy configurable mouse actions: settings, profiles and contextual dispatch: OK\n'
