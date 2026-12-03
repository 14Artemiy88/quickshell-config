#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TRACK="$ROOT/components/primitives/ProgressTrack.qml"; METRIC="$ROOT/components/MetricBar.qml"; CPU="$ROOT/components/CpuWidget.qml"
for f in "$TRACK" "$METRIC" "$CPU"; do [[ -f "$f" ]] || { echo "missing $f" >&2; exit 1; }; done
for token in 'property int valueAnimationDuration: 0' 'property real displayedValue: value' 'Behavior on displayedValue' 'enabled: root.valueAnimationDuration > 0'; do qsw_assert_contains "$TRACK" "$token"; done
for token in 'valueAnimationDuration: root.valueAnimationDuration'; do qsw_assert_contains "$METRIC" "$token"; done
for token in 'valueAnimationDuration: index === 8 ? 0 : root.cpuBarAnimationDuration' 'Config.animationDurationForProfile(' 'Config.animationCpuMorphProfile,' 'Math.min(cpuBarAdaptiveDuration, Number(Config.animationCpuMorphDuration) || 0)' 'cpuBarAdaptiveDuration: Math.max(' 'valueAnimationProfile: Config.animationCpuMorphProfile'; do qsw_assert_contains "$CPU" "$token"; done
qsw_assert_count "$TRACK" 'Behavior on displayedValue' 1 'ProgressTrack opt-in value behavior'
qsw_assert_count "$METRIC" 'valueAnimationDuration: root.valueAnimationDuration' 2 'MetricBar duration forwarding'
qsw_assert_count "$METRIC" 'valueAnimationProfile: root.valueAnimationProfile' 2 'MetricBar profile forwarding'
qsw_assert_count "$CPU" 'valueAnimationDuration: index === 8 ? 0 : root.cpuBarAnimationDuration' 2 'CPU smoothing in both orientations'
qsw_assert_contains "$ROOT/CHECK.sh" 'test_cpu_bar_smoothing.sh'
printf 'CPU-only configurable, sample-adaptive smoothing; RAM and ProgressTrack consumers without a duration remain immediate: OK\n'
