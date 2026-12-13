#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"
BOTTOM_WIDGET="$ROOT/components/BottomWidget.qml"
WINDOW="$ROOT/components/WidgetWindow.qml"
NEXT_WIDGET=$'\n    BottomWidget {'

# Calendar, Networks, and Weather are child Items in the same bottom layer-shell surface.
for module in calendar weatherNow weatherHourly weatherDaily; do
  if [[ "$module" == calendar ]]; then
    marker='id: calendarWindow'
  else
    marker="moduleName: \"$module\""
  fi
  qsw_assert_section_contains "$SHELL_QML" "$marker" "$NEXT_WIDGET" 'surfaceHost: shell.bottomSurfaceContentForScreen' "$module is attached to its monitor shared surface"
  qsw_assert_section_not_contains "$SHELL_QML" "$marker" "$NEXT_WIDGET" 'WlrLayer.Top' "$module must not be individually promoted above applications"
done
qsw_assert_contains "$SHELL_QML" 'moduleName: "networks"' 'Networks is represented by a Bottom child Item'
qsw_assert_contains "$SHELL_QML" 'surfaceHost: shell.bottomSurfaceContentForScreen(networksWindow.screen)' 'Networks is routed to its monitor shared surface'

qsw_assert_count "$SHELL_QML" 'BottomWidget {' 15 'all ordinary modules use the shared Bottom Item host'
qsw_assert_count "$SHELL_QML" 'WidgetWindow {' 2 'only Mopidy and Settings retain independent WidgetWindows'
qsw_assert_contains "$SHELL_QML" 'WlrLayershell.layer: shell.layoutEditMode ? WlrLayer.Top : WlrLayer.Bottom' 'shared surface stays Bottom except global layout editing'
qsw_assert_contains "$BOTTOM_WIDGET" 'z: root.stackOrder' 'ordinary module z order is applied in one shared QQuickItem stacking context'
qsw_assert_contains "$BOTTOM_WIDGET" 'ModuleBottomOrder.zValue(Settings.moduleBottomOrder, root.moduleName)' 'stack z comes from the saved universal ordering'
qsw_assert_contains "$WINDOW" 'WlrLayershell.layer: root.layoutEditMode ? root.editWlrLayer : root.normalWlrLayer' 'independent overlays retain their own layer behavior'
printf 'Calendar, Networks and Weather share the Bottom surface; Top remains reserved for edit mode and dedicated overlays: OK\n'
