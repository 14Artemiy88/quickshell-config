#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SHELL_QML="$ROOT/shell.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in  'moduleEnabled: Settings.calendar'  'manageInputMask: true'  'inputMaskEnabled: shell.calendarVisible || Config.calendarAlwaysVisible || calendarVisibility.running || shell.layoutEditMode'  'backgroundBlurVisible: shell.calendarVisible || Config.calendarAlwaysVisible || calendarVisibility.running'  'backgroundBlurItem: calendarVisibility.blurRegionItem'  'shown: shell.calendarVisible || Config.calendarAlwaysVisible'  'id: calendarVisibility'; do
 qsw_assert_section_contains "$SHELL_QML" 'id: calendarWindow' 'BottomWidget {' "$needle" "calendar widget input/blur contract: $needle"
done
qsw_assert_section_not_contains "$SHELL_QML" 'id: calendarWindow' 'BottomWidget {' 'clickThrough:' 'calendar input-region regression must not use clickThrough'
qsw_assert_contains "$SHELL_QML" 'Region { item: calendarWindow.screen === modelData ? calendarWindow.surfaceInputItem : null }' 'Calendar managed input region is routed to its monitor surface'
qsw_assert_contains "$SHELL_QML" 'Region { item: calendarWindow.screen === modelData ? calendarWindow.surfaceBlurItem : null;' 'Calendar blur region is routed to its monitor surface'
qsw_assert_contains "$SHELL_QML" 'focusable: calendarWindow && calendarWindow.keyboardEnabled && calendarWindow.screen === modelData' 'Calendar note editor receives focus only on its owning monitor surface'
echo 'Calendar hidden-window input region: shared surface routing and click-through: OK'
