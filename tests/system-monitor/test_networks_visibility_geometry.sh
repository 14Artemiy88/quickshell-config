#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WINDOW="$ROOT/components/WidgetWindow.qml"
ANIMATION="$ROOT/components/primitives/AnimatedVisibility.qml"
SHELL="$ROOT/shell.qml"

qsw_assert_contains "$WINDOW" 'property bool animateContentHeight: true' 'WidgetWindow supports disabling a duplicate height animation'
qsw_assert_contains "$WINDOW" 'enabled: root.moduleMotionReady && root.animateContentHeight' 'WidgetWindow height behavior can be opt-out'
qsw_assert_contains "$SHELL" 'animateContentHeight: false' 'Networks keeps its own content-driven height animation'
qsw_assert_contains "$SHELL" 'contentHeight: networksContent.implicitHeight' 'Networks panel remains content-height driven'
qsw_assert_contains "$SHELL" 'slideDistanceY: Math.min(64, networksWindow.animatedContentHeight)' 'Networks uses a bounded moderate vertical travel distance'
qsw_assert_contains "$SHELL" 'duration: Config.animationNetworkVisibilityDuration' 'Networks keeps its configured visibility duration'
qsw_assert_contains "$SHELL" 'shown: Config.networksAlwaysVisible || shell.networksVisible || shell.layoutEditMode' 'Networks visibility follows the existing popup state'
qsw_assert_contains "$SHELL" 'backgroundBlurItem: networksVisibility.blurRegionItem' 'the same animated child drives blur geometry'
qsw_assert_contains "$ANIMATION" 'property real slideDistanceX: -1' 'AnimatedVisibility retains natural width-based fallback'
qsw_assert_contains "$ANIMATION" 'property real slideDistanceY: -1' 'AnimatedVisibility retains natural height-based fallback'
qsw_assert_contains "$ANIMATION" 'root.slideDistanceY >= 0 ? root.slideDistanceY : root.height' 'Vertical slides use explicit distances when supplied'
qsw_assert_contains "$ANIMATION" 'root.slideDistanceX >= 0 ? root.slideDistanceX : root.width' 'Horizontal slides use explicit distances when supplied'
qsw_assert_delimiter_balance "$WINDOW" 'WidgetWindow QML delimiters remain balanced'
qsw_assert_delimiter_balance "$ANIMATION" 'AnimatedVisibility QML delimiters remain balanced'
qsw_assert_delimiter_balance "$SHELL" 'shell QML delimiters remain balanced'

printf 'Networks visibility geometry: isolated window and bounded slide travel: OK\n'
