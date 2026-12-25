#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
TIME="$ROOT/components/settings/sections/mopidy/SettingsMopidyTimeSection.qml"
STATUS="$ROOT/components/settings/sections/mopidy/SettingsMopidyStatusSection.qml"
ICONS="$ROOT/components/settings/sections/mopidy/SettingsMopidyIconsSection.qml"

roles=(mopidyAlbum mopidyTrack mopidyArtist mopidyDuration mopidyQueueDuration mopidyStatus mopidyVolumePercent mopidyDropAdd mopidyDropReplace)
for role in "${roles[@]}"; do
    file="$TIME"
    case "$role" in
        mopidyStatus|mopidyDropAdd|mopidyDropReplace) file="$STATUS" ;;
        mopidyVolumePercent) file="$ICONS" ;;
    esac
    # Every exposed role has the shared five-column editor.
    qsw_assert_contains "$file" "fontFamilyProperty: \"${role}Font\"" "${role} font column"
    qsw_assert_contains "$file" "fontSizeProperty: \"${role}FontSize\"" "${role} size column"
    qsw_assert_contains "$file" "colorProperty: \"${role}Color\"" "${role} color column"
    qsw_assert_contains "$file" "offsetXProperty: \"${role}X\"" "${role} X column"
    qsw_assert_contains "$file" "offsetYProperty: \"${role}Y\"" "${role} Y column"
    for suffix in Font FontSize Color X Y; do
        key="${role}${suffix}"
        qsw_assert_contains "$CONFIG" "$key" "Config property ${key}"
        qsw_assert_contains "$DEFAULTS" "${key}:" "default ${key}"
        qsw_assert_contains "$PERSIST" "${key}: config.${key}" "profile snapshot ${key}"
        qsw_assert_contains "$RESETS" "\"${key}\"" "Mopidy Reset ${key}"
    done
    qsw_assert_contains "$SCOPES" "\"${role}\"" "dirty scope prefix ${role}"
done

# Existing queue-duration settings already used the five-field contract; keep
# their custom alignment behavior and wide coordinate range intact.
qsw_assert_contains "$TIME" 'offsetXMinimum: -2000' 'queue duration retains its horizontal range'
qsw_assert_contains "$TIME" 'offsetYMinimum: -20' 'queue duration retains its vertical range'
qsw_assert_contains "$TIME" 'mopidyQueueDurationAlignment' 'queue duration alignment remains separate'
qsw_assert_contains "$TIME" 'settingsSearchSubTabIndex: 1' 'queue/library style remains on the Time tab'
qsw_assert_contains "$STATUS" '"mopidyStatusColor", "mopidyStatusX", "mopidyStatusY"' 'status dirty keys include color and offsets'
qsw_assert_contains "$STATUS" 'mopidyStatusLongFontSize' 'adaptive long-text size remains separate'
qsw_assert_contains "$STATUS" 'mopidyStatusWidth' 'status width remains separate'
qsw_assert_contains "$STATUS" 'heading: "Подписи перетаскивания файлов"' 'drop captions have their own standard text settings group'
qsw_assert_contains "$STATUS" 'text: Config.mopidyDropAddText' 'add target caption is editable'
qsw_assert_contains "$STATUS" 'text: Config.mopidyDropReplaceText' 'replace target caption is editable'
qsw_assert_contains "$STATUS" 'fontFamilyProperty: "mopidyDropAddFont"' 'add caption has shared text-style controls'
qsw_assert_contains "$STATUS" 'fontFamilyProperty: "mopidyDropReplaceFont"' 'replace caption has shared text-style controls'
qsw_assert_contains "$TIME" 'mopidyArtistBold' 'artist weight remains separate'
qsw_assert_contains "$TIME" 'mopidyArtistItalic' 'artist italic remains separate'
qsw_assert_contains "$TIME" 'mopidyTrackArtistGap' 'track/artist gap remains separate'
qsw_assert_contains "$TIME" 'mopidyTrackRowHeight' 'row geometry remains separate'
qsw_assert_contains "$ICONS" 'mopidyVolumePercent' 'volume percentage style is independent of duration'
qsw_assert_contains "$APPLY" 'mopidyTextStyleRoles = ["mopidyAlbum", "mopidyTrack", "mopidyArtist", "mopidyDuration", "mopidyStatus", "mopidyVolumePercent", "mopidyDropAdd", "mopidyDropReplace"]' 'all role colors and offsets are normalized'
qsw_assert_contains "$SCHEMA" 'mopidyVolumePercentFont = "Ubuntu Mono Nerd Font"' 'legacy full profiles migrate the new volume font'
qsw_assert_contains "$SCHEMA" 'mopidyTextStyleRoles = ["mopidyAlbum", "mopidyTrack", "mopidyArtist", "mopidyDuration", "mopidyStatus", "mopidyVolumePercent", "mopidyDropAdd", "mopidyDropReplace"]' 'all role profile coordinates are normalized'

# Runtime consumers: each semantic text role is wired to its own style and offsets.
qsw_assert_contains "$ROOT/components/mopidy/MopidyAlbumHeader.qml" 'Config.mopidyAlbumX' 'album header X runtime binding'
qsw_assert_contains "$ROOT/components/mopidy/MopidyAlbumHeader.qml" 'Config.mopidyAlbumY' 'album header Y runtime binding'
qsw_assert_contains "$ROOT/components/mopidy/MopidyFileBrowser.qml" 'Config.mopidyAlbumColor' 'browse folder color runtime binding'
qsw_assert_contains "$ROOT/components/mopidy/MopidyFileBrowser.qml" 'Config.mopidyTrackColor' 'browse track color runtime binding'
for file in components/mopidy/MopidyQueueTrackRow.qml components/mopidy/MopidyLibraryView.qml components/mopidy/MopidyPlaylistContents.qml components/mopidy/MopidyFileBrowser.qml; do
    qsw_assert_contains "$ROOT/$file" 'Config.mopidyTrackX' "track X consumer in $file"
    qsw_assert_contains "$ROOT/$file" 'Config.mopidyTrackY' "track Y consumer in $file"
done
for file in components/mopidy/MopidyQueueTrackRow.qml components/mopidy/MopidyLibraryView.qml; do
    qsw_assert_contains "$ROOT/$file" 'Config.mopidyArtistColor' "artist color consumer in $file"
    qsw_assert_contains "$ROOT/$file" 'Config.mopidyArtistX' "artist X consumer in $file"
    qsw_assert_contains "$ROOT/$file" 'Config.mopidyArtistY' "artist Y consumer in $file"
done
for file in components/mopidy/MopidyQueueTrackRow.qml components/mopidy/MopidyLibraryView.qml components/mopidy/MopidyPlaylistContents.qml components/mopidy/MopidyAlbumHeader.qml; do
    qsw_assert_contains "$ROOT/$file" 'Config.mopidyDurationColor' "duration color consumer in $file"
    qsw_assert_contains "$ROOT/$file" 'Config.mopidyDurationX' "duration X consumer in $file"
    qsw_assert_contains "$ROOT/$file" 'Config.mopidyDurationY' "duration Y consumer in $file"
done
qsw_assert_contains "$ROOT/components/mopidy/Mopidy.qml" 'anchors.horizontalCenterOffset: Config.mopidyStatusX' 'status X runtime binding'
qsw_assert_contains "$ROOT/components/mopidy/Mopidy.qml" 'anchors.verticalCenterOffset: Config.mopidyStatusY' 'status Y runtime binding'
for key in mopidyDropAddText mopidyDropAddFont mopidyDropAddFontSize mopidyDropAddColor mopidyDropAddX mopidyDropAddY mopidyDropReplaceText mopidyDropReplaceFont mopidyDropReplaceFontSize mopidyDropReplaceColor mopidyDropReplaceX mopidyDropReplaceY; do
    qsw_assert_contains "$ROOT/components/mopidy/Mopidy.qml" "Config.$key" "external drop caption runtime binding: $key"
done
qsw_assert_contains "$ROOT/components/mopidy/Mopidy.qml" 'color: String(Config.mopidyDropAddColor || "").trim().length > 0 ? Config.mopidyDropAddColor : Config.text' 'add target text keeps configured color while active'
qsw_assert_contains "$ROOT/components/mopidy/Mopidy.qml" 'color: String(Config.mopidyDropReplaceColor || "").trim().length > 0 ? Config.mopidyDropReplaceColor : Config.text' 'replace target text keeps configured color while active'
qsw_assert_section_not_contains "$ROOT/components/mopidy/Mopidy.qml" 'text: Config.mopidyDropAddText' 'horizontalAlignment: Text.AlignHCenter' 'color: root.externalDropTarget' 'add target text color does not follow drag hover'
qsw_assert_section_not_contains "$ROOT/components/mopidy/Mopidy.qml" 'text: Config.mopidyDropReplaceText' 'horizontalAlignment: Text.AlignHCenter' 'color: root.externalDropTarget' 'replace target text color does not follow drag hover' 
qsw_assert_contains "$ROOT/components/mopidy/MopidyTopPanel.qml" 'Config.mopidyQueueDurationY' 'queue duration Y runtime binding'
qsw_assert_contains "$ROOT/components/mopidy/MopidyTopPanel.qml" 'Config.mopidyVolumePercentY' 'volume percent Y runtime binding'
qsw_assert_not_contains "$ROOT/components/mopidy/MopidyTopPanel.qml" 'font.family: Config.mopidyDurationFont' 'volume percent no longer borrows duration style'

for file in "$TIME" "$STATUS" "$ICONS" "$ROOT/components/mopidy/MopidyTopPanel.qml" "$ROOT/components/mopidy/MopidyQueueTrackRow.qml" "$ROOT/components/mopidy/MopidyLibraryView.qml" "$ROOT/components/mopidy/MopidyPlaylistContents.qml" "$ROOT/components/mopidy/MopidyFileBrowser.qml" "$ROOT/components/mopidy/MopidyAlbumHeader.qml"; do
    qsw_assert_delimiter_balance "$file" "Mopidy text migration delimiter balance"
done

echo 'Mopidy five-field text styles and runtime bindings: OK'
