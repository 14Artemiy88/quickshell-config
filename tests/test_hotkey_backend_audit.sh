#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SHELL_QML="$ROOT/shell.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
fail() { printf 'hotkey backend audit: %s\n' "$1" >&2; exit 1; }

# The existing Launcher entry point is available for compositor-native keybinds.
grep -Fq 'target: "launcher"' "$SHELL_QML" || fail "Launcher IPC target is missing"
grep -Fq 'function openWindows(): void' "$SHELL_QML" || fail "Launcher IPC entry points changed"
grep -Fq 'root.setMode(root.displayedModeTabs[shortcutIndex].mode)' "$LAUNCHER" || fail "visible-order Launcher shortcut mapping disappeared"

# No compositor/system-global shortcut registration API is currently wired by the project.
if grep -RniE --include='*.qml' --include='*.js' --include='*.sh' \
    'KGlobalAccel|org\.kde\.kglobalaccel|GlobalShortcut|registerGlobalShortcut|org\.freedesktop\.portal\.GlobalShortcuts' \
    "$ROOT/components" "$SHELL_QML"; then
    fail "global shortcut backend code appeared without a dedicated implementation"
fi

printf 'Niri / KDE / XDG global shortcut backend boundary: OK\n'
