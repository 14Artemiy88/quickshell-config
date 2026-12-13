#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FLOW="$ROOT/components/primitives/FlowingSegmentBarGraph.qml"

qsw_assert_contains "$FLOW" 'property int frameRate: 30' 'flow frame rate defaults to 30 FPS'
qsw_assert_contains "$FLOW" 'readonly property int flowFrameInterval: Math.round(1000 / root.frameRate)' 'visual frame interval derives from configured FPS'
qsw_assert_contains "$FLOW" 'property real flowStartedAt: 0' 'flow stores its start timestamp'
qsw_assert_contains "$FLOW" 'root.flowStartedAt = Date.now()' 'each sample flow resets its start timestamp'
qsw_assert_contains "$FLOW" 'flowTimer.restart()' 'each new sample starts or restarts the frame timer'
qsw_assert_contains "$FLOW" 'interval: root.flowFrameInterval' 'timer uses the explicit frame interval'
qsw_assert_contains "$FLOW" 'repeat: true' 'frame timer repeats during flow'
qsw_assert_not_contains "$FLOW" 'timerType:' 'QML Timer does not use the unavailable C++ timerType property'
qsw_assert_contains "$FLOW" 'var elapsed = Math.max(0, Date.now() - root.flowStartedAt)' 'progress uses elapsed time, not tick count'
qsw_assert_contains "$FLOW" 'strip.x = -root.slotPitch * progress' 'scroll position is time-based'
qsw_assert_contains "$FLOW" 'remaining <= root.flowFrameInterval / 2' 'end is rounded to nearest frame'
qsw_assert_contains "$FLOW" 'flowTimer.stop()' 'timer stops before settling the model'
qsw_assert_contains "$FLOW" 'root.finishFlow()' 'settled model and pending sample handling are preserved'
qsw_assert_not_contains "$FLOW" 'NumberAnimation {' 'uncapped NumberAnimation removed'
qsw_assert_delimiter_balance "$FLOW" 'flowing CPU graph delimiter balance'

echo 'CPU graph animation frame cap: OK'
