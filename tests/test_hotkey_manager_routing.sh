#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const manager = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');
const hotkeysSection = fs.readFileSync(path.join(root, 'components/settings/sections/SettingsHotkeysSection.qml'), 'utf8');
const hotkeyRows = fs.readFileSync(path.join(root, 'components/settings/sections/HotkeyActionRows.qml'), 'utf8');
const shell = fs.readFileSync(path.join(root, 'shell.qml'), 'utf8');
const qmldir = fs.readFileSync(path.join(root, 'qmldir'), 'utf8');
const settings = fs.readFileSync(path.join(root, 'components/settings/SettingsWidget.qml'), 'utf8');
const dashboard = fs.readFileSync(path.join(root, 'components/Dashboard.qml'), 'utf8');
const pageContent = fs.readFileSync(path.join(root, 'components/settings/SettingsPageContent.qml'), 'utf8');
const settingsWidget = fs.readFileSync(path.join(root, 'components/settings/SettingsWidget.qml'), 'utf8');
const ids = ['shell.toggleLauncher', 'shell.openDashboard', 'shell.openSettings', 'shell.toggleDnd',
  ...Array.from({length: 10}, (_, i) => `launcher.tab.${i === 9 ? 0 : i + 1}`),
  'launcher.showApps', 'launcher.emoji.toggleFavorite', 'launcher.nix.openAddCommand',
  'settings.exitMoveMode', 'settings.close',
  'settings.search.next', 'settings.search.previous', 'dashboard.openNotificationHistory', 'dashboard.backOrClose', 'dashboard.toggleCardEditMode'];
for (let i = 0; i < ids.length; i++) {
  const id = ids[i];
  const bindingAccessor = id.startsWith('shell.') ? 'localSequenceFor' : 'sequenceFor';
  assert(manager.includes(`root.${bindingAccessor}("${id}")`), `${id} has a QML Shortcut using the shared binding`);
  assert(manager.includes(`root.activate("${id}")`), `${id} routes through the central dispatcher`);
}
assert(manager.includes('function localSequenceFor(actionId)')
    && manager.includes('HotkeyRegistry.isModifierOnlySequence(sequence) ? "" : sequence'),
  'modifier-only chords must be handled by KDE global registration, not QML Shortcut fallback');
assert(shell.includes('HotkeyManager {') && shell.includes('settingsHost: settingsWidget')
    && shell.includes('dashboardHost: dashboardPanel')
    && shell.includes('launcherHost: launcherLoader.status === Loader.Ready ? launcherLoader.item : null'));
assert(/^import \"\.\.\/\.\.\"$/m.test(manager), 'HotkeyManager imports the project root so the Config singleton is available');
assert(/^import \"\.\.\/\.\.\/\.\.\"$/m.test(hotkeysSection), 'SettingsHotkeysSection imports the project root so the Config singleton is available');
assert(/^singleton Config \d+\.\d+ Config\.qml$/m.test(qmldir), 'the imported root QML module exports Config as a singleton');
assert(!/^[\t ]*Shortcut\s*\{/m.test(settings), 'SettingsWidget has no duplicate shortcuts');
assert(!/^[\t ]*Shortcut\s*\{/m.test(dashboard), 'Dashboard has no duplicate shortcuts');
assert(manager.includes('!shellHost.settingsVisible && !shellHost.settingsMoveMode'), 'shell context has a clear priority boundary');
assert(manager.includes('function inLauncherContext()') && manager.includes('launcherHost.visible'), 'Launcher shortcuts are active only while Launcher is open');
assert(manager.includes('function activateLauncherTab(index)') && manager.includes('launcherHost.displayedModeTabs'), 'tab positions resolve through current visible tab order');
assert(manager.includes('KdeSignalParser.consumeLine') && manager.includes('activateKdeAction(result.actionId)'), 'KDE global actions route through the compatible signal parser');
assert(manager.includes('case "shell.toggleDnd"') && manager.includes('Config.notificationsDoNotDisturb = !Config.notificationsDoNotDisturb') && manager.includes('Settings.save()'), 'global DND action toggles the same persisted configuration as Dashboard');
assert(manager.includes('!(settingsHost && settingsHost.hotkeyCaptureActive)'), 'Settings shortcuts are suspended while a key is being recorded');
assert(manager.includes('function inSettingsCloseContext()')
    && manager.includes('String(settingsHost.settingsSearchQuery || "").trim().length === 0'),
  'Settings Escape must remain available to clear an active search before closing the window');
assert(manager.includes('dashboardHost.historyClearConfirmationPending')
    && manager.includes('dashboardHost.historyGroupDeleteConfirmationPending')
    && manager.includes('dashboardHost.keyboardReorderCardId'),
  'Dashboard Escape must defer to local confirmation and keyboard-reorder handlers');
assert(hotkeysSection.includes('function toggleRecording(actionId)')
    && hotkeysSection.includes('Запись сочетания отменена.')
    && hotkeyRows.includes('root.controller.toggleRecording(modelData.id)'),
  'the active recording can be cancelled without assigning Escape as a shortcut');
assert(pageContent.includes('hotkeysSectionSettingsSection.recordingActionId.length > 0')
    && settingsWidget.includes('settingsPageContent.hotkeyCaptureActive'), 'capture state is exposed from the Settings page to the manager');
assert(manager.includes('case "dashboard.openNotificationHistory"')
    && manager.includes('dashboardHost.historyRequested()'), 'Dashboard history action routes through its existing signal');
assert(manager.includes('case "dashboard.toggleCardEditMode"')
    && manager.includes('dashboardHost.toggleDashboardCardEditMode()'), 'Dashboard card-edit action reuses the existing toggle');
assert(manager.includes('dashboardHost.historyViewActive') && manager.includes('Settings.notifications'),
  'Dashboard history action checks availability and does not fire while history is already open');
assert(manager.includes('dashboardHost.historyViewActive'), 'card-edit shortcut is disabled while history is open');
assert(manager.includes('dashboardHost.historyViewActive = false') && manager.includes('shellHost.dashboardVisible = false'),
  'Dashboard Escape returns from history before closing the panel');
console.log('central hotkey manager routing, focus contexts and legacy removal: PASS');
NODE
