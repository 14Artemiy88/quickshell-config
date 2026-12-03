#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PROFILES="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
WEATHER="$ROOT/components/settings/sections/SettingsWeatherSection.qml"
row_start='visible: host.currentPageId === "general" && host.currentPageSubTabIndex === 0 && host.profileController.canResetScope("all")'
qsw_assert_count "$PROFILES" "$row_start" 1 'Reset-all row visible only when scope is resettable'
qsw_assert_window_contains "$PROFILES" "$row_start" 1100 'actionAvailable: host.profileController.canResetScope("all")' 'Reset-all action availability belongs to its visible row'
for needle in \
  'label: "Положение Y"' \
  'label: "Смещение X"' \
  'value: Config.weatherComfortY + Config.weatherComfortOffsetY' \
  'Config.weatherComfortY = baseY' \
  'Config.weatherComfortOffsetY = n - baseY' \
  'minimum: -120; maximum: 200'; do
  qsw_assert_section_contains "$WEATHER" 'heading: "Температура комфорта"' 'heading: "Положение элементов"' "$needle" "Weather comfort Y control: $needle"
done
for forbidden in 'text: "Смещение X / Y"' 'id: weatherComfortOffsetYField'; do
  qsw_assert_section_not_contains "$WEATHER" 'heading: "Температура комфорта"' 'heading: "Положение элементов"' "$forbidden" "Obsolete comfort control: $forbidden"
done
printf 'Profiles reset-all visibility and single effective comfort-Y control: OK\n'
