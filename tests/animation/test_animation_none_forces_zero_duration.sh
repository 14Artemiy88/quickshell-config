#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/primitives/AnimatedVisibility.qml"
SHELL_QML="$ROOT/shell.qml"
TIMER="$ROOT/components/TimerWidget.qml"
OPTIONS="$ROOT/components/TimerOptions.qml"
end=$'NumberAnimation {\n        id: showTransition'
qsw_assert_section_contains "$QML" 'function startTransition()' "$end" 'if (root.effectiveStyle(root.shown) === "none")' 'none style is handled before regular transition'
qsw_assert_section_before "$QML" 'function startTransition()' "$end" 'if (root.effectiveStyle(root.shown) === "none")' 'var wasRunning = root.running' 'none style short-circuits running-state handoff'
for needle in 'activeAnimationStyle = "none"' 'activeDuration = 0' 'applyImmediate(root.shown)'; do
  qsw_assert_section_contains "$QML" 'function startTransition()' "$end" "$needle" "none style immediate state: $needle"
done
qsw_assert_section_contains "$QML" 'function handleAnimationStyleChange()' 'function handleAnimationProfileChange()' 'if (root.animationStyle === "none" && !root.showAnimationStyle && !root.hideAnimationStyle)' 'style handler applies none immediately'
qsw_assert_section_contains "$QML" 'function handleAnimationStyleChange()' 'function handleAnimationProfileChange()' 'activeDuration = 0' 'style handler zeros duration'
for key in Calendar Mopidy Settings; do
  qsw_assert_contains "$SHELL_QML" "duration: Config.animation${key}VisibilityStyle === \"none\" ? 0 :" "$key visibility has zero duration in none mode"
done
qsw_assert_regex_count "$TIMER" 'duration: Config\.animationTimerVisibilityStyle === "none" \? 0 : Config\.animationDuration\(' 2 'both timer controls use zero duration in none mode'
for needle in 'if (!animationsActive())' 'opacity = targetOpacity' 'Config.animationTimerOptionsVisibilityStyle !== "none"'; do
  qsw_assert_contains "$OPTIONS" "$needle" "TimerOptions none animation behavior: $needle"
done
printf 'Animation style none forces zero duration and immediate state for every module: OK\n'
