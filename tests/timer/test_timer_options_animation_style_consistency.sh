#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export QSW_TEST_ROOT="$ROOT"
OPTIONS="$ROOT/components/TimerOptions.qml"
source "$ROOT/tests/lib/assertions.sh"
source_file="$OPTIONS"
for token in 'function slideXEnabled(style)' 'style === "slideLeft" || style === "slideRight"' 'function slideYEnabled(style)' 'style === "slideUp" || style === "slideDown"' 'function slideTargetX(hidden, style)' 'function slideTargetY(hidden, style)' 'if (style === "slideLeft") return -root.width' 'if (style === "slideRight") return root.width' 'if (style === "slideUp") return -root.height' 'if (style === "slideDown") return root.height' 'slideXAnimation.duration = slideX ? duration : 0' 'slideYAnimation.duration = slideY ? duration : 0' 'showOpacityAnimation.duration = fadeEnabled ? duration : 0' 'if (!closing && selectedFile === "" && !popupHasBeenShown)'; do
    qsw_assert_contains "$source_file" "$token" 'TimerOptions style consistency'
done
qsw_assert_not_contains "$source_file" 'popupCollapseScale' 'obsolete popup collapse scale'
for token in 'slideOffsetX = slideTargetX(true, style)' 'slideOffsetY = slideTargetY(true, style)'; do
    qsw_assert_section_contains "$source_file" 'onSelectedFileChanged: {' 'onTimersChanged:' "$token" 'TimerOptions selected-file close geometry'
done
for token in 'if (!animationsActive())' 'slideOffsetX = targetSlideX' 'slideOffsetY = targetSlideY'; do
    qsw_assert_section_contains "$source_file" 'function syncVisualState()' 'var baseDuration' "$token" 'TimerOptions immediate mode geometry'
done
