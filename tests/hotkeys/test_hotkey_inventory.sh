#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
REGISTRY="$ROOT/js/hotkeys/HotkeyRegistry.js"
SHELL_QML="$ROOT/shell.qml"
SETTINGS="$ROOT/components/settings/SettingsWidget.qml"
DASHBOARD="$ROOT/components/Dashboard.qml"
POWER_WINDOW="$ROOT/components/PowerWindow.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"

fail() { printf 'hotkey inventory: %s\n' "$1" >&2; exit 1; }
expect() {
    local file="$1" needle="$2" description="$3"
    grep -Fq -- "$needle" "$file" || fail "$description"
}

shortcut_count=$(grep -Ec '^[[:space:]]*Shortcut[[:space:]]*\{' "$MANAGER")
[[ "$shortcut_count" -eq 23 ]] || fail "expected 23 ShellRoot-scoped Shortcut declarations after moving Power and Dashboard close into their windows, found $shortcut_count"
shell_shortcut_count=$(grep -Ec '^[[:space:]]*Shortcut[[:space:]]*\{' "$SHELL_QML")
[[ "$shell_shortcut_count" -eq 2 ]] || fail "expected Settings close and Ctrl+F search Shortcut declarations in shell.qml, found $shell_shortcut_count"
close_shortcut_count=$(grep -F -c 'sequence: hotkeyManager.sequenceFor("settings.close")' "$SHELL_QML")
search_shortcut_count=$(grep -F -c 'sequence: "Ctrl+F"' "$SHELL_QML")
[[ "$close_shortcut_count" -eq 1 && "$search_shortcut_count" -eq 1 ]] || fail "expected exactly one close and one Ctrl+F Shortcut, found close=$close_shortcut_count search=$search_shortcut_count"
expect "$SHELL_QML" 'context: Qt.WindowShortcut' "Settings close shortcut is not scoped to its own window"
expect "$SHELL_QML" 'hotkeyManager.sequenceFor("settings.close")' "Settings close binding is missing from its window"
expect "$SHELL_QML" 'HotkeyManager {' "shell does not instantiate the shared hotkey manager"
expect "$POWER_WINDOW" 'context: Qt.WindowShortcut' "Power close shortcut is not scoped to the Power window"
expect "$POWER_WINDOW" 'sequence: root.closeSequence' "Power close shortcut is missing from its own window"
expect "$SHELL_QML" 'settingsHost: settingsWidget' "manager is not connected to Settings"
expect "$SHELL_QML" 'dashboardHost: dashboardPanel' "manager is not connected to Dashboard"
expect "$REGISTRY" 'id: "settings.search.next"' "stable Settings search action ID is missing"
expect "$REGISTRY" 'id: "dashboard.openNotificationHistory"' "stable Dashboard history action ID is missing"
expect "$REGISTRY" 'id: "dashboard.backOrClose"' "stable Dashboard action ID is missing"
expect "$REGISTRY" 'id: "dashboard.toggleCardEditMode"' "stable Dashboard card-edit action ID is missing"
expect "$MANAGER" 'context: Qt.ApplicationShortcut' "local bindings are not scoped to the shell application"

if grep -Eq '^[[:space:]]*Shortcut[[:space:]]*\{' "$SETTINGS"; then
    fail "Settings contains a duplicate component-local Shortcut declaration"
fi
dashboard_shortcut_count=$(grep -Ec '^[[:space:]]*Shortcut[[:space:]]*\{' "$DASHBOARD")
[[ "$dashboard_shortcut_count" -eq 1 ]] || fail "expected one Dashboard-owned WindowShortcut declaration, found $dashboard_shortcut_count"
expect "$DASHBOARD" 'context: Qt.WindowShortcut' "Dashboard Escape is not scoped to the focused Dashboard window"

expect "$MANAGER" 'function activateLauncherTab(index)' "visible-order Launcher tab dispatch disappeared"
expect "$MANAGER" 'root.inLauncherContext()' "Launcher shortcuts are not scoped to the visible Launcher context"
expect "$REGISTRY" 'id: "launcher.tab.1"' "Launcher tab shortcut IDs are missing from the registry"
expect "$REGISTRY" 'id: "launcher.emoji.toggleFavorite"' "Launcher emoji favorite action is missing from the registry"
expect "$REGISTRY" 'id: "launcher.nix.openAddCommand"' "Launcher Nix add action is missing from the registry"
expect "$MANAGER" 'root.activate("launcher.emoji.toggleFavorite")' "emoji favorite action is not centrally dispatched"
expect "$MANAGER" 'root.activate("launcher.nix.openAddCommand")' "Nix add action is not centrally dispatched"
expect "$LAUNCHER" 'Config.launcherVimKeybinds && (event.modifiers & Qt.ControlModifier)' "opt-in Ctrl navigation disappeared"
expect "$LAUNCHER" 'event.key === Qt.Key_R' "contextual Network Ctrl+R handler disappeared"
expect "$LAUNCHER" 'root.clearClipboard()' "Clipboard Ctrl+Delete handler disappeared"
expect "$SHELL_QML" 'target: "launcher"' "Launcher IPC target disappeared"
expect "$SHELL_QML" 'function openWindows(): void' "Launcher IPC entry points changed"

expect "$MANAGER" 'kdeGlobalBindingsReady' "KDE global shortcut registration state is missing"
expect "$MANAGER" 'consumeKdeSignalLine' "KDE global activation signals are not dispatched"
expect "$MANAGER" 'Qt.ApplicationShortcut' "contextual Quickshell fallback shortcuts are missing"
expect "$ROOT/scripts/kde_global_hotkeys.sh" 'setShortcut' "KGlobalAccel registration helper is missing"

printf 'central hotkey inventory and local/KDE dispatch routes: OK (%s ShellRoot Shortcut declarations)\n' "$shortcut_count"
