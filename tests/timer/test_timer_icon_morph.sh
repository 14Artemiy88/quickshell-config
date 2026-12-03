#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/TimerWidget.qml"
for pair in 'timerIconMorph|timerIconEnabled|timerIconSize|timerIconX' 'alarmIconMorph|timerAlarmIconEnabled|timerAlarmIconSize|timerAlarmIconX'; do
    IFS='|' read -r morph_id enabled_key size_key x_key <<< "$pair"
    start="id: $morph_id"
    end=$'\n        }'
    for token in "Config.$x_key + 1" '28, 31' '30, 33' "Config.$enabled_key && root.controlsMode === 0 ? 1 : 0" 'normalizedProgress > 0.001' 'Config.animationDuration(Config.timerButtonIconFadeDuration, "appearance")' "opacity: $morph_id.normalizedProgress" "font.pixelSize: Config.uiFontSize(Config.$size_key)"; do
        qsw_assert_section_contains "$source_file" "$start" "$end" "$token" "$morph_id morph contract"
    done
    qsw_assert_section_not_contains "$source_file" "$start" "$end" 'clip:' "$morph_id must not clip its glyph"
done
qsw_assert_not_contains "$source_file" 'Behavior on opacity' 'legacy fade-only icon behavior'
