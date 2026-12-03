#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OPTIONS="$ROOT/components/TimerOptions.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/TimerOptions.qml"
for needle in 'Translate {' 'id: popupTranslation' 'clip: true' 'id: slideClip' 'slideXAnimation' 'slideYAnimation' 'slideOffsetX = targetSlideX' 'slideOffsetY = targetSlideY' 'popupContentVisible = false' 'slideXAnimation.duration = slideX ? duration : 0' 'slideYAnimation.duration = slideY ? duration : 0'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
qsw_assert_not_contains "$source_file" 'Scale {' 'scale collapse must be absent'
qsw_assert_not_contains "$source_file" 'popupCollapseScale' 'obsolete scale collapse property'
echo 'Timer options use clipped directional translation rather than scale-collapse: OK'
