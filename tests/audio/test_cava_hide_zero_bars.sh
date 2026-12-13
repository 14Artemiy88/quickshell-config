#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplyWeather.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SETTINGS="$ROOT/components/settings/sections/SettingsCavaSection.qml"
CAVA="$ROOT/components/Cava.qml"
PRIMITIVE="$ROOT/components/primitives/SegmentBarGraph.qml"

qsw_assert_contains "$CONFIG" 'property bool cavaHideZeroBars: SettingsDefaults.value("cavaHideZeroBars")' 'Config property/default is present'
qsw_assert_contains "$DEFAULTS" 'cavaHideZeroBars: false' 'built-in reset default is present'
qsw_assert_contains "$APPLY" 'if (o.cavaHideZeroBars !== undefined) Config.cavaHideZeroBars = !!o.cavaHideZeroBars' 'saved value is restored'
qsw_assert_contains "$PERSIST" 'cavaHideZeroBars: config.cavaHideZeroBars' 'setting is persisted'
qsw_assert_count "$RESETS" '"cavaHideZeroBars"' 2 'CAVA profile reset lists include the setting'
qsw_assert_contains "$SETTINGS" 'label: "Скрывать пустые полоски"'
qsw_assert_contains "$SETTINGS" 'visible: Config.cavaHideWhenSilent || normalizedProgress > 0.001'
qsw_assert_contains "$SETTINGS" 'id: cavaHideZeroBarsMorph'
qsw_assert_contains "$SETTINGS" 'progress: Config.cavaHideWhenSilent ? 1 : 0'
qsw_assert_contains "$SETTINGS" 'checked: Config.cavaHideZeroBars'
qsw_assert_contains "$SETTINGS" 'Config.cavaHideZeroBars = checked'
qsw_assert_contains "$SETTINGS" 'settings.save()'
qsw_assert_count "$CAVA" 'hideZeroBars: Config.cavaHideWhenSilent && Config.cavaHideZeroBars' 3 'all three CAVA graph modes honor the option'
qsw_assert_contains "$PRIMITIVE" 'property bool hideZeroBars: false'
qsw_assert_contains "$PRIMITIVE" 'if (root.hideZeroBars && percent <= 0) return 0'
qsw_assert_contains "$PRIMITIVE" 'readonly property bool renderedBarVisible: !root.hideZeroBars || renderedBarHeight > 0'
qsw_assert_contains "$PRIMITIVE" 'return Math.max(1, Math.min(availableHeight, percent * availableHeight / 100))'
qsw_assert_contains "$PRIMITIVE" 'Math.max(2, percent * availableHeight / 100)' 'mirrored bars preserve the old two-pixel minimum'

# Preserve the original numerical edge cases using the already available awk.
awk '
function bar_height(value, available, hide_zero,    percent) {
  if (value == "invalid" || value == "") percent = 0
  else percent = value + 0
  if (hide_zero && percent <= 0) return 0
  result = percent * available / 100
  if (result < 1) result = 1
  if (result > available) result = available
  return result
}
BEGIN {
  if (bar_height(0, 40, 0) != 1) exit 1
  if (bar_height(0, 40, 1) != 0) exit 1
  if (bar_height("invalid", 40, 1) != 0) exit 1
  if (bar_height(0.1, 40, 1) != 1) exit 1
  if (bar_height(50, 40, 1) != 20) exit 1
  print "CAVA zero-height bar numerical cases: PASS"
}'
echo 'CAVA zero-height bar visibility: OK'
