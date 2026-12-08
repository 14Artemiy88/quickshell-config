#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
FIELD="$ROOT/components/settings/primitives/SettingsFontField.qml"
assert_direct() {
    local file="$1" key="$2"
    grep -Fq 'SettingsFontField {' "$file"
    grep -Fq "targetProperty: \"$key\"" "$file"
}
assert_shared_text_editor() {
    local file="$1" key="$2"
    grep -Fq 'SettingsTextStyleEditor {' "$file"
    grep -Fq "fontFamilyProperty: \"$key\"" "$file"
}

# Every editable font-family setting uses the shared primitive, including the
# settings UI font itself. Font-size settings are intentionally not included.
assert_direct "$ROOT/components/settings/sections/SettingsInterfaceSection.qml" font
assert_direct "$ROOT/components/settings/sections/SettingsInterfaceSection.qml" ledFont
assert_direct "$ROOT/components/settings/sections/SettingsWindowSection.qml" settingsFont
assert_shared_text_editor "$ROOT/components/settings/sections/SettingsPlayerSection.qml" playerFont
assert_shared_text_editor "$ROOT/components/settings/sections/SettingsPlayerSection.qml" playerTimeFont
assert_shared_text_editor "$ROOT/components/settings/sections/SettingsPlayerSection.qml" playerMetaFont
assert_shared_text_editor "$ROOT/components/settings/sections/SettingsTimersSection.qml" timerFinishedTitleFont
assert_shared_text_editor "$ROOT/components/settings/sections/SettingsLauncherSection.qml" launcherTitleFont
assert_shared_text_editor "$ROOT/components/settings/sections/SettingsLauncherSection.qml" launcherSearchFont
assert_shared_text_editor "$ROOT/components/settings/sections/SettingsLauncherSection.qml" launcherNavigationHintsFont
for key in topAppsCpuTitleFont topAppsCpuSubtitleFont topAppsRamTitleFont topAppsRamSubtitleFont topAppsProcessNameFont topAppsProcessValueFont; do
    assert_shared_text_editor "$ROOT/components/settings/sections/SettingsCpuRamSection.qml" "$key"
done
assert_shared_text_editor "$ROOT/components/settings/sections/mopidy/SettingsMopidyStatusSection.qml" mopidyStatusFont
for key in mopidyQueueDurationFont mopidyAlbumFont mopidyTrackFont mopidyArtistFont mopidyDurationFont; do
    assert_shared_text_editor "$ROOT/components/settings/sections/mopidy/SettingsMopidyTimeSection.qml" "$key"
done
assert_shared_text_editor "$ROOT/components/settings/sections/mopidy/SettingsMopidyIconsSection.qml" mopidyVolumePercentFont
for key in calendarTitleFont calendarWeekdayFont calendarDayFont; do
    grep -Fq "fontFamilyProperty: \"$key\"" "$ROOT/components/settings/sections/SettingsCalendarSection.qml"
done
assert_shared_text_editor "$ROOT/components/settings/sections/SettingsNetworkSection.qml" networkUploadTextFont
assert_shared_text_editor "$ROOT/components/settings/sections/SettingsNetworkSection.qml" networkDownloadTextFont

# Weather's one dynamic arrow keeps nine independently editable font variants
# while its Glyph and six visual settings are owned by one shared icon editor.
WEATHER_SECTION="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
ICON_VARIANT_ROW="$ROOT/components/settings/groups/SettingsIconVariantRow.qml"
grep -Fq 'SettingsIconStyleEditor {' "$WEATHER_SECTION"
grep -Fq 'iconVariants: weatherSection.windDirectionIconVariants' "$WEATHER_SECTION"
grep -Fq 'SettingsFontField {' "$ICON_VARIANT_ROW"
grep -Fq 'targetProperty: root.fontProperty' "$ICON_VARIANT_ROW"
grep -Fq 'readonly property string fontProperty: String(root.variant && root.variant.fontProperty || "")' "$ICON_VARIANT_ROW"
for key in Calm N NE E SE S SW W NW; do
    grep -Fq "fontProperty: \"weatherWind${key}Font\"" "$WEATHER_SECTION"
done

# Primitive always exposes a text field and a dedicated action that resets to
# the system font (empty family), committing through the same settings path.
grep -Fq 'SettingsInputField {' "$FIELD"
# The shared five-column text editor delegates its font column to this primitive.
grep -Fq 'SettingsFontField {' "$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
grep -Fq 'SettingsResetButton {' "$FIELD"
grep -Fq 'onClicked: root.commit("")' "$FIELD"
grep -Fq 'targetObject[root.targetProperty] = family' "$FIELD"

echo 'All editable font-family settings use SettingsFontField: OK'
