#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OPTIONS="$ROOT/components/TimerOptions.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'property bool popupContentVisible: false' \
 'visible: popupContentVisible' \
 'slideOffsetX = slideTargetX(true, style)' \
 'slideOffsetY = slideTargetY(true, style)' \
 'popupContentVisible = true' \
 'if (!closing || closeSignalSent) return' \
 'popupContentVisible = false' \
 'closeFinished()' \
 'onFinished: root.finishCloseOnce()' \
 'slideXAnimation.to = targetSlideX' \
 'slideYAnimation.to = targetSlideY' \
 'slideOffsetX = targetSlideX' \
 'slideOffsetY = targetSlideY'; do
 qsw_assert_contains "$OPTIONS" "$needle" "TimerOptions slide exit: $needle"
done
qsw_assert_section_before "$OPTIONS" 'function finishCloseOnce()' 'function startClose()' 'popupContentVisible = false' 'closeFinished()' 'content is hidden before close signal'
qsw_assert_not_contains "$OPTIONS" 'popupCollapseScale' 'legacy scale-collapse behavior stays absent'
echo 'Timer options stays mapped during clipped slide exit and hides after transition completion: OK'
