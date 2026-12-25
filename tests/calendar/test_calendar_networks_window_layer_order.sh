#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"
BOTTOM_WIDGET="$ROOT/components/BottomWidget.qml"
WINDOW="$ROOT/components/WidgetWindow.qml"
NEXT_WIDGET=$'\n    BottomWidget {'

# Weather remains on the shared per-monitor Bottom surface; Calendar and
# Networks use separate Bottom-layer windows so their popup geometry is local.
for module in weatherNow weatherHourly weatherDaily; do
  qsw_assert_section_contains "$SHELL_QML" "moduleName: \"$module\"" "$NEXT_WIDGET" 'surfaceHost: shell.bottomSurfaceContentForScreen' "$module remains attached to its monitor shared surface"
  qsw_assert_section_not_contains "$SHELL_QML" "moduleName: \"$module\"" "$NEXT_WIDGET" 'WlrLayer.Top' "$module is not individually promoted above applications"
done
qsw_assert_section_contains "$SHELL_QML" $'WidgetWindow {\n        id: calendarWindow' 'id: volumesWindow' 'WidgetWindow {' 'Calendar has a dedicated stable window identity'
qsw_assert_section_contains "$SHELL_QML" $'WidgetWindow {\n        id: calendarWindow' 'id: volumesWindow' 'normalWlrLayer: WlrLayer.Bottom' 'Calendar remains below normal application windows'
qsw_assert_contains "$SHELL_QML" 'id: networksWindow' 'Networks has a stable dedicated-window identity'
qsw_assert_contains "$SHELL_QML" 'moduleName: "networks"' 'Networks keeps its module identity'
qsw_assert_section_contains "$SHELL_QML" 'id: networksWindow' 'id: settingsWindow' 'backgroundBlurItem: networksVisibility.blurRegionItem' 'Networks blur is attached to its own animated content item'

qsw_assert_count "$SHELL_QML" 'BottomWidget {' 13 'ordinary modules use the shared Bottom Item host'
qsw_assert_count "$SHELL_QML" 'WidgetWindow {' 4 'Calendar, Mopidy, Networks and Settings use dedicated WidgetWindows'
qsw_assert_contains "$SHELL_QML" 'WlrLayershell.layer: shell.layoutEditMode ? WlrLayer.Top : WlrLayer.Bottom' 'shared surface stays Bottom except global layout editing'
qsw_assert_contains "$BOTTOM_WIDGET" 'z: root.stackOrder' 'ordinary module z order is applied in one shared QQuickItem stacking context'
qsw_assert_contains "$BOTTOM_WIDGET" 'ModuleBottomOrder.zValue(Settings.moduleBottomOrder, root.moduleName)' 'stack z comes from the saved universal ordering'
qsw_assert_contains "$WINDOW" 'WlrLayershell.layer: root.layoutEditMode ? root.editWlrLayer : root.normalWlrLayer' 'independent overlays retain their own layer behavior'
printf 'Calendar and Networks use dedicated Bottom-layer windows; Weather remains on shared Bottom surface: OK\n'
