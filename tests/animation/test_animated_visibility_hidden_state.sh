#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
QML="$ROOT/components/primitives/AnimatedVisibility.qml"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_section_contains "$QML"  'function startTransition()' $'NumberAnimation {\n        id: showTransition' $'if (!root.shown && !wasVisible) {\n            applyImmediate(false)\n            return\n        }' 'fully hidden component must stay hidden after settings change'
qsw_assert_before "$QML" 'if (!root.shown && !wasVisible)' 'if (!animationAllowed())' 'hidden guard runs before transition start'
for needle in \
 'onAnimationStyleChanged: handleAnimationStyleChange()' \
 'onDurationChanged: handleDurationChange()' \
 'contentHost.visible = true' \
 'contentHost.enabled = true' \
 'showTransition.start()' \
 'if (!wasVisible)' \
 'applyImmediate(root.shown)' \
 'root.activeAnimationStyle !== "none"' \
 'root.activeDuration > 0'; do
 qsw_assert_contains "$QML" "$needle" "AnimatedVisibility hidden/reopen contract: $needle"
done
echo 'AnimatedVisibility hidden-settings/reopen/disabled-mode regression: OK'
