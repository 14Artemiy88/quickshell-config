#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTIONS="$ROOT/components/settings/sections"
PRIMITIVES="$ROOT/components/settings/primitives"
# Each MorphGeometry stays bound to the option that controls its child content,
# while the normalized progress remains available for the collapse animation.
while IFS='|' read -r filename ident enabled; do
  [[ -n "$filename" ]] || continue
  file="$SECTIONS/$filename"
  qsw_assert_ancestor_object_contains "$file" 'MorphGeometry' "id: $ident" "enabled: $enabled" "$filename:$ident is disabled by its controlling option"
  qsw_assert_ancestor_object_contains "$file" 'MorphGeometry' "id: $ident" 'progress:' "$filename:$ident retains collapse/expand progress"
done <<'ROWS'
SettingsVolumeSection.qml|volumeStreamTrackOffsetMorph|Config.volumeShowStreams
SettingsVolumeSection.qml|volumeStreamLabelFontMorph|Config.volumeShowStreams
SettingsColorsSection.qml|expandedThemeList|root.themesExpanded
SettingsColorsSection.qml|customThemeRenameMorph|root.editingColors && settings.isCustomTheme(settings.activeTheme) && !settings.currentThemeModified
SettingsColorsSection.qml|customThemeColorsMorph|root.editingColors
SettingsWeatherSection.qml|windDirectionRowsMorph|weatherSection.windDirectionSettingsExpanded
SettingsWeatherSection.qml|weatherComfortOptionsMorph|Config.weatherShowComfort
SettingsCavaSection.qml|cavaHideZeroBarsMorph|Config.cavaHideWhenSilent
SettingsCpuRamSection.qml|topAppsHeadersMorph|Config.topAppsShowHeaders
SettingsCpuRamSection.qml|topAppsBarGeometryMorph|Config.topAppsShowBars
SettingsCpuRamSection.qml|topAppsBarColorsMorph|Config.topAppsShowBars
SettingsCpuRamSection.qml|topAppsSystemRemainderMorph|Config.topAppsShowSystemRemainder
SettingsCalendarSection.qml|calendarPastDaysColorMorph|Config.calendarPastDaysColorEnabled
SettingsPlayerSection.qml|playerProgressOptionsMorph|Config.playerShowProgress
SettingsTimersSection.qml|timerRandomCustomColorsMorph|Config.timerRandomColorMode === "custom"
SettingsTimersSection.qml|timerFinishedImageOptionsMorph|Config.timerFinishedImageEnabled
SettingsTimersSection.qml|timerFinishedBackgroundColorMorph|!Config.timerFinishedBackgroundUsesTimerColor
ROWS
for item in 'SettingsInputField.qml|opacity: root.enabled ? 1 : 0.55' 'SettingsComboBox.qml|opacity: root.enabled ? 1 : 0.55' 'SettingsCheckBox.qml|opacity: root.enabled ? 1 : 0.55' 'SettingsLabel.qml|color: root.enabled ? Config.text : Config.textMuted' 'SettingsRow.qml|color: root.enabled ? root.labelColor : Config.textMuted'; do
  IFS='|' read -r filename token <<< "$item"; qsw_assert_contains "$PRIMITIVES/$filename" "$token" "$filename shared disabled appearance"
done
while IFS='|' read -r filename ident flag; do
  [[ -n "$filename" ]] || continue
  file="$SECTIONS/$filename"
  qsw_assert_ancestor_object_contains "$file" 'MorphGeometry' "id: $ident" "enabled: $flag" "$ident respects parent option"
  qsw_assert_ancestor_object_contains "$file" 'MorphGeometry' "id: $ident" 'normalizedProgress > 0.001' "$ident remains visible during exit animation"
done <<'ROWS'
SettingsVolumeSection.qml|volumeStreamTrackOffsetMorph|Config.volumeShowStreams
SettingsCpuRamSection.qml|topAppsBarColorsMorph|Config.topAppsShowBars
SettingsPlayerSection.qml|playerProgressOptionsMorph|Config.playerShowProgress
SettingsTimersSection.qml|timerFinishedImageOptionsMorph|Config.timerFinishedImageEnabled
ROWS
qsw_assert_contains "$ROOT/components/settings/groups/SettingsTextStyleEditor.qml" 'progress: root.hasOutlineSettings && root.currentOutlineValue("enabled") === true ? 1 : 0' 'shared text outline settings collapse with their enable option'
echo 'dependent settings and control consistency: OK (18 dependent groups, shared text outline primitive)'