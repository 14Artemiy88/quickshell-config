#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SHELL_QML="$ROOT/shell.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
  'moduleEnabled: Settings.calendar' \
  'manageInputMask: true' \
  'inputMaskEnabled: Config.calendarAlwaysVisible || shell.calendarVisible || calendarVisibility.running || shell.layoutEditMode' \
  'backgroundBlurVisible: Config.calendarAlwaysVisible || shell.calendarVisible || calendarVisibility.running || shell.layoutEditMode' \
  'backgroundBlurItem: calendarVisibility.blurRegionItem' \
  'keyboardEnabled: calendarNotesWidget.noteOverlayMode === "edit"'; do
  qsw_assert_section_contains "$SHELL_QML" 'id: calendarWindow' 'id: volumesWindow' "$needle" "calendar dedicated-window input/blur contract: $needle"
done
qsw_assert_section_contains "$SHELL_QML" 'id: calendarWindow' 'id: volumesWindow' 'Primitives.AnimatedVisibility {' 'Calendar uses a local animated content item'
qsw_assert_section_not_contains "$SHELL_QML" 'id: calendarWindow' 'id: volumesWindow' 'surfaceHost: shell.bottomSurfaceContentForScreen' 'Calendar no longer shares the fullscreen Bottom surface'
qsw_assert_contains "$ROOT/components/WidgetWindow.qml" 'focusable: keyboardEnabled' 'WidgetWindow receives keyboard focus for the Calendar note editor'
qsw_assert_not_contains "$SHELL_QML" 'calendarWindow.surfaceInputItem' 'Calendar input mask is managed by its own WidgetWindow'
qsw_assert_not_contains "$SHELL_QML" 'calendarWindow.surfaceBlurItem' 'Calendar blur is managed by its own WidgetWindow'
qsw_assert_contains "$SHELL_QML" 'shown: Config.calendarAlwaysVisible || shell.calendarVisible || shell.layoutEditMode' 'Calendar animation follows its popup visibility state'
echo 'Calendar hidden-window input region: dedicated window mask, blur and keyboard focus: OK'
