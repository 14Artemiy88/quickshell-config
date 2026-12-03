#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"
WINDOW="$ROOT/components/WidgetWindow.qml"
NEXT_WINDOW=$'\n    WidgetWindow {'

# Check each actual WidgetWindow block independently. Starting at moduleName
# retains the same block-local checks as the former source parser.
for module in calendar networks weatherNow weatherHourly weatherDaily; do
  if [[ "$module" == calendar ]]; then
    marker='id: calendarWindow'
  else
    marker="moduleName: \"$module\""
  fi
  qsw_assert_section_contains "$SHELL_QML" "$marker" "$NEXT_WINDOW" 'bottomLayer: true' "$module must remain below normal application windows"
  qsw_assert_section_not_contains "$SHELL_QML" "$marker" "$NEXT_WINDOW" 'bottomLayer: false' "$module must not be forced above normal windows"
done

qsw_assert_count "$SHELL_QML" 'moduleName: "weatherNow"' 1 'Weather Now has one independent window'
qsw_assert_count "$SHELL_QML" 'moduleName: "weatherHourly"' 1 'Weather Hourly has one independent window'
qsw_assert_count "$SHELL_QML" 'moduleName: "weatherDaily"' 1 'Weather Daily has one independent window'
qsw_assert_contains "$WINDOW" 'property int normalWlrLayer: bottomLayer ? WlrLayer.Bottom : WlrLayer.Top' 'WidgetWindow normal layer mapping'
qsw_assert_contains "$WINDOW" 'property int editWlrLayer: WlrLayer.Top' 'WidgetWindow edit layer mapping'
qsw_assert_contains "$WINDOW" 'WlrLayershell.layer: root.layoutEditMode ? root.editWlrLayer : root.normalWlrLayer' 'WidgetWindow layout-edit promotion'
printf 'Calendar, Networks and Weather windows retain bottom-layer behavior: OK\n'
