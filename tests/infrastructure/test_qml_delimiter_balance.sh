#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

files=(
  Config.qml
  components/NetworkStat.qml
  components/NetworkStatRow.qml
  js/networks/NetworkStatIconLayout.js
  components/TopApps.qml
  components/TimeWidget.qml
  components/Player.qml
  components/TopApps.qml
  components/TimerWidget.qml
  components/WeatherNow.qml
  shell.qml
  components/primitives/OutlinedText.qml
  components/primitives/StyledText.qml
  components/Cava.qml
  components/settings/groups/SettingsTextStyleEditor.qml
  components/settings/groups/SettingsIconStyleEditor.qml
  components/settings/sections/SettingsVolumeSection.qml
  components/settings/sections/SettingsCalendarSection.qml
  components/settings/sections/SettingsCpuRamSection.qml
  components/settings/sections/SettingsNetworkSection.qml
  components/settings/sections/SettingsTimersSection.qml
  components/settings/sections/SettingsTimerScheduleSection.qml
  components/settings/sections/mopidy/SettingsMopidyIconsSection.qml
  components/settings/sections/SettingsTimeSection.qml
  tests/qml/settings/shared_text_outline_rendering.qml
  tests/qml/settings/icon_style_editor.qml
)
for relative in "${files[@]}"; do
  qsw_assert_delimiter_balance "$ROOT/$relative" "QML delimiter balance: $relative"
done
printf 'QML delimiter balance for all checked QML components: OK\n'
