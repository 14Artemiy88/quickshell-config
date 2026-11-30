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
vm.runInNewContext(registrySource + '\nthis.api = { ACTIONS, actionById, actionsForCategory, sequenceFor, setBinding, conflictFor };', context);
const api = context.api;
const emoji = api.actionById('launcher.emoji.toggleFavorite');
const nix = api.actionById('launcher.nix.openAddCommand');
assert(emoji && nix, 'both contextual Launcher actions have stable registry IDs');
assert.strictEqual(emoji.context, 'launcher');
assert.strictEqual(nix.context, 'launcher');
assert.strictEqual(api.sequenceFor({}, emoji.id), 'Ctrl+Shift+F');
assert.strictEqual(api.sequenceFor({}, nix.id), 'Ctrl+Enter');
assert.strictEqual(api.setBinding({}, emoji.id, 'Meta+F').ok, true);
assert.strictEqual(api.setBinding({}, nix.id, 'Meta+Enter').ok, true);
assert.strictEqual(api.setBinding({ [emoji.id]: 'Meta+F' }, nix.id, 'Meta+F').ok, false);
const manager = read('components/hotkeys/HotkeyManager.qml');
const launcher = read('components/launcher/Launcher.qml');
const section = read('components/settings/sections/SettingsHotkeysSection.qml');
const navigation = read('components/settings/SettingsNavigationController.qml');
assert(manager.includes('function inLauncherInputContext(expectedMode)'));
assert(manager.includes('launcherHost.shortcutSearchFieldFocused === true'));
assert(manager.includes('Number(launcherHost.mode) === Number(expectedMode)'));
assert(manager.includes('launcherHost.toggleCurrentLauncherEmojiFavorite()'));
assert(manager.includes('launcherHost.openNixAddCommand()'));
assert(manager.includes('onActivated: root.activate("launcher.emoji.toggleFavorite")'));
assert(manager.includes('onActivated: root.activate("launcher.nix.openAddCommand")'));
assert(launcher.includes('readonly property bool shortcutSearchFieldFocused: searchField.activeFocus'));
assert(!launcher.includes('event.key === Qt.Key_F'), 'emoji shortcut no longer duplicates local keyboard handling');
assert(!launcher.includes('root.openNixAddCommand()'), 'Nix Ctrl+Enter is owned by the shared manager');
assert(navigation.includes('\"launcher.emoji.toggleFavorite\", \"launcher.nix.openAddCommand\"'),
  'both actions are included in the Launcher subtab dirty/Save scope');
console.log('Launcher contextual hotkeys: stable IDs, defaults, focus/mode gates, conflicts and profile scope: PASS');
NODE
