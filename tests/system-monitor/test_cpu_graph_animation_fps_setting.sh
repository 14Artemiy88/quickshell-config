#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
CONFIG="$ROOT/Config.qml"
UI="$ROOT/components/settings/sections/SettingsCpuRamSection.qml"
FLOW="$ROOT/components/primitives/FlowingSegmentBarGraph.qml"
GRAPH="$ROOT/components/CpuGraph.qml"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplySystemVisual.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
CHECK="$ROOT/CHECK.sh"

qsw_assert_contains "$DEFAULTS" 'cpuGraphAnimationFps: 30' 'default graph animation FPS must remain 30'
qsw_assert_contains "$CONFIG" 'property int cpuGraphAnimationFps: SettingsDefaults.value("cpuGraphAnimationFps")' 'Config must expose the FPS setting'
qsw_assert_contains "$UI" 'label: "Частота анимации графика (FPS)"' 'CPU Graph settings need a numeric FPS row'
qsw_assert_contains "$UI" 'id: cpuGraphAnimationFpsField' 'FPS row must use the numeric field primitive'
qsw_assert_contains "$UI" 'targetProperty: "cpuGraphAnimationFps"' 'FPS field must write to Config'
qsw_assert_contains "$UI" 'changeKeys: ({ keys: ["cpuGraphAnimationFps",' 'FPS changes must participate in page Save/Reset scope'

FPS_FIELD="$(sed -n '/id: cpuGraphAnimationFpsField/,/^                }/p' "$UI")"
[[ -n "$FPS_FIELD" ]] || { echo 'CPU Graph FPS field block not found' >&2; exit 1; }
if grep -Eq '^[[:space:]]*(minimum|maximum):' <<<"$FPS_FIELD"; then
    echo 'CPU Graph FPS field must not impose explicit min/max limits' >&2
    exit 1
fi

qsw_assert_contains "$FLOW" 'property int frameRate: 30' 'flow primitive needs a 30 FPS default'
qsw_assert_contains "$FLOW" 'readonly property int flowFrameInterval: Math.round(1000 / root.frameRate)' 'frame interval must derive from configured FPS'
qsw_assert_count "$GRAPH" 'frameRate: Config.cpuGraphAnimationFps' 3 'all CPU Graph modes must use the configured FPS'
qsw_assert_contains "$PERSIST" 'cpuGraphAnimationFps: config.cpuGraphAnimationFps' 'profile serialization must persist FPS'
qsw_assert_contains "$APPLY" 'Config.cpuGraphAnimationFps = o.cpuGraphAnimationFps === undefined' 'profile loading must restore FPS without range clamping'
qsw_assert_contains "$APPLY" '? 30 : Number(o.cpuGraphAnimationFps)' 'legacy profiles must restore the original 30 FPS default'
qsw_assert_contains "$RESETS" '"cpuGraphBarWidth", "cpuGraphAnimationFps", "cpuGraphMode"' 'CPU Graph module reset must restore FPS'
qsw_assert_contains "$RESETS" 'name === "cpuGraphAnimationFps"' 'legacy profiles must reset missing FPS to the default'
qsw_assert_contains "$RESETS" '"cpuGraphBarWidth", "cpuGraphAnimationFps", "cpuShowRam"' 'CPU settings reset must restore FPS'
qsw_assert_contains "$CHECK" 'run_test "$ROOT/tests/system-monitor/test_cpu_graph_animation_fps_setting.sh"' 'new regression test must be registered in CHECK.sh'

qsw_assert_delimiter_balance "$UI" 'CPU Graph FPS settings QML delimiter balance'
qsw_assert_delimiter_balance "$FLOW" 'CPU Graph FPS flow primitive QML delimiter balance'
qsw_assert_delimiter_balance "$GRAPH" 'CPU Graph FPS mode QML delimiter balance'

echo 'CPU graph animation FPS setting: OK'
