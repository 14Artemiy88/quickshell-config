#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
fail() { printf 'CPU/RAM direction: FAIL: %s\n' "$*" >&2; exit 1; }

for f in Config.qml js/settings/SettingsDefaults.js js/settings/SettingsPersistence.js js/settings/SettingsApplySystemVisual.js js/settings/SettingsResets.js components/MetricBar.qml components/primitives/ProgressTrack.qml components/CpuWidget.qml components/settings/sections/SettingsCpuRamSection.qml; do
    [[ -f "$ROOT/$f" ]] || fail "missing $f"
done
qsw_assert_contains "$ROOT/Config.qml" 'property string cpuBarDirection: SettingsDefaults.value("cpuBarDirection")' 'missing Config default'
qsw_assert_contains "$ROOT/js/settings/SettingsDefaults.js" 'cpuBarDirection: "leftToRight"' 'missing settings default'
qsw_assert_contains "$ROOT/js/settings/SettingsPersistence.js" 'cpuBarDirection: config.cpuBarDirection' 'direction not persisted'
qsw_assert_contains "$ROOT/js/settings/SettingsApplySystemVisual.js" 'Config.cpuBarDirection = ["leftToRight", "rightToLeft", "topToBottom", "bottomToTop"].indexOf(cbd) >= 0 ? cbd : "leftToRight"' 'direction not loaded/validated'
qsw_assert_contains "$ROOT/js/settings/SettingsResets.js" '"cpuBarDirection"' 'direction not in resets/profile application'
qsw_assert_contains "$ROOT/components/primitives/ProgressTrack.qml" 'root.direction === "rightToLeft"' 'right-to-left renderer missing'
qsw_assert_contains "$ROOT/components/primitives/ProgressTrack.qml" 'root.direction === "bottomToTop"' 'bottom-to-top renderer missing'
qsw_assert_contains "$ROOT/components/CpuWidget.qml" 'Config.cpuBarDirection === "topToBottom"' 'vertical layout missing'
qsw_assert_contains "$ROOT/components/settings/sections/SettingsCpuRamSection.qml" 'Направление заполнения полос' 'direction setting UI missing'
for label in 'Слева направо' 'Справа налево' 'Сверху вниз' 'Снизу вверх'; do
    qsw_assert_contains "$ROOT/components/settings/sections/SettingsCpuRamSection.qml" "$label" "missing direction label: $label"
done
qsw_assert_contains "$ROOT/components/CpuWidget.qml" 'Config.cpuShowRam ? 9 : 8' 'RAM-aware vertical meter count missing'
echo 'CPU/RAM direction: OK'
