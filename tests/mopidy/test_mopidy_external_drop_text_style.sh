#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SECTION="$ROOT/components/settings/sections/mopidy/SettingsMopidyStatusSection.qml"
PLAYER="$ROOT/components/mopidy/Mopidy.qml"

for role in mopidyDropAdd mopidyDropReplace; do
    caption="${role}Text"
    qsw_assert_contains "$CONFIG" "property string ${caption}: SettingsDefaults.value(\"${caption}\")" "Config property ${caption}"
    qsw_assert_contains "$DEFAULTS" "${caption}:" "default for ${caption}"
    qsw_assert_contains "$PERSIST" "${caption}: config.${caption}" "profile snapshot for ${caption}"
    qsw_assert_contains "$APPLY" "o.${caption} !== undefined" "profile apply for ${caption}"
    qsw_assert_contains "$RESETS" "\"${caption}\"" "Mopidy reset for ${caption}"
    qsw_assert_contains "$SCOPES" "${role}" "Mopidy status subtab ownership for ${role}"
    for suffix in Font FontSize Color X Y; do
        key="${role}${suffix}"
        qsw_assert_contains "$CONFIG" "property " "Config property declaration for ${key}"
        qsw_assert_contains "$CONFIG" "$key" "Config key ${key}"
        qsw_assert_contains "$DEFAULTS" "${key}:" "default for ${key}"
        qsw_assert_contains "$PERSIST" "${key}: config.${key}" "profile snapshot for ${key}"
        qsw_assert_contains "$RESETS" "\"${key}\"" "Mopidy reset for ${key}"
    done
    qsw_assert_contains "$SECTION" "fontFamilyProperty: \"${role}Font\"" "shared text editor for ${role}"
    qsw_assert_contains "$SECTION" "colorProperty: \"${role}Color\"" "color editor for ${role}"
    qsw_assert_contains "$PLAYER" "text: Config.${caption}" "runtime caption for ${caption}"
done

qsw_assert_contains "$SECTION" 'SettingsTextGroup {' 'standard Mopidy text group hosts the drop caption settings'
qsw_assert_contains "$SECTION" 'SettingsTextField {' 'editable Add/Replace text values use the standard text input primitive'
qsw_assert_contains "$SECTION" 'SettingsTextStyleEditor {' 'Add/Replace typography uses the shared text-style primitive'
qsw_assert_contains "$SECTION" 'searchPrefix: "mopidy-drop-add-text"' 'Add text exposes a settings search identity'
qsw_assert_contains "$SECTION" 'searchPrefix: "mopidy-drop-replace-text"' 'Replace text exposes a settings search identity'
qsw_assert_contains "$APPLY" 'mopidyTextStyleRoles = ["mopidyAlbum", "mopidyTrack", "mopidyArtist", "mopidyDuration", "mopidyStatus", "mopidyVolumePercent", "mopidyDropAdd", "mopidyDropReplace"]' 'drop captions share profile color/offset normalization'
qsw_assert_contains "$SCHEMA" 'mopidyTextStyleRoles = ["mopidyAlbum", "mopidyTrack", "mopidyArtist", "mopidyDuration", "mopidyStatus", "mopidyVolumePercent", "mopidyDropAdd", "mopidyDropReplace"]' 'drop captions share profile schema normalization'
qsw_assert_contains "$PLAYER" 'color: String(Config.mopidyDropAddColor || "").trim().length > 0 ? Config.mopidyDropAddColor : Config.text' 'Add text uses a stable configured color'
qsw_assert_contains "$PLAYER" 'color: String(Config.mopidyDropReplaceColor || "").trim().length > 0 ? Config.mopidyDropReplaceColor : Config.text' 'Replace text uses a stable configured color'
qsw_assert_section_not_contains "$PLAYER" 'text: Config.mopidyDropAddText' 'horizontalAlignment: Text.AlignHCenter' 'color: root.externalDropTarget' 'Add target text color is independent of active target'
qsw_assert_section_not_contains "$PLAYER" 'text: Config.mopidyDropReplaceText' 'horizontalAlignment: Text.AlignHCenter' 'color: root.externalDropTarget' 'Replace target text color is independent of active target' 
qsw_assert_delimiter_balance "$SECTION" 'Mopidy drop text settings QML delimiter balance'
printf 'Mopidy external-drop captions, text style, persistence, and stable hover colors: OK\n'
