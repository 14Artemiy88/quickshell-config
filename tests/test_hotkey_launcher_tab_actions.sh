#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const root = process.argv[2];
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
const registrySource = read('js/hotkeys/HotkeyRegistry.js').replace(/^\.pragma library\s*$/gm, '');
const context = {};
vm.runInNewContext(registrySource + '\nthis.api = { ACTIONS, actionsForCategory, sequenceFor, setBinding, conflictFor };', context);
const api = context.api;
const launcherActions = api.actionsForCategory('Лаунчер');
assert.strictEqual(launcherActions.length, 14, 'Launcher tab also includes the global action that opens it');
for (const digit of '1234567890') {
  const action = launcherActions.find(x => x.id === `launcher.tab.${digit}`);
  assert(action, `stable tab action ${digit} exists`);
  assert.strictEqual(api.sequenceFor({}, action.id), `Alt+${digit}`);
}
assert.strictEqual(api.sequenceFor({}, 'launcher.showApps'), 'Ctrl+0');
const overlapBinding = api.setBinding({}, 'launcher.tab.1', 'Meta+Z');
assert.strictEqual(overlapBinding.ok, true);
assert.strictEqual(api.setBinding(overlapBinding.bindings, 'shell.openDashboard', 'Meta+Z').ok, false,
  'shell and Launcher shortcuts must not collide while the Launcher is open');
const manager = read('components/hotkeys/HotkeyManager.qml');
const shell = read('shell.qml');
const launcher = read('components/launcher/Launcher.qml');
const page = read('components/settings/sections/SettingsHotkeysSection.qml');
const actionRows = read('components/settings/sections/HotkeyActionRows.qml');
assert(shell.includes('launcherHost: launcherLoader.status === Loader.Ready ? launcherLoader.item : null'));
assert(manager.includes('function inLauncherContext()') && manager.includes('launcherHost.visible'));
assert(manager.includes('function activateLauncherTab(index)') && manager.includes('launcherHost.displayedModeTabs'));
assert(manager.includes('root.activate("launcher.tab.1")') && manager.includes('root.activate("launcher.tab.0")'));
assert(manager.includes('root.activate("launcher.showApps")'));
assert(manager.includes('enabled: root.sequenceFor("launcher.tab.1").length > 0 && root.inLauncherContext()'));
assert(page.includes('actionIds: [') && actionRows.includes('HotkeyRegistry.actionsForIds(root.actionIds)'));
assert(page.includes('heading: "Открытие Лаунчера"') && page.includes('heading: "Переключение вкладок"') && page.includes('heading: "Действия поиска"'));
assert(!launcher.includes('var shortcutIndex = -1'), 'tab dispatch is no longer duplicated in the Launcher Keys handlers');
assert(!launcher.includes('root.setMode(root.displayedModeTabs[shortcutIndex].mode)'));
assert(api.sequenceFor({}, 'launcher.emoji.toggleFavorite') === 'Ctrl+Shift+F');
assert(api.sequenceFor({}, 'launcher.nix.openAddCommand') === 'Ctrl+Enter');
assert(manager.includes('function inLauncherInputContext(expectedMode)'));
assert(manager.includes('root.activate("launcher.emoji.toggleFavorite")'));
assert(manager.includes('root.activate("launcher.nix.openAddCommand")'));
assert(manager.includes('launcherHost.shortcutSearchFieldFocused === true'));
assert(launcher.includes('readonly property bool shortcutSearchFieldFocused: searchField.activeFocus'));
assert(!launcher.includes('event.key === Qt.Key_F') && !launcher.includes('root.openNixAddCommand()'),
  'Ctrl+Shift+F and Ctrl+Enter no longer have duplicate direct Key handlers');
assert(manager.includes('launcher.emoji.toggleFavorite') && manager.includes('launcher.nix.openAddCommand'), 'both Launcher context actions remain registered in the manager');
assert(actionRows.includes('HotkeyRegistry.actionsForIds(root.actionIds)'), 'Launcher actions remain supplied by the shared registry-backed row component');
console.log('Launcher tab shortcuts: registry, editable defaults, active context and centralized dispatch: PASS');
NODE
