#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SHELL_QML="$ROOT/shell.qml"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
fail() { printf 'hotkey backend audit: %s\n' "$1" >&2; exit 1; }

# The existing Launcher entry point is available for compositor-native keybinds.
grep -Fq 'target: "launcher"' "$SHELL_QML" || fail "Launcher IPC target is missing"
grep -Fq 'function openWindows(): void' "$SHELL_QML" || fail "Launcher IPC entry points changed"
grep -Fq 'function activateLauncherTab(index)' "$ROOT/components/hotkeys/HotkeyManager.qml" || fail "visible-order Launcher shortcut mapping disappeared"
grep -Fq 'launcherHost.displayedModeTabs' "$ROOT/components/hotkeys/HotkeyManager.qml" || fail "Launcher tab dispatch is not connected to the visible tab model"

MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
BACKEND="$ROOT/scripts/kde_global_hotkeys.sh"
grep -Fq 'kdeSession' "$MANAGER" || fail "KDE session detection is missing"
grep -Fq 'dbus-monitor' "$MANAGER" || fail "KGlobalAccel activation signal monitor is missing"
grep -Fq "bus_call setShortcut 'asaiu'" "$BACKEND" || fail "KGlobalAccel shortcut registration must use the flat single-chord D-Bus signature"
if grep -Fq 'setShortcutKeys' "$BACKEND"; then fail "backend must not hand-serialize nested QKeySequence D-Bus values"; fi
grep -Fq 'SetPresent' "$BACKEND" || fail "KGlobalAccel actions are not reactivated after a manager lifecycle transition"
grep -Fq 'NoAutoloading' "$BACKEND" || fail "profile-owned bindings must override stale KDE-side values"
if grep -Fq 'shortcutKeys ' "$BACKEND"; then fail "backend must not issue redundant read-only shortcut sync queries"; fi
grep -Fq 'FLAGS=6' "$BACKEND" || fail "KGlobalAccel actions are not marked present and active"
if grep -RniE --include='*.qml' --include='*.js' --include='*.sh' \
    'org\.freedesktop\.portal\.GlobalShortcuts|hyprland_global_shortcuts_v1' \
    "$ROOT/components/hotkeys" "$ROOT/scripts/kde_global_hotkeys.sh"; then
    fail "an unrelated portal/Hyprland backend was added to the KDE implementation"
fi

printf 'KDE KGlobalAccel backend and compositor-specific boundary: OK\n'
