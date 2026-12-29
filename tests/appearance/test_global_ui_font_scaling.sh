#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"; DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"; PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"; RESETS="$ROOT/js/settings/SettingsResets.js"; GENERAL="$ROOT/components/settings/sections/SettingsInterfaceSection.qml"; SETTINGS_WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"; TOP_APPS="$ROOT/components/TopApps.qml"
for key in fontScale settingsFontScale; do
    qsw_assert_contains "$CONFIG" "property int $key: SettingsDefaults.value(\"$key\")" "$key reads centralized 100% default"
    qsw_assert_contains "$DEFAULTS" "$key: 100" "$key is included in profile defaults"
    qsw_assert_contains "$PERSISTENCE" "$key: config.$key" "$key is persisted in profiles"
done
qsw_assert_section_contains "$CONFIG" 'function uiFontSize(baseSize)' 'function settingsUiSize(baseSize)' 'fontScale' 'Module font helper reads fontScale'
qsw_assert_section_contains "$CONFIG" 'function uiFontSize(baseSize)' 'function settingsUiSize(baseSize)' 'Math.max(75, Math.min(150, scale))' 'Module font scale is clamped'
qsw_assert_section_contains "$CONFIG" 'function uiFontSize(baseSize)' 'function settingsUiSize(baseSize)' 'scale / 100' 'Module helper applies percentage scale'
qsw_assert_section_contains "$CONFIG" 'function settingsUiSize(baseSize)' 'function moduleUiScale()' 'settingsFontScale' 'Settings font helper reads independent scale'
qsw_assert_section_contains "$CONFIG" 'function settingsUiSize(baseSize)' 'function moduleUiScale()' 'Math.max(75, Math.min(150, scale))' 'Settings font scale is clamped'
qsw_assert_section_contains "$CONFIG" 'function settingsUiSize(baseSize)' 'function moduleUiScale()' 'scale / 100' 'Settings helper applies percentage scale'
qsw_assert_contains "$RESETS" '"fontScale"' 'General reset includes module font scale'
qsw_assert_contains "$RESETS" '"settingsFontScale"' 'Settings reset includes settings font scale'
qsw_assert_contains "$GENERAL" 'targetProperty: "fontScale"' 'Module font scale is editable in Interface settings'
qsw_assert_contains "$SETTINGS_WINDOW" 'targetProperty: "settingsFontScale"' 'Settings font scale is editable in Settings window'
qsw_assert_contains "$TOP_APPS" 'readonly property int processNameFontSize: Config.uiFontSize(Config.topAppsProcessNameFontSize)' 'TopApps process name uses shared global helper'
qsw_assert_contains "$TOP_APPS" 'readonly property int processValueFontSize: Config.uiFontSize(Config.topAppsProcessValueFontSize)' 'TopApps process value uses shared global helper'
qsw_assert_contains "$ROOT/components/bar/SystemTrayMenu.qml" 'Config.uiFontSize(' 'System Tray menu font follows the global module font scale'
qsw_assert_count "$ROOT/components/Player.qml" 'fontPixelSize: Config.uiFontSize(' 4 'OutlinedText Player callers pass globally scaled font sizes'
qsw_assert_contains "$ROOT/components/CalendarWidget.qml" 'property real noteIconPixelSize: Math.max(6, Config.uiFontSize(Config.calendarNoteMarkerIconSize))' 'Calendar note marker icon uses global font scale'
qsw_assert_contains "$ROOT/components/NetworkStat.qml" 'readonly property int networkUploadIconPixelSize: Math.round(Config.uiFontSize(Config.networkUploadIconSize)' 'Network Upload icon uses global font scale'
qsw_assert_contains "$ROOT/components/NetworkStat.qml" 'readonly property int networkDownloadIconPixelSize: Math.round(Config.uiFontSize(Config.networkDownloadIconSize)' 'Network Download icon uses global font scale'
qsw_assert_contains "$ROOT/components/osd/SystemOsd.qml" 'readonly property int volumeOsdIconPixelSize: Config.uiFontSize(' 'Volume OSD icon size uses global font scale'
qsw_assert_contains "$ROOT/components/osd/SystemOsd.qml" 'readonly property int playerOsdFallbackIconPixelSize: Config.uiFontSize(' 'Player OSD fallback icon size uses global font scale'
qsw_assert_contains "$ROOT/components/osd/SystemOsd.qml" '? root.volumeOsdIconPixelSize' 'Volume OSD presentation branch uses the scaled helper'
qsw_assert_contains "$ROOT/components/osd/SystemOsd.qml" 'root.presentationMode === "media" ? root.playerOsdFallbackIconPixelSize' 'Player OSD presentation branch uses the scaled helper'

qsw_assert_contains "$ROOT/components/NetworkStatRow.qml" 'readonly property int rowPixelSize: Math.round(Config.uiFontSize(root.rowFontSize)' 'complete Network row typography uses global scale'

mapfile -d '' -t qml_files < <(find "$ROOT/components" -type f -name '*.qml' -print0)
qml_files+=("$ROOT/shell.qml")
font_count=0
for file in "${qml_files[@]}"; do
    rel="${file#"$ROOT/"}"
    count="$(awk -v rel="$rel" '
      function trim(value) { sub(/^[[:space:]]+/, "", value); sub(/[[:space:]]+$/, "", value); return value }
      {
        if (weather_pending) {
          weather_scaled += gsub(/Config\.uiFontSize\(/, "Config.uiFontSize(")
          if (index($0, "elide:")) {
            if (weather_scaled < 2) { printf "%s:%d: WeatherForecastItem hourly/daily branches lost font scaling\n", rel, FNR > "/dev/stderr"; bad=1 }
            weather_pending=0
          }
        }
        if (match($0, /font\.pixelSize[[:space:]]*:/)) {
          total++
          expr=substr($0, RSTART + RLENGTH)
          sub(/[;}].*$/, "", expr)
          expr=trim(expr)
          if (index(expr, "Config.uiFontSize(") || index(expr, "Config.settingsUiSize(")) next
          # Media choice is a valid multiline expression;
          # each branch delegates to a separately scaled helper asserted below.
          if (rel == "components/osd/SystemOsd.qml" && expr == "root.presentationMode === \"volume\"") next
          if (index(expr, "root.volumeOsdIconPixelSize") || index(expr, "root.playerOsdFallbackIconPixelSize")) next
          if (expr == "Math.min(root.effectiveMenuFontSize, Math.max(8, menuCheckIndicator.width))" || expr == "root.iconPixelSize" || expr == "root.valuePixelSize" || expr == "root.rowPixelSize" || expr == "root.effectiveProcessNameFontSize" || expr == "root.effectiveProcessValueFontSize" || expr == "root.effectiveTimeFontSize" || expr == "root.effectiveDateFontSize" || expr == "root.effectiveWeekdayFontSize" || expr == "root.effectiveDisplayFontSize" || expr == "root.effectiveStreamLabelFontSize" || expr == "root.effectiveMenuFontSize" || expr == "root.fontPixelSize" || expr == "noteMarker.noteIconPixelSize" || expr == "root.networkUploadIconPixelSize" || expr == "root.networkDownloadIconPixelSize" || expr == "root.volumeOsdIconPixelSize" || expr == "root.playerOsdFallbackIconPixelSize" || expr == "root.headerTitleFontSize" || expr == "root.headerSubtitleFontSize" || expr == "measuredTimerItem.displaySize" || expr == "timerDisplay.displaySize") next
          if (expr == "root.hourly" && rel == "components/WeatherForecastItem.qml") { weather_pending=1; weather_scaled=0; next }
          printf "%s:%d: unscaled font.pixelSize expression: %s\n", rel, FNR, expr > "/dev/stderr"
          bad=1
        }
      }
      END {
        if (weather_pending && weather_scaled < 2) { printf "%s: WeatherForecastItem hourly/daily branches did not both use Config.uiFontSize()\n", rel > "/dev/stderr"; bad=1 }
        if (bad) exit 1
        print total+0
      }
    ' "$file")" || { echo "Global font scaling audit failed in $rel" >&2; exit 1; }
    font_count=$((font_count + count))
done
(( font_count > 600 )) || { echo "Expected broad font coverage, found $font_count font.pixelSize declarations" >&2; exit 1; }
qsw_assert_contains "$ROOT/components/NetworkStatRow.qml" 'readonly property int rowPixelSize: Math.round(Config.uiFontSize(root.rowFontSize)' 'NetworkStatRow uses one globally scaled text size for the direction row'
for prop in effectiveTimeFontSize effectiveDateFontSize effectiveWeekdayFontSize; do
    qsw_assert_contains "$ROOT/components/TimeWidget.qml" "readonly property int $prop: Math.max(1, Math.round(" "$prop uses shared font helper"
    qsw_assert_contains "$ROOT/components/TimeWidget.qml" 'Config.uiFontSize(' "$prop source uses global font scale helper"
done
qsw_assert_contains "$ROOT/components/TopApps.qml" 'readonly property int processNameFontSize: Config.uiFontSize(' 'TopApps process name uses shared font helper'
qsw_assert_contains "$ROOT/components/TopApps.qml" 'readonly property int processValueFontSize: Config.uiFontSize(' 'TopApps process value uses shared font helper'
qsw_assert_contains "$ROOT/components/Volumes.qml" 'Config.uiFontSize(Config.volumeStreamLabelFontSize)' 'Volume stream label applies shared font scale'
printf 'PASS: global font scaling covers %s QML pixel-size declarations; settings/module scales and profile reset/persistence are wired.\n' "$font_count"
