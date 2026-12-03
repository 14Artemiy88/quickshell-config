#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OPTIONS="$ROOT/components/TimerOptions.qml"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/TimerOptions.qml"
for needle in \
 $'Item {\n        id: slideClip' $'Item {\n            id: slideContent' \
 'clip: true' 'transform: Translate {' 'id: popupTranslation' 'property real slideOffsetX: 0' 'property real slideOffsetY: 0' \
 'function slideTargetX(hidden, style)' 'if (style === "slideLeft") return -root.width' \
 'if (style === "slideRight") return root.width' 'function slideTargetY(hidden, style)' \
 'if (style === "slideUp") return -root.height' 'if (style === "slideDown") return root.height' \
 'slideXAnimation.to = targetSlideX' 'slideYAnimation.to = targetSlideY' \
 'slideXAnimation.duration = slideX ? duration : 0' 'slideYAnimation.duration = slideY ? duration : 0' 'parent: slideContent'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
qsw_assert_not_contains "$source_file" 'popupCollapseScale' 'scale collapse property'
qsw_assert_not_contains "$source_file" 'xScale' 'scale transform x'
qsw_assert_not_contains "$source_file" 'yScale' 'scale transform y'
echo 'Timer options use a true clipped translation from all four edges: OK'
