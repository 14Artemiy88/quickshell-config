#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MODEL="$ROOT/js/bar/BarModel.js"
BAR="$ROOT/components/Bar.qml"
SUITE="$ROOT/tests/qml/bar/running_apps.qml"
PLASMA_BACKEND="$ROOT/components/bar/PlasmaTasksBackend.qml"
PLASMA_ICON="$ROOT/components/bar/PlasmaTaskIcon.qml"

qsw_assert_contains "$MODEL" 'function isDesktopEntryIconPath(icon)' 'Bar recognizes direct desktop-entry image paths separately from theme icon names'
qsw_assert_contains "$MODEL" 'value.startsWith("/") || /^(file|qrc|image|https?):/i.test(value)' 'absolute paths and explicit image URLs are passed through unchanged'
qsw_assert_contains "$BAR" 'readonly property string desktopIcon:' 'the resolved desktop entry icon value is normalized once'
qsw_assert_contains "$BAR" 'BarModel.isDesktopEntryIconPath(desktopIcon)' 'Bar detects whether the desktop icon is a direct image path'
qsw_assert_contains "$BAR" '? desktopIcon : String(Quickshell.iconPath(desktopIcon, true))' 'absolute image paths bypass theme resolution while theme icon names retain Quickshell lookup'
qsw_assert_contains "$BAR" 'DesktopEntries.byId(candidates[i])' 'desktop entry identity lookup remains exact and does not introduce fuzzy icon matches'
qsw_assert_contains "$SUITE" 'desktop entry absolute PNG and SVG icon paths bypass theme lookup' 'QML suite covers Tor Browser and GoLand packaging-style icon paths'
qsw_assert_contains "$SUITE" 'desktop entry theme icon names continue through Quickshell icon resolution' 'QML suite protects existing icon-theme name behavior'
qsw_assert_contains "$PLASMA_BACKEND" 'roleDecoration: Qt.DecorationRole' 'KDE backend reads the same resolved QIcon role used by Plasma Task Manager'
qsw_assert_contains "$PLASMA_BACKEND" 'taskData(index, roleDecoration)' 'KDE backend reads the native icon for each top-level task'
qsw_assert_contains "$PLASMA_BACKEND" 'taskData(childIndex, roleDecoration)' 'grouped tasks can take the resolved icon from a real child window'
qsw_assert_contains "$PLASMA_BACKEND" 'taskIcon: taskIcon' 'KDE backend transports each task DecorationRole icon into the shared Bar model'
qsw_assert_contains "$MODEL" 'if (row.taskIcon !== null && row.taskIcon !== undefined) app.taskIcon = row.taskIcon' 'the shared grouped Bar model preserves opaque KDE QIcon values without creating an undefined role'
qsw_assert_contains "$MODEL" 'if (row.taskIcon !== null && row.taskIcon !== undefined) individual.taskIcon = row.taskIcon' 'the ungrouped Bar model preserves opaque KDE QIcon values without creating an undefined role'
qsw_assert_contains "$BAR" 'source: active ? "bar/PlasmaTaskIcon.qml" : ""' 'the QIcon renderer is loaded only in KDE Plasma sessions'
qsw_assert_contains "$PLASMA_ICON" 'import org.kde.kirigami.primitives as Kirigami' 'the KDE-only icon renderer imports the Plasma 6 Kirigami icon API lazily'
qsw_assert_contains "$PLASMA_ICON" 'Kirigami.Icon {' "KDE's Qt 6 icon item receives the native QIcon from TaskManager"
qsw_assert_contains "$SUITE" 'Plasma DecorationRole QIcons are retained for KDE-native rendering' 'QML suite checks native QIcon transport for grouped and ungrouped tasks'

qsw_assert_delimiter_balance "$BAR" 'Bar application icon QML delimiters'
qsw_assert_delimiter_balance "$PLASMA_BACKEND" 'Plasma TaskManager backend QML delimiters'
qsw_assert_delimiter_balance "$PLASMA_ICON" 'Plasma QIcon renderer QML delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Bar application icon QML test delimiters'

printf 'Bar application icons: TaskManager QIcon rendering plus desktop-entry image paths and theme icons: OK\n'
