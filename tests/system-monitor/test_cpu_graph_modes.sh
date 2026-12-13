#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
fail() { echo "CPU graph modes: FAIL: $*" >&2; exit 1; }

qsw_assert_contains "$ROOT/Config.qml" 'property string cpuGraphMode: SettingsDefaults.value("cpuGraphMode")' 'missing default Config property'
qsw_assert_contains "$ROOT/js/settings/SettingsDefaults.js" 'cpuGraphMode: "both"' 'missing default value'
qsw_assert_contains "$ROOT/js/settings/SettingsPersistence.js" 'cpuGraphMode: config.cpuGraphMode' 'mode not persisted'
qsw_assert_contains "$ROOT/js/settings/SettingsApplySystemVisual.js" 'Config.cpuGraphMode = ["both", "top", "bottom"].indexOf(cgm) >= 0 ? cgm : "both"' 'mode not loaded/validated'
qsw_assert_contains "$ROOT/js/settings/SettingsResets.js" '"cpuGraphSegmentSlotWidth", "cpuGraphBarWidth", "cpuGraphAnimationFps", "cpuGraphMode"' 'module reset missing mode'
for mode in both top bottom; do
    qsw_assert_contains "$ROOT/components/CpuGraph.qml" "Config.cpuGraphMode === \"$mode\"" "$mode mode renderer missing"
done
qsw_assert_contains "$ROOT/components/settings/sections/SettingsCpuRamSection.qml" 'Режим графика CPU' 'settings UI missing'
UI="$ROOT/components/settings/sections/SettingsCpuRamSection.qml"
for label in 'Обе половины' 'Только верхние' 'Только нижние'; do
    qsw_assert_contains "$UI" "$label" "missing UI label: $label"
done
qsw_assert_contains "$ROOT/js/settings/SettingsPersistence.js" 'cpuGraphMode: config.cpuGraphMode' 'mode persistence wiring exists'
qsw_assert_count "$ROOT/js/settings/SettingsResets.js" 'cpuGraphMode' 2 'mode reset wiring count'
echo 'CPU graph modes: OK'
