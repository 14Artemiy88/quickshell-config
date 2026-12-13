#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"
BOTTOM_WIDGET="$ROOT/components/BottomWidget.qml"

modules=(time cpu cpuGraph topAppsCpu topAppsRam networkStat weatherNow weatherHourly weatherDaily timer calendar volumes player cava networks)
qsw_assert_count "$SHELL_QML" 'BottomWidget {' 15 '15 ordinary modules have moved to the shared Item host'
qsw_assert_count "$SHELL_QML" 'WidgetWindow {' 2 'Mopidy and Settings remain on dedicated windows'
qsw_assert_count "$SHELL_QML" 'Region { item:' 31 '30 shared-module regions plus the separate Timer Options mask'
qsw_assert_contains "$SHELL_QML" 'Variants {' 'shared surfaces use one Quickshell Variants collection'
qsw_assert_contains "$SHELL_QML" 'id: bottomLayerSurfaces' 'shared layer-shell surface collection has a stable identity'
qsw_assert_contains "$SHELL_QML" 'model: Quickshell.screens' 'one shared surface is created per monitor'
qsw_assert_contains "$SHELL_QML" 'screen: modelData' 'each shared surface is bound to its model monitor'
qsw_assert_contains "$SHELL_QML" 'anchors.top: true' 'shared surface spans the top edge'
qsw_assert_contains "$SHELL_QML" 'anchors.bottom: true' 'shared surface spans the bottom edge'
qsw_assert_contains "$SHELL_QML" 'anchors.left: true' 'shared surface spans the left edge'
qsw_assert_contains "$SHELL_QML" 'anchors.right: true' 'shared surface spans the right edge'
qsw_assert_contains "$SHELL_QML" 'WlrLayershell.layer: shell.layoutEditMode ? WlrLayer.Top : WlrLayer.Bottom' 'the whole shared surface remains below apps outside layout edit mode'
qsw_assert_contains "$SHELL_QML" 'function bottomSurfaceContentForScreen(targetScreen)' 'shared content root is selected by module monitor'
qsw_assert_contains "$SHELL_QML" 'surface.surfaceScreen === targetScreen' 'content roots are never shared between different monitors'
qsw_assert_contains "$SHELL_QML" 'item: networksWindow.screen === modelData ? networksWindow.surfaceInputItem : null' 'input regions are monitor-filtered'
qsw_assert_contains "$SHELL_QML" 'item: networksWindow.screen === modelData ? networksWindow.surfaceBlurItem : null' 'blur regions are monitor-filtered'
qsw_assert_contains "$BOTTOM_WIDGET" 'property Item surfaceHost: null' 'module Item accepts its per-monitor shared content host'
qsw_assert_contains "$BOTTOM_WIDGET" 'parent: root.surfaceHost' 'module visual parent is the common surface content root'
qsw_assert_contains "$BOTTOM_WIDGET" 'z: root.stackOrder' 'module stacking is controlled within a single QQuickWindow'
qsw_assert_contains "$BOTTOM_WIDGET" 'parent: root.surfaceHost' 'edit overlays are siblings of module roots on the shared surface'
qsw_assert_contains "$BOTTOM_WIDGET" 'z: 10000 + root.stackOrder' 'layout edit outlines are above all reordered module content'
qsw_assert_contains "$BOTTOM_WIDGET" 'ModuleBottomOrder.zValue(Settings.moduleBottomOrder, root.moduleName)' 'module z derives from the settings order'
qsw_assert_not_contains "$BOTTOM_WIDGET" 'PanelWindow {' 'BottomWidget no longer creates its own layer-shell window'
qsw_assert_not_contains "$BOTTOM_WIDGET" 'WlrLayershell.layer:' 'BottomWidget does not override the common surface layer'
qsw_assert_not_contains "$BOTTOM_WIDGET" 'property bool bottomLayer:' 'BottomWidget no longer exposes an unused per-window layer flag'

for module in "${modules[@]}"; do
    qsw_assert_contains "$SHELL_QML" "moduleName: \"$module\"" "$module is represented by a shared Bottom widget"
    qsw_assert_contains "$SHELL_QML" "surfaceHost: shell.bottomSurfaceContentForScreen(${module}Window.screen)" "$module is routed to its selected monitor surface"
    qsw_assert_contains "$SHELL_QML" "${module}Window.screen === modelData" "$module regions are filtered by their monitor"
done

for file in "$SHELL_QML" "$BOTTOM_WIDGET"; do
    qsw_assert_delimiter_balance "$file" "balanced QML delimiters: ${file#$ROOT/}"
done
printf 'Shared per-monitor Bottom surface: 15 modules, 30 monitor-specific input/blur regions, preserved layer boundary: OK\n'
