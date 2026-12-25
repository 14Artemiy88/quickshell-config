#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"
WINDOW="$ROOT/components/WidgetWindow.qml"
ANIMATION="$ROOT/components/primitives/AnimatedVisibility.qml"

CALENDAR_START=$'WidgetWindow {\n        id: calendarWindow'
NETWORKS_START=$'WidgetWindow {\n        id: networksWindow'

qsw_assert_section_contains "$SHELL_QML" "$CALENDAR_START" 'id: volumesWindow' 'WidgetWindow {' \
  'Calendar uses an independent layer-shell window like Networks'
qsw_assert_section_contains "$SHELL_QML" "$CALENDAR_START" 'id: volumesWindow' 'animateContentHeight: false' \
  'Calendar disables a second Window height animation like Networks'
qsw_assert_section_contains "$SHELL_QML" "$CALENDAR_START" 'id: volumesWindow' 'Primitives.AnimatedVisibility {' \
  'Calendar visibility is animated locally by AnimatedVisibility'
qsw_assert_section_contains "$SHELL_QML" "$CALENDAR_START" 'id: volumesWindow' \
  'shown: Config.calendarAlwaysVisible || shell.calendarVisible || shell.layoutEditMode' \
  'Calendar uses the same shown-state lifecycle as Networks'
qsw_assert_section_contains "$SHELL_QML" "$CALENDAR_START" 'id: volumesWindow' \
  'slideDistanceY: calendarWindow.animatedContentHeight' \
  'Calendar moves through its full height so the complete panel begins outside the viewport'
qsw_assert_section_not_contains "$SHELL_QML" "$CALENDAR_START" 'id: volumesWindow' \
  'Math.min(64, calendarWindow.animatedContentHeight)' \
  'Calendar does not use Networks compact 64px cap because its panel is much taller'
qsw_assert_section_contains "$SHELL_QML" "$CALENDAR_START" 'id: volumesWindow' \
  'backgroundBlurItem: calendarVisibility.blurRegionItem' \
  'Calendar blur follows the moving AnimatedVisibility content'
qsw_assert_section_contains "$SHELL_QML" "$CALENDAR_START" 'id: volumesWindow' \
  'backgroundBlurVisible: Config.calendarAlwaysVisible || shell.calendarVisible || calendarVisibility.running || shell.layoutEditMode' \
  'Calendar blur visibility follows the transition lifecycle'
qsw_assert_section_contains "$SHELL_QML" "$NETWORKS_START" 'id: settingsWindow' \
  'animateContentHeight: false' 'Networks keeps its own content-height animation without a second Window animation'
qsw_assert_section_contains "$SHELL_QML" "$NETWORKS_START" 'id: settingsWindow' \
  'slideDistanceY: Math.min(64, networksWindow.animatedContentHeight)' \
  'Networks keeps the v2326 compact bounded transition'

# WidgetWindow is intentionally back to its v2326 implementation. No full-path
# reservation or directional margin changes are allowed to affect any window.
qsw_assert_not_contains "$WINDOW" 'visibilitySlideDistanceY' \
  'WidgetWindow has no Calendar-only slide-distance override'
qsw_assert_contains "$WINDOW" \
  'readonly property real visibilityOverscanY: (root.visibilityAnimationStyle === "slideUp" || root.visibilityAnimationStyle === "slideDown")' \
  'WidgetWindow keeps the v2326 profile-only vertical overscan rule'
qsw_assert_contains "$WINDOW" 'implicitHeight: Math.max(1, root.visualContentHeight + root.visibilityOverscanPhysicalY * 2)' \
  'WidgetWindow surface height remains unchanged from v2326'
qsw_assert_contains "$WINDOW" 'margins.top: root.offsetY - root.visibilityOverscanPhysicalY' \
  'WidgetWindow keeps its v2326 saved-position anchor'
qsw_assert_contains "$WINDOW" 'y: root.visibilityOverscanPhysicalY' \
  'WidgetWindow content origin remains paired with its original top margin'
qsw_assert_contains "$ANIMATION" 'y: root.transitionProgress * root.activeHiddenY' \
  'AnimatedVisibility moves content locally within its fixed window'

# Networks and Settings remain on their known-good v2326 paths.
qsw_assert_section_contains "$SHELL_QML" "$NETWORKS_START" 'id: settingsWindow' \
  'slideDistanceY: Math.min(64, networksWindow.animatedContentHeight)' \
  'Networks keeps its exact bounded reveal distance'
qsw_assert_section_contains "$SHELL_QML" 'id: settingsWindow' 'LayoutEditorProxyWindow {' \
  'Primitives.AnimatedVisibility {' 'Settings keeps its own AnimatedVisibility instance'
qsw_assert_section_contains "$SHELL_QML" 'id: settingsWindow' 'LayoutEditorProxyWindow {' \
  'shown: shell.settingsVisible' 'Settings visibility state is unchanged'

qsw_assert_not_contains "$SHELL_QML" 'visibilityControlEnabled: true' \
  'Calendar does not use the BottomWidget host animation path'
qsw_assert_delimiter_balance "$SHELL_QML" 'Calendar visibility shell QML delimiters remain balanced'
printf 'Calendar visibility matches the v2326 Networks WidgetWindow animation path; global Networks/Settings slide geometry preserved: OK\n'
