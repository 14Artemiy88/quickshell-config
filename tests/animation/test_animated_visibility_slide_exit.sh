#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/primitives/AnimatedVisibility.qml"
SHELL_QML="$ROOT/shell.qml"
for token in \
  'readonly property Item blurRegionItem: contentHost' \
  'x: root.transitionProgress * root.activeHiddenX' \
  'y: root.transitionProgress * root.activeHiddenY' \
  'to: 0' \
  'easing.type: Config.animationEasingType(root.activeAnimationProfile, "enter")' \
  'to: 1' \
  'easing.type: Config.animationEasingType(root.activeAnimationProfile, "exit")' \
  'opacity: root.usesOpacity() ? Math.max(0, Math.min(1, 1 - root.transitionProgress)) : 1'; do
  qsw_assert_contains "$QML" "$token" "AnimatedVisibility: $token"
done
qsw_assert_not_contains "$QML" 'contentTransform' 'obsolete independent content transform removed'
for transition in show hide; do
  if [[ "$transition" == show ]]; then start='id: showTransition'; end='id: hideTransition'; else start='id: hideTransition'; end='onShownChanged:'; fi
  for token in 'target: root' 'property: "transitionProgress"' 'duration: root.activeTransitionDuration'; do
    qsw_assert_section_contains "$QML" "$start" "$end" "$token" "$transition transition owns shared progress"
  done
done
for pair in \
  'id: calendarWindow|moduleEnabled: Settings.calendar' \
  'id: mopidyWindow|moduleEnabled: Settings.mopidy' \
  'id: settingsWindow|visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(settingsWindow.resolvedWindowScreen)'; do
  marker=${pair%%|*}; expected=${pair#*|}
  qsw_assert_window_contains "$SHELL_QML" "$marker" 3000 "$expected" "$marker visibility remains connected"
  qsw_assert_window_contains "$SHELL_QML" "$marker" 3000 'manageInputMask: true' "$marker input mask retained"
  qsw_assert_window_contains "$SHELL_QML" "$marker" 3000 'backgroundBlurItem:' "$marker blur surface retained"
done
printf 'AnimatedVisibility shared progress, compositor surface lifetime and blur geometry: OK\n'
