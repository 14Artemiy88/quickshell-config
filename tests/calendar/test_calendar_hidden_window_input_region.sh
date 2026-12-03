#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SHELL_QML="$ROOT/shell.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'visible: Settings.calendar' \
 'manageInputMask: true' \
 'inputMaskEnabled: shell.calendarVisible || Config.calendarAlwaysVisible || calendarVisibility.running || shell.layoutEditMode' \
 'backgroundBlurVisible: shell.calendarVisible || Config.calendarAlwaysVisible || calendarVisibility.running' \
 'backgroundBlurItem: calendarVisibility.blurRegionItem' \
 'shown: shell.calendarVisible || Config.calendarAlwaysVisible' \
 'id: calendarVisibility'; do
 qsw_assert_section_contains "$SHELL_QML" 'id: calendarWindow' 'WidgetWindow {' "$needle" "calendar window input-mask contract: $needle"
done
qsw_assert_section_not_contains "$SHELL_QML" 'id: calendarWindow' 'WidgetWindow {' 'clickThrough:' 'calendar input-region regression must not use clickThrough'
echo 'Calendar hidden-window input region: OK'
