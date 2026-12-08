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
SECTION="$ROOT/components/settings/sections/SettingsPlayerSection.qml"
PLAYER="$ROOT/components/Player.qml"

roles=(playerSilence playerTime playerMeta)

# The three remaining Player text roles use the same complete five-field editor.
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "playerFont"' 'silence role uses the existing playerFont key'
qsw_assert_contains "$SECTION" 'useExplicitFontFamilyValue: true' 'silence font field receives a reactive direct binding'
qsw_assert_contains "$SECTION" 'explicitFontFamilyValue: Config.playerFont' 'silence font field follows Config changes after Reset'
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "playerFont"' 'silence font remains bound to the Config-backed property'
qsw_assert_contains "$ROOT/components/settings/primitives/SettingsFontField.qml" 'if (next !== root.lastCommittedValue)' 'focus without editing cannot recommit a stale font value'
qsw_assert_contains "$ROOT/components/settings/primitives/SettingsFontField.qml" 'onValueChanged:' 'external profile/reset values resynchronize the font field'
qsw_assert_not_contains "$ROOT/components/settings/groups/SettingsTextStyleEditor.qml" 'SettingsResetButton {' 'Player text rows use the shared page-level Reset only'
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "playerTimeFont"' 'time role uses the existing playerTimeFont key'
qsw_assert_contains "$SECTION" 'fontFamilyProperty: "playerMetaFont"' 'metadata role uses the existing playerMetaFont key'
for role in playerSilence playerTime playerMeta; do
    case "$role" in
        playerSilence) font=playerFont; size=playerSilenceFontSize ;;
        playerTime) font=playerTimeFont; size=playerTimeFontSize ;;
        playerMeta) font=playerMetaFont; size=playerMetaFontSize ;;
    esac
    qsw_assert_contains "$SECTION" "fontFamilyProperty: \"$font\"" "$role exposes Font"
    qsw_assert_contains "$SECTION" "fontSizeProperty: \"$size\"" "$role exposes Size"
    qsw_assert_contains "$SECTION" "colorProperty: \"${role}Color\"" "$role exposes Color"
    qsw_assert_contains "$SECTION" "offsetXProperty: \"${role}X\"" "$role exposes X"
    qsw_assert_contains "$SECTION" "offsetYProperty: \"${role}Y\"" "$role exposes Y"
    for suffix in Color X Y; do
        key="${role}${suffix}"
        if [[ "$suffix" == "Color" ]]; then
            qsw_assert_contains "$CONFIG" "property string $key:" "$key has a Config property"
        else
            qsw_assert_contains "$CONFIG" "property int $key:" "$key has a Config property"
        fi
        qsw_assert_contains "$DEFAULTS" "$key:" "$key is part of new profile defaults"
        qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted"
        qsw_assert_contains "$APPLY" "\"$key\"" "$key is restored and normalized"
        qsw_assert_contains "$SCHEMA" "playerTextRoles = [\"playerSilence\", \"playerTime\", \"playerMeta\"]" "$key belongs to legacy-profile normalization"
        qsw_assert_contains "$RESETS" "\"$key\"" "$key is restored by module Reset"
        qsw_assert_contains "$SCOPES" "\"${role/ player/}\"" "$role participates in the Player dirty scope"
    done
done

qsw_assert_contains "$SECTION" 'import "../groups"' 'Player settings import shared text groups'
qsw_assert_count "$SECTION" 'SettingsTextStyleEditor {' 3 'silence, playback time, and metadata each have a shared editor'
qsw_assert_count "$SECTION" 'showColumnHeaders: true' 3 'each independent Player text table has one header row'
qsw_assert_contains "$SECTION" 'heading: "Текст без воспроизведения"' 'silence role has a semantic text group'
qsw_assert_contains "$SECTION" 'heading: "Оставшееся время"' 'time role has a semantic remaining-time group'
qsw_assert_contains "$SECTION" 'heading: "Текст метаданных"' 'metadata role has a semantic text group'
qsw_assert_not_contains "$SECTION" 'targetProperty: "playerFont"' 'legacy direct Player font row is removed'
qsw_assert_not_contains "$SECTION" 'targetProperty: "playerTimeFont"' 'legacy direct Player time font row is removed'
qsw_assert_not_contains "$SECTION" 'targetProperty: "playerMetaFont"' 'legacy direct Player metadata font row is removed'
qsw_assert_contains "$SECTION" 'targetProperty: "playerMetadataXPadding"' 'container X padding remains a separate geometry setting'
qsw_assert_contains "$SECTION" 'targetProperty: "playerMetadataY"' 'container Y position remains a separate geometry setting'
qsw_assert_not_contains "$SECTION" 'playerTimeRightPadding' 'redundant right padding control is removed in favor of X'
qsw_assert_not_contains "$CONFIG" 'playerTimeRightPadding' 'obsolete right padding is no longer an active Config setting'
qsw_assert_not_contains "$DEFAULTS" 'playerTimeRightPadding' 'new profile defaults no longer create right padding'
qsw_assert_not_contains "$PERSIST" 'playerTimeRightPadding' 'new snapshots no longer persist right padding'
qsw_assert_not_contains "$RESETS" 'playerTimeRightPadding' 'Player Reset no longer exposes the obsolete key'
qsw_assert_contains "$SCHEMA" 'delete p.playerTimeRightPadding' 'legacy profile values are migrated and removed'
qsw_assert_contains "$APPLY" 'legacyPlayerTimeX - legacyPlayerTimePadding' 'legacy root snapshots fold padding into X'
qsw_assert_contains "$ROOT/js/settings/SettingsProfiles.js" 'migrateLegacyPlayerTimeRightPadding' 'sparse profile and override layers are migrated before merging'
qsw_assert_contains "$SECTION" 'label: "Внутренний отступ контейнера по X"' 'metadata container padding label is unambiguous'
qsw_assert_contains "$SECTION" 'label: "Положение контейнера по Y"' 'metadata container position label is unambiguous'
qsw_assert_contains "$SECTION" 'playerSilenceLongFontSize' 'adaptive silence long-text size remains separate'
qsw_assert_contains "$SECTION" 'playerMetaSecondaryFontSize' 'secondary metadata size remains separate'
qsw_assert_contains "$SECTION" 'playerMetaLineSpacing' 'metadata line spacing remains separate'
qsw_assert_contains "$SECTION" 'playerBoldArtist' 'artist weight remains separate'
qsw_assert_contains "$SECTION" 'playerTextOutlineEnabled' 'metadata outline remains separate'

# Runtime: the text positions/colors are consumed by the corresponding Player primitives.
qsw_assert_contains "$PLAYER" 'anchors.horizontalCenterOffset: root.effectivePlayerSilenceX' 'silence text X is applied to its anchor'
qsw_assert_contains "$PLAYER" 'anchors.verticalCenterOffset: root.effectivePlayerSilenceY' 'silence text Y is applied to its anchor'
qsw_assert_contains "$PLAYER" 'Config.playerSilenceColor' 'silence color is applied at runtime'
qsw_assert_contains "$PLAYER" 'root.effectivePlayerMetaX' 'metadata X moves the morph geometry'
qsw_assert_contains "$PLAYER" 'root.effectivePlayerMetaY' 'metadata Y moves the morph geometry'
qsw_assert_contains "$PLAYER" 'Config.playerMetaColor' 'metadata color is applied to all metadata rows'
qsw_assert_contains "$PLAYER" 'root.effectivePlayerTimeX' 'time text X is applied through Translate'
qsw_assert_contains "$PLAYER" 'Config.playerTimeColor' 'time text color is applied at runtime'
qsw_assert_contains "$PLAYER" 'root.effectivePlayerTimeY' 'existing time text Y remains active'
qsw_assert_contains "$PLAYER" 'width: parent.width' 'remaining-time text uses the full available width'
qsw_assert_contains "$PLAYER" 'root.effectivePlayerTimeX' 'remaining-time horizontal position is controlled by X'

for file in "$SECTION" "$PLAYER"; do
    qsw_assert_delimiter_balance "$file" 'Player text migration delimiter balance'
done

echo 'Player five-field text styles and runtime bindings: OK'
