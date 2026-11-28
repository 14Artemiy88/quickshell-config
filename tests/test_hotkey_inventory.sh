#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SHELL_QML="$ROOT/shell.qml"
SETTINGS="$ROOT/components/settings/SettingsWidget.qml"
DASHBOARD="$ROOT/components/Dashboard.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"

fail() { printf 'hotkey inventory: %s\n' "$1" >&2; exit 1; }
expect() {
    local file="$1" needle="$2" description="$3"
    grep -Fq -- "$needle" "$file" || fail "$description"
}

# Six app-scoped Qt Shortcut objects are documented: shell (1), Settings (3), Dashboard (2).
shortcut_count=0
while IFS= read -r count; do
    shortcut_count=$((shortcut_count + count))
done < <(grep -hEc '^[[:space:]]*Shortcut[[:space:]]*\{' "$SHELL_QML" "$SETTINGS" "$DASHBOARD")
[[ "$shortcut_count" -eq 6 ]] || fail "expected 6 Qt Shortcut declarations, found $shortcut_count"

expect "$SHELL_QML" 'sequence: "Esc"' "shell move-mode Escape binding disappeared"
expect "$SETTINGS" 'sequence: "F3"' "Settings next-match binding disappeared"
expect "$SETTINGS" 'sequence: "Shift+F3"' "Settings previous-match binding disappeared"
expect "$DASHBOARD" 'enabled: root.open && root.historyViewActive' "Dashboard history Escape guard disappeared"
expect "$DASHBOARD" 'enabled: root.open && !root.historyViewActive' "Dashboard close Escape guard disappeared"

expect "$LAUNCHER" 'root.setMode(root.displayedModeTabs[shortcutIndex].mode)' "visible-order Alt-number tab selection disappeared"
expect "$LAUNCHER" 'Config.launcherVimKeybinds && (event.modifiers & Qt.ControlModifier)' "opt-in Ctrl navigation disappeared"
expect "$LAUNCHER" 'event.key === Qt.Key_R' "contextual Network Ctrl+R handler disappeared"
expect "$LAUNCHER" 'root.clearClipboard()' "Clipboard Ctrl+Delete handler disappeared"
expect "$SHELL_QML" 'target: "launcher"' "Launcher IPC target disappeared"
expect "$SHELL_QML" 'function openWindows(): void' "Launcher IPC entry points changed"

# No compositor/system-global shortcut registration API is currently wired by the project.
if grep -RniE --include='*.qml' --include='*.js' --include='*.sh' \
    'KGlobalAccel|org\.kde\.kglobalaccel|GlobalShortcut|registerGlobalShortcut' \
    "$ROOT/components" "$ROOT/shell.qml"; then
    fail "global shortcut backend code appeared; update the backend audit"
fi

printf 'hotkey inventory and backend boundary audit: OK (%s Qt Shortcut objects)\n' "$shortcut_count"
