#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"
BOTTOM_WIDGET="$ROOT/components/BottomWidget.qml"
WINDOW="$ROOT/components/WidgetWindow.qml"
NEXT_WIDGET=$'\n    BottomWidget {'

# Calendar and Weather remain child Items in the shared bottom surface.
for module in calendar weatherNow weatherHourly weatherDaily; do
  if [[ "$module" == calendar ]]; then
    marker='id: calendarWindow'
  else
    marker="moduleName: \"$module\""
  fi
  qsw_assert_section_contains "$SHELL_QML" "$marker" "$NEXT_WIDGET" 'surfaceHost: shell.bottomSurfaceContentForScreen' "$module is attached to its monitor shared surface"
  qsw_assert_section_not_contains "$SHELL_QML" "$marker" "$NEXT_WIDGET" 'WlrLayer.Top' "$module must not be individually promoted above applications"
done
qsw_assert_contains "$SHELL_QML" 'id: networksWindow' 'Networks has a stable dedicated-window identity'
qsw_assert_contains "$SHELL_QML" 'WidgetWindow {' 'dedicated Network window is present'
qsw_assert_contains "$SHELL_QML" 'moduleName: "networks"' 'Networks keeps its module identity'
qsw_assert_section_contains "$SHELL_QML" 'id: networksWindow' 'id: settingsWindow' 'backgroundBlurItem: networksVisibility.blurRegionItem' 'Networks blur is attached to its own animated content item'

qsw_assert_count "$SHELL_QML" 'BottomWidget {' 14 'ordinary modules use the shared Bottom Item host'
qsw_assert_count "$SHELL_QML" 'WidgetWindow {' 3 'Mopidy, Networks and Settings use dedicated WidgetWindows'
qsw_assert_contains "$SHELL_QML" 'WlrLayershell.layer: shell.layoutEditMode ? WlrLayer.Top : WlrLayer.Bottom' 'shared surface stays Bottom except global layout editing'
qsw_assert_contains "$BOTTOM_WIDGET" 'z: root.stackOrder' 'ordinary module z order is applied in one shared QQuickItem stacking context'
qsw_assert_contains "$BOTTOM_WIDGET" 'ModuleBottomOrder.zValue(Settings.moduleBottomOrder, root.moduleName)' 'stack z comes from the saved universal ordering'
qsw_assert_contains "$WINDOW" 'WlrLayershell.layer: root.layoutEditMode ? root.editWlrLayer : root.normalWlrLayer' 'independent overlays retain their own layer behavior'
printf 'Calendar and Weather share the Bottom surface; Networks uses its own blur-capable Window: OK\n'
