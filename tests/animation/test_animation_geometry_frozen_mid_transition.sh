#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
QML="$ROOT/components/primitives/AnimatedVisibility.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'property real activeHiddenX: 0' \
 'property real activeHiddenY: 0' \
 'x: root.transitionProgress * root.activeHiddenX' \
 'y: root.transitionProgress * root.activeHiddenY' \
 'function captureTransitionGeometry()' \
 'activeHiddenX = hiddenX()' \
 'activeHiddenY = hiddenY()' \
 'var wasRunning = root.running' \
 'if (!wasRunning)' \
 'activeAnimationStyle = root.effectiveStyle(root.shown)'; do
 qsw_assert_contains "$QML" "$needle" "AnimatedVisibility frozen-geometry contract: $needle"
done
qsw_assert_section_before "$QML" 'var wasRunning = root.running' 'showTransition.stop()' 'if (!wasRunning)' 'captureTransitionGeometry()' 'geometry refresh occurs only when not reversing an active transition'
count="$(grep -Fo 'captureTransitionGeometry()' "$QML" | wc -l)"
[[ "$count" -ge 6 ]] || { echo "expected at least six geometry capture sites, got $count" >&2; exit 1; }
echo 'AnimatedVisibility freezes slide geometry through resize and reversal: OK'
