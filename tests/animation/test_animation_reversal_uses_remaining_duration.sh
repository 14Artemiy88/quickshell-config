#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
QML="$ROOT/components/primitives/AnimatedVisibility.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'property int activeTransitionDuration: 250' \
 'function transitionDurationFor(targetProgress)' \
 'Math.abs(Number(targetProgress) - Number(root.transitionProgress))' \
 'Math.round(root.activeDuration * remaining)' \
 'activeTransitionDuration = transitionDurationFor(0)' \
 'activeTransitionDuration = transitionDurationFor(1)'; do
 qsw_assert_contains "$QML" "$needle" "AnimatedVisibility reversal contract: $needle"
done
qsw_assert_count "$QML" 'duration: root.activeTransitionDuration' 2 'both transition directions use remaining duration'
qsw_assert_not_contains "$QML" 'duration: root.activeDuration' 'full duration must not restart on reversal'
echo 'AnimatedVisibility scales reversal duration to remaining transition distance: OK'
