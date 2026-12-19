#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/primitives/AnimatedVisibility.qml"
handler_start='function handleAnimationStyleChange()'
handler_end='function handleAnimationProfileChange()'
for needle in 'if (root.running) return' 'activeAnimationStyle = root.effectiveStyle(root.shown)' 'activeDuration = 0' 'activeDuration = root.duration' 'applyImmediate(root.shown)' 'if (root.animationStyle === "none" && !root.showAnimationStyle && !root.hideAnimationStyle)'; do
  qsw_assert_section_contains "$QML" "$handler_start" "$handler_end" "$needle" "Animation style handler: $needle"
done
for needle in \
  'onAnimationStyleChanged: handleAnimationStyleChange()' 'root.activeAnimationStyle' \
  'root.activeDuration' 'property: "transitionProgress"' \
  'x: root.transitionProgress * root.activeHiddenX' \
  'y: root.transitionProgress * root.activeHiddenY' \
  'opacity: root.usesOpacity() ? Math.max(0, Math.min(1, 1 - root.transitionProgress)) : 1'; do
  qsw_assert_contains "$QML" "$needle" "AnimatedVisibility shared progress: $needle"
done
qsw_assert_count "$QML" 'property: "transitionProgress"' 2 'both animation drivers share transitionProgress'
qsw_assert_section_contains "$QML" 'function handleDurationChange()' 'function startTransition()' 'if (root.running)' 'duration changes preserve running transition'
qsw_assert_section_contains "$QML" 'function handleDurationChange()' 'function startTransition()' 'root.duration <= 0' 'nonpositive duration applies immediately'
qsw_assert_section_contains "$QML" 'function startTransition()' $'NumberAnimation {\n        id: showTransition' 'if (root.effectiveStyle(root.shown) === "none")' 'none mode short-circuits animation'
qsw_assert_before "$QML" 'if (root.effectiveStyle(root.shown) === "none")' 'var wasRunning = root.running' 'none mode is checked before transition restart state'
for needle in 'var wasRunning = root.running' 'if (!wasRunning)' 'activeAnimationStyle = root.effectiveStyle(root.shown)' 'activeAnimationProfile = root.animationProfile' 'activeDuration = 0' 'activeDuration = root.duration'; do
  qsw_assert_section_contains "$QML" 'function startTransition()' $'NumberAnimation {\n        id: showTransition' "$needle" "AnimatedVisibility transition start: $needle"
done
printf 'AnimatedVisibility shared-progress and mid-transition stability: OK\n'
