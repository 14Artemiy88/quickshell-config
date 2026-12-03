#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASH="$ROOT/components/Dashboard.qml"; SHELL="$ROOT/shell.qml"; EDITOR="$ROOT/components/ModuleLayoutEditorWindow.qml"; PROXY="$ROOT/components/LayoutEditorProxyWindow.qml"
qsw_assert_contains "$SHELL" 'layoutEditMode: Settings.dashboard && shell.layoutEditMode'
qsw_assert_contains "$SHELL" 'layoutEditor: moduleLayoutEditorWindow'
for fragment in 'property bool layoutEditMode: false' 'property var layoutEditor: null' 'root.open || root.keepWindowDuringClose || root.layoutEditMode' 'x: (root.layoutEditMode || (root.open && root.visibilityAnimationReady)) ? targetX : hiddenX' 'WlrLayershell.layer: root.layoutEditMode ? WlrLayer.Top : WlrLayer.Overlay' 'mask: Region { item: root.layoutEditMode ? dashboardEditInputRegion : (root.open ? fullInputRegion : null) }' 'visible: root.layoutEditMode' 'visible: !root.layoutDragHidden' 'text: "Dashboard · перетащите для перемещения"' 'Settings.beginGeometryDrag("dashboard")' 'root.layoutEditor.beginProxyDrag(' 'root.layoutEditor.updateProxyDrag(globalX, globalY, drawer.width * root.drawerUiScale, drawer.height * root.drawerUiScale)' 'Settings.endGeometryDrag("dashboard", root.screenStorageName(targetScreen), localX, localY)' 'Settings.cancelGeometryDrag("dashboard")' 'onCanceled: root.cancelDashboardLayoutDrag()' 'drawer.grabToImage(' 'root.layoutEditor.setProxySource(result.url)'; do qsw_assert_contains "$DASH" "$fragment"; done
qsw_assert_contains "$EDITOR" 'function beginProxyDrag(moduleName, globalX, globalY, width, height)'
qsw_assert_contains "$PROXY" 'editor.proxyModuleName !== "settings"'
printf 'Dashboard Smart Editing integration: OK\n'
