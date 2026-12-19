#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"
WINDOW="$ROOT/components/PowerWindow.qml"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
DASHBOARD="$ROOT/components/Dashboard.qml"

# Every shell surface transition must have one clear owner. Power Window may
# overlay Settings, but it must yield to Dashboard/Launcher and release input
# immediately when another surface takes ownership.
qsw_assert_section_contains "$SHELL_QML" 'function showPowerWindow()' 'function togglePowerWindow()' 'hideLauncherSurface()' 'Opening Power Window dismisses the active Launcher'
qsw_assert_section_contains "$SHELL_QML" 'function showPowerWindow()' 'function togglePowerWindow()' 'dashboardVisible = false' 'Opening Power Window dismisses Dashboard'
qsw_assert_section_not_contains "$SHELL_QML" 'function showPowerWindow()' 'function togglePowerWindow()' 'settingsVisible = false' 'Opening Power Window preserves Settings underneath'
qsw_assert_section_contains "$SHELL_QML" 'function showDashboard()' 'function showLauncherMode(modeName)' 'powerWindowVisible = false' 'Dashboard takes ownership from Power Window'
qsw_assert_section_contains "$SHELL_QML" 'function showDashboard()' 'function showLauncherMode(modeName)' 'dashboardVisible = true' 'Dashboard becomes the active overlay'
qsw_assert_section_not_contains "$SHELL_QML" 'function showDashboard()' 'function showLauncherMode(modeName)' 'settingsVisible = false' 'Dashboard preserves Settings underneath'
qsw_assert_section_contains "$SHELL_QML" 'function showLauncherMode(modeName)' 'function toggleLauncher()' 'powerWindowVisible = false' 'Launcher takes ownership from Power Window'
qsw_assert_section_contains "$SHELL_QML" 'function showLauncherMode(modeName)' 'function toggleLauncher()' 'dashboardVisible = false' 'Launcher takes ownership from Dashboard'
qsw_assert_section_not_contains "$SHELL_QML" 'function showLauncherMode(modeName)' 'function toggleLauncher()' 'settingsVisible = false' 'Launcher preserves Settings underneath'
qsw_assert_section_contains "$SHELL_QML" 'function showSettings()' 'function toggleSettings()' 'powerWindowVisible = false' 'Settings takes ownership from Power Window'
qsw_assert_section_contains "$SHELL_QML" 'function showSettings()' 'function toggleSettings()' 'dashboardVisible = false' 'Settings takes ownership from Dashboard'
qsw_assert_section_contains "$SHELL_QML" 'function showSettings()' 'function toggleSettings()' 'settingsVisible = true' 'Settings becomes the active surface'

# Wayland layer/input ownership: the power surface gets exclusive focus only
# while open; its mask and focus are released as close animation starts.
qsw_assert_contains "$WINDOW" 'WlrLayershell.layer: root.layoutEditMode ? WlrLayer.Top : WlrLayer.Overlay' 'Power Window uses the overlay layer and rises above the shell while editing its layout'
qsw_assert_contains "$WINDOW" 'WlrLayershell.keyboardFocus: root.open && !root.layoutEditMode ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None' 'Exclusive keyboard focus is limited to the open non-editing state'
qsw_assert_contains "$WINDOW" 'mask: Region { item: root.layoutEditMode ? powerWindowEditInputRegion : (root.open ? inputSurface : null) }' 'Power Window switches between the editing input region and its open-state input mask'
qsw_assert_contains "$WINDOW" 'focusable: root.open && !root.layoutEditMode' 'Power Window releases keyboard focus while editing and at close start'
qsw_assert_contains "$WINDOW" 'onOpenChanged:' 'Power Window handles open/close lifecycle changes'
qsw_assert_contains "$WINDOW" 'root.pendingAction = ""' 'Closing or reopening clears stale destructive confirmation'
qsw_assert_contains "$WINDOW" 'root.setSelectedActionIndex(-1)' 'Opening/closing resets transient action selection'
qsw_assert_contains "$WINDOW" 'root.reconcileSelectedAction()' 'Live action changes retain stable selection identity'
qsw_assert_contains "$WINDOW" 'if (root.pendingAction !== "" && !root.actionById(root.pendingAction))' 'Disabling a pending action cancels its confirmation'
qsw_assert_contains "$WINDOW" 'closeWindowTimer.restart()' 'Close animation keeps the panel rendered until completion'
qsw_assert_contains "$WINDOW" 'if (root.open) return' 'Reopening cancels a stale close-timer release'

# Keyboard routing is mutually scoped: shell shortcuts remain available to
# move between surfaces, while surface-local shortcuts only act in their owner.
qsw_assert_contains "$MANAGER" 'function inShellContext()' 'Shell routing context exists for surface switching'
qsw_assert_contains "$MANAGER" 'function inPowerWindowContext()' 'Power Window has its own shortcut context'
qsw_assert_contains "$MANAGER" 'function inDashboardContext()' 'Dashboard shortcut context exists'
qsw_assert_contains "$MANAGER" 'function inLauncherContext()' 'Launcher shortcut context exists'
qsw_assert_contains "$MANAGER" 'function inSettingsContext()' 'Settings shortcut context exists'
qsw_assert_section_contains "$MANAGER" 'function inPowerWindowContext()' 'function inDashboardContext()' 'shellHost.powerWindowVisible === true' 'Power-only shortcuts require Power Window to be active'
qsw_assert_section_contains "$MANAGER" 'function inDashboardContext()' 'function inLauncherContext()' 'shellHost.powerWindowVisible' 'Dashboard shortcuts are disabled while Power Window is active'
qsw_assert_section_contains "$MANAGER" 'function inLauncherContext()' 'function inLauncherInputContext(expectedMode)' 'shellHost.powerWindowVisible' 'Launcher shortcuts are disabled while Power Window is active'
qsw_assert_section_contains "$MANAGER" 'function inSettingsContext()' 'function inSettingsCloseContext()' 'shellHost.powerWindowVisible' 'Settings shortcuts yield while Power Window is active'
qsw_assert_section_contains "$MANAGER" 'case "powerWindow.close"' 'case "launcher.showApps"' 'if (inPowerWindowContext())' 'Power close shortcut only closes its own surface'

for file in "$SHELL_QML" "$WINDOW" "$MANAGER" "$DASHBOARD"; do
  qsw_assert_delimiter_balance "$file" "Surface transition delimiter balance: ${file#$ROOT/}"
done
printf 'Power Window shell surface transition matrix and ownership: PASS\n'
