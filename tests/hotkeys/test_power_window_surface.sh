#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WINDOW="$ROOT/components/PowerWindow.qml"
SHELL_QML="$ROOT/shell.qml"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
REGISTRY="$ROOT/js/hotkeys/HotkeyRegistry.js"
BACKEND="$ROOT/scripts/kde_global_hotkeys.sh"
SECTION="$ROOT/components/settings/sections/SettingsHotkeysSection.qml"

qsw_assert_contains "$SHELL_QML" 'property bool powerWindowVisible: false' 'Shell owns Power window visibility'
qsw_assert_contains "$SHELL_QML" 'function showPowerWindow()' 'Power window has a dedicated show route'
qsw_assert_contains "$SHELL_QML" 'function togglePowerWindow()' 'Power window has a dedicated toggle route'
qsw_assert_contains "$SHELL_QML" 'PowerWindow {' 'Shell mounts an independent Power window'
qsw_assert_contains "$SHELL_QML" 'layoutEditMode: Settings.powerWindow && shell.layoutEditMode' 'Power Window receives the shared Smart Editing mode'
qsw_assert_contains "$SHELL_QML" 'layoutEditor: moduleLayoutEditorWindow' 'Power Window uses the shared module-layout editor'
qsw_assert_contains "$SHELL_QML" 'closeSequence: hotkeyManager.sequenceFor("powerWindow.close")' 'Power window receives the configured close shortcut'
qsw_assert_contains "$SHELL_QML" 'target: "power"' 'Power window has an IPC endpoint'
qsw_assert_contains "$SHELL_QML" '(shell.dashboardVisible || shell.powerWindowVisible) ? WlrLayer.Top' 'Settings is lowered below Power window'

for fragment in \
  'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.targetScreen)' \
  'WlrLayershell.layer: root.layoutEditMode ? WlrLayer.Top : WlrLayer.Overlay' \
  'WlrLayershell.keyboardFocus: root.open && !root.layoutEditMode ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None' \
  'sequence: root.closeSequence' \
  'context: Qt.WindowShortcut' \
  'enabled: root.open && root.closeSequence.length > 0' \
  'onActivated: root.closeRequested()' \
  'id: "lock"' 'command: ["loginctl", "lock-session"]' \
  'id: "suspend"' 'command: ["systemctl", "suspend"]' \
  'id: "reboot"' 'command: ["systemctl", "reboot"]' \
  'id: "poweroff"' 'command: ["systemctl", "poweroff"]' \
  'root.pendingAction = action.id' 'root.executeAction(root.pendingAction)' \
  'Quickshell.execDetached(action.command)' 'root.closeRequested()'; do
  qsw_assert_contains "$WINDOW" "$fragment" "Power window contract: $fragment"
done
qsw_assert_contains "$WINDOW" 'readonly property var allActions: [' 'Power window keeps a stable action definition catalog'
qsw_assert_contains "$WINDOW" 'PowerWindowActions.visibleActions(' 'Power window filters and orders actions from profile preferences'
qsw_assert_contains "$WINDOW" 'readonly property bool moduleEnabled: Settings.powerWindow !== false' 'Power Window is controlled by its Modules enable switch'
qsw_assert_contains "$WINDOW" 'Settings.moduleBlurEnabled.powerWindow === true' 'Power Window uses the Modules blur setting'
qsw_assert_contains "$WINDOW" 'Settings.moduleBackgrounds.powerWindow !== false' 'Power Window uses the Modules background setting'
qsw_assert_contains "$WINDOW" 'Settings.moduleFrames.powerWindow !== false' 'Power Window uses the Modules frame setting'
qsw_assert_contains "$WINDOW" 'Settings.geometry.powerWindow' 'Power Window reads persisted module geometry'
qsw_assert_contains "$WINDOW" '"powerWindow", monitorName,' 'Smart Editing persists Power Window position and monitor'
qsw_assert_contains "$WINDOW" 'layoutEditor.beginProxyDrag(' 'Power Window participates in Smart Editing proxy dragging'
qsw_assert_contains "$WINDOW" 'root.layoutEditMode ? WlrLayer.Top : WlrLayer.Overlay' 'Power Window rises above settings while Smart Editing is active'
qsw_assert_contains "$WINDOW" 'Config.powerWindowEnabledActions' 'Power window reads the enabled action set'
qsw_assert_contains "$WINDOW" 'Config.powerWindowActionOrder' 'Power window reads the configured action order'
qsw_assert_contains "$WINDOW" 'var itemsInRow = Math.min(columns, count - row * columns)' 'Arrow navigation adapts to filtered action rows'
qsw_assert_contains "$WINDOW" 'width: root.resolvedPanelWidth(parent.width)' 'Power panel has a bounded compact width'
qsw_assert_contains "$WINDOW" 'id: actionsGrid' 'Power action grid has a stable layout identity'
qsw_assert_contains "$WINDOW" 'columns: PowerWindowActions.gridColumns(root.actions.length)' 'Power action grid selects a compact column count for one-to-four actions'
qsw_assert_contains "$WINDOW" 'Layout.minimumWidth: 0' 'Power action cards can shrink below their style implicit width'
qsw_assert_contains "$WINDOW" 'Layout.preferredWidth: PowerWindowActions.cardPreferredWidth(panel.width, root.actions.length)' 'Power action cards use a stable panel-based width'
qsw_assert_contains "$WINDOW" 'Layout.maximumWidth: PowerWindowActions.cardPreferredWidth(panel.width, root.actions.length)' 'Power action cards cannot overflow their grid columns'
qsw_assert_contains "$WINDOW" 'property string closeSequence: "Esc"' 'Power window has a local default close shortcut'
qsw_assert_contains "$WINDOW" 'anchors.top: panel.top' 'Power close button is anchored to the upper-right panel corner'
qsw_assert_contains "$WINDOW" 'anchors.right: panel.right' 'Power close button is anchored to the panel right edge'
qsw_assert_contains "$WINDOW" 'anchors.topMargin: 12' 'Power close button has an upper-corner inset'
qsw_assert_contains "$WINDOW" 'anchors.rightMargin: 12' 'Power close button has a right-corner inset'
qsw_assert_contains "$WINDOW" 'property int selectedActionIndex: -1' 'Power window opens without a selected action'
qsw_assert_contains "$WINDOW" 'focus: root.open' 'Power window owns a keyboard navigation focus target'
qsw_assert_contains "$WINDOW" 'function moveActionSelection(direction)' 'Power actions support grid navigation'
qsw_assert_contains "$WINDOW" 'function handleNavigationKey(event)' 'Power window routes keyboard navigation'
for key in 'Qt.Key_Left' 'Qt.Key_Right' 'Qt.Key_Up' 'Qt.Key_Down' 'Qt.Key_Return' 'Qt.Key_Enter' 'Qt.Key_Space'; do
  qsw_assert_contains "$WINDOW" "$key" "Power window keyboard navigation supports $key"
done
qsw_assert_contains "$WINDOW" '← ↑ ↓ → — выбор · Enter — действие · Esc — закрыть окно' 'Power window displays keyboard navigation hints'
qsw_assert_contains "$WINDOW" 'root.selectedActionIndex = -1' 'Opening Power resets action selection'
qsw_assert_not_contains "$WINDOW" 'if (index === 0) forceActiveFocus()' 'Power window does not auto-select its first action'
qsw_assert_contains "$WINDOW" 'focusPolicy: Qt.NoFocus' 'Action cards do not steal the navigation focus target'
qsw_assert_contains "$WINDOW" 'implicitWidth: 0' 'Power action content does not force an oversized implicit button width'
qsw_assert_not_contains "$WINDOW" 'width: actionButton.width - 24' 'Power action labels do not create a circular implicit-width dependency'
qsw_assert_contains "$WINDOW" 'elide: Text.ElideRight' 'Long action labels stay inside the card width'
qsw_assert_contains "$WINDOW" 'Layout.preferredHeight: 108' 'Power action cards use a fixed compact height'
qsw_assert_contains "$WINDOW" 'Layout.maximumHeight: 108' 'Power action cards cannot expand to fill the window'
qsw_assert_not_contains "$WINDOW" 'Layout.fillHeight: true' 'Power action grid and cards do not stretch vertically'
qsw_assert_contains "$WINDOW" 'import "../js/dashboard/DashboardAnimation.js" as DashboardAnimation' 'Power Window reuses Dashboard visibility animation helpers'
qsw_assert_contains "$WINDOW" 'DashboardAnimation.geometryReady(' 'Power Window waits for stable monitor geometry before animating'
qsw_assert_contains "$WINDOW" 'DashboardAnimation.hiddenX(' 'Power Window uses the shared Dashboard horizontal transition'
qsw_assert_contains "$WINDOW" 'DashboardAnimation.hiddenY(' 'Power Window uses the shared Dashboard vertical transition'
qsw_assert_contains "$WINDOW" 'root.open || root.keepPanelDuringClose || root.layoutEditMode' 'Power layer remains alive for close animation and Smart Editing'
qsw_assert_contains "$WINDOW" 'interval: root.visibilityAnimationDuration + 24' 'Power layer close timer follows the shared animation duration'
qsw_assert_contains "$WINDOW" 'root.keepPanelDuringClose = false' 'Power layer is released after the close transition'
qsw_assert_contains "$WINDOW" 'PowerWindowActions.panelHeight(root.actions.length, root.pendingAction !== "")' 'Power panel height adapts to the number of actions and confirmation state'
qsw_assert_contains "$WINDOW" 'PowerWindowActions.isCenteredGridItem(' 'Single and odd-count action rows are centered'
qsw_assert_contains "$WINDOW" 'Layout.columnSpan: PowerWindowActions.gridColumnSpan(root.actions.length, index)' 'Last odd action is centered across the final row'
qsw_assert_contains "$WINDOW" 'root.executeAction(root.pendingAction)' 'Enter confirms a pending system action'
qsw_assert_contains "$WINDOW" 'if (action.confirm && root.pendingAction !== action.id) return' 'Destructive actions cannot execute without their matching confirmation'
qsw_assert_contains "$WINDOW" 'onActionsChanged:' 'Visible-action changes invalidate stale keyboard selection and confirmations'
qsw_assert_delimiter_balance "$WINDOW" 'Power window QML delimiter balance'
qsw_assert_contains "$REGISTRY" 'id: "shell.togglePowerWindow"' 'Power window global hotkey identity'
qsw_assert_contains "$REGISTRY" 'id: "powerWindow.close"' 'Power window Escape identity'
qsw_assert_contains "$MANAGER" 'case "shell.togglePowerWindow"' 'Global dispatcher routes Power window'
qsw_assert_contains "$MANAGER" 'case "powerWindow.close"' 'Context dispatcher closes Power window'
qsw_assert_not_contains "$MANAGER" 'sequence: root.sequenceFor("powerWindow.close")' 'Power close shortcut is not duplicated at the ShellRoot level'
qsw_assert_contains "$MANAGER" 'toggle_power_window' 'KDE action ID maps to Power window'
qsw_assert_contains "$BACKEND" 'toggle_power_window|Открыть или скрыть окно питания' 'KDE backend declares Power action'
qsw_assert_contains "$SECTION" 'actionIds: ["shell.togglePowerWindow", "powerWindow.close"]' 'Power hotkeys are editable in Settings'

# Cross-surface lifecycle: Power overlays Settings without closing it, and
# Dashboard/Settings take ownership cleanly when opened afterwards.
qsw_assert_section_contains "$SHELL_QML" 'function showPowerWindow()' 'function togglePowerWindow()' 'hideLauncherSurface()' 'Power Window hides an active Launcher before opening'
qsw_assert_section_contains "$SHELL_QML" 'function showPowerWindow()' 'function togglePowerWindow()' 'powerWindowVisible = true' 'Power Window opens through Shell state'
qsw_assert_section_not_contains "$SHELL_QML" 'function showPowerWindow()' 'function togglePowerWindow()' 'settingsVisible = false' 'Opening Power Window does not close Settings'
qsw_assert_section_contains "$SHELL_QML" 'function showDashboard()' 'function showLauncherMode(modeName)' 'powerWindowVisible = false' 'Dashboard takes over from Power Window'
qsw_assert_section_not_contains "$SHELL_QML" 'function showDashboard()' 'function showLauncherMode(modeName)' 'settingsVisible = false' 'Opening Dashboard preserves Settings underneath'
qsw_assert_section_contains "$SHELL_QML" 'function showSettings()' 'function toggleSettings()' 'powerWindowVisible = false' 'Opening Settings closes the Power Window'
qsw_assert_section_contains "$SHELL_QML" 'function showSettings()' 'function toggleSettings()' 'settingsVisible = true' 'Opening Settings activates its surface'
qsw_assert_contains "$SHELL_QML" 'normalWlrLayer: (shell.dashboardVisible || shell.powerWindowVisible) ? WlrLayer.Top' 'Settings is lowered below Dashboard and Power Window overlays'
qsw_assert_contains "$WINDOW" 'mask: Region { item: root.layoutEditMode ? powerWindowEditInputRegion : (root.open ? inputSurface : null) }' 'Power Window scopes its input mask to the open panel or Smart Editing target'
qsw_assert_contains "$WINDOW" 'focusable: root.open && !root.layoutEditMode' 'Power Window releases keyboard focus during Smart Editing and on close'

printf 'Power window surface, confirmation flow and global hotkey integration: PASS\n'

# The module overview is the canonical control surface for Power Window; the
# existing dedicated page remains in General for action ordering and animation.
META="$ROOT/js/settings/SettingsMetadata.js"
SETTINGS="$ROOT/Settings.qml"
MODULES="$ROOT/components/settings/sections/SettingsModulesSection.qml"
SCOPE="$ROOT/js/settings/SettingsScopeRegistry.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
qsw_assert_contains "$META" 'powerWindow' 'Power Window appears in the shared module catalog and defaults'
qsw_assert_contains "$META" '"powerWindow":[-999999,-999999,560,0]' 'Power Window has centered default geometry'
qsw_assert_contains "$SETTINGS" 'property bool powerWindow: true' 'Power Window has an independent module enable property'
qsw_assert_contains "$MODULES" 'model: settings.moduleNames' 'Power Window row is rendered by the shared Modules table'
qsw_assert_contains "$MODULES" 'modulesSection.writePowerWindowGeometry(index, n)' 'Power Window geometry fields persist X/Y/width/height'
qsw_assert_contains "$MODULES" 'checked: settings.moduleBlurEnabled[moduleRow.moduleName] === true' 'Power Window exposes the shared blur toggle'
qsw_assert_contains "$SCOPE" '"moduleFrames", "moduleBackgrounds", "moduleBlurEnabled", "moduleMonitors", "geometry"' 'Power Window row participates in scoped profile save/reset'
qsw_assert_contains "$PERSIST" 'modules[owner.moduleNames[i]] = owner[owner.moduleNames[i]]' 'Power Window enabled state is included in profile persistence'
qsw_assert_contains "$MODULES" 'settings[moduleRow.moduleName] = checked' 'Power Window can be enabled and disabled from the Modules row'
qsw_assert_contains "$MODULES" 'model: ["X", "Y", "Width", "Height"]' 'Power Window exposes independent position and size fields'
qsw_assert_contains "$MODULES" 'return hasConfiguredHeight ? Math.round(height) : 0' 'Power Window height field exposes automatic height as zero'
qsw_assert_contains "$MODULES" 'if (!isFinite(screenWidth) || screenWidth <= 0) screenWidth = 1920' 'Power Window geometry editor tolerates screens during topology recovery'
qsw_assert_contains "$MODULES" 'settings.moduleFrames[moduleRow.moduleName] !== false' 'Power Window has an independent frame toggle'
qsw_assert_contains "$MODULES" 'settings.moduleBackgrounds[moduleRow.moduleName] !== false' 'Power Window has an independent background toggle'
qsw_assert_contains "$MODULES" 'host.profileController.saveScope("moduleRow", moduleRow.moduleName)' 'Power Window row can be saved to the active profile'
qsw_assert_contains "$MODULES" 'settings.resetModuleRow(moduleRow.moduleName)' 'Power Window row can be reset independently'
qsw_assert_contains "$MODULES" 'включая Dashboard, Launcher, Bar и Окно питания, мышью.' 'Smart Editing help explicitly includes Power Window and Bar'
qsw_assert_section_contains "$SHELL_QML" 'function togglePowerWindow()' 'Connections {' 'if (!Settings.powerWindow) return' 'Disabled Power Window cannot be opened through the Shell toggle'
qsw_assert_contains "$SHELL_QML" 'function onPowerWindowChanged()' 'Disabling Power Window closes an already open surface'
qsw_assert_contains "$ROOT/js/settings/SettingsPageRegistry.js" 'id: "powerWindow", defaultLabel: "Окно питания", groupId: "general"' 'Existing detailed Power Window page remains in its original navigation group'
