#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const vm = require('vm');
const path = require('path');
const root = process.argv[2];
const source = fs.readFileSync(path.join(root, 'js/hotkeys/HotkeyRegistry.js'), 'utf8')
  .replace(/^\.pragma library\s*$/gm, '');
const context = {};
vm.runInNewContext(source + '\nthis.api = { ACTIONS, actionById, normalizeSequence, normalizeBindings, sequenceFor, conflictFor, setBinding, resetBinding, sequenceFromKeyEvent, qtCombinedKeyCode, actionsForCategory, isModifierOnlySequence, normalizeModifierSequence, modifierNameFromKeyEvent };', context);
const api = context.api;
assert.strictEqual(api.ACTIONS.length, 24, 'registry exposes shell, Launcher, Settings and Dashboard actions');
assert.strictEqual(new Set(api.ACTIONS.map(x => x.id)).size, 24, 'stable action IDs are unique');
assert.strictEqual(api.sequenceFor({}, 'settings.close'), 'Esc');
assert.strictEqual(api.sequenceFor({}, 'settings.search.next'), 'F3');
assert.strictEqual(api.sequenceFor({}, 'settings.search.previous'), 'Shift+F3');
assert.strictEqual(api.sequenceFor({}, 'shell.toggleLauncher'), '', 'new global-in-shell actions are unbound by default');
assert.strictEqual(api.normalizeSequence('control+shift+f3'), 'Ctrl+Shift+F3');
assert.strictEqual(api.normalizeSequence('super+alt+x'), 'Alt+Meta+X');
assert.strictEqual(api.normalizeSequence('a'), '', 'bare letters may not steal text input');
assert.strictEqual(api.normalizeSequence('Ctrl+'), '');
assert.strictEqual(api.normalizeSequence('Ctrl+F99'), '');
assert.strictEqual(api.sequenceFromKeyEvent(65, 0x06000000), 'Ctrl+Shift+A');
assert.strictEqual(api.sequenceFromKeyEvent(0x01000032, 0), 'F3');
assert.strictEqual(api.sequenceFromKeyEvent(0x01000000, 0), 'Esc');
assert.strictEqual(api.sequenceFromKeyEvent(0x20, 0x10000000), 'Meta+Space', 'Meta+Space can be captured when KDE does not consume it');
assert.strictEqual(api.sequenceFromKeyEvent(90, 0x18000000), 'Alt+Meta+Z', 'multiple modifiers are retained in the recorded chord');
assert.strictEqual(api.qtCombinedKeyCode('Meta+Z'), 0x1000005A, 'Qt combined key code matches KGlobalAccel representation');
assert.strictEqual(api.qtCombinedKeyCode('Meta+Space'), 0x10000020, 'Meta+Space is translated to the Qt combined key value');
assert.strictEqual(api.qtCombinedKeyCode('Alt+Meta+Z'), 0x1800005A, 'multiple modifiers are encoded without loss');
assert.strictEqual(api.normalizeSequence('Meta+Alt'), 'Alt+Meta', 'modifier-only Meta+Alt is canonicalized');
assert.strictEqual(api.normalizeSequence('Ctrl+Meta'), 'Ctrl+Meta', 'modifier-only Ctrl+Meta is canonicalized');
assert.strictEqual(api.normalizeSequence('Meta'), '', 'a single modifier remains disallowed');
assert.strictEqual(api.qtCombinedKeyCode('Meta+Alt'), 0x18000000, 'modifier-only Meta+Alt is encoded as modifier bits');
assert.strictEqual(api.qtCombinedKeyCode('Ctrl+Meta'), 0x14000000, 'modifier-only Ctrl+Meta is encoded as modifier bits');
assert.strictEqual(api.normalizeModifierSequence(['Meta', 'Alt']), 'Alt+Meta');
assert.strictEqual(api.normalizeModifierSequence(['Ctrl']), '', 'one modifier cannot form a modifier-only chord');
assert.strictEqual(api.modifierNameFromKeyEvent(0x01000021), 'Ctrl');
assert.strictEqual(api.modifierNameFromKeyEvent(0x01000023), 'Alt');
assert.strictEqual(api.modifierNameFromKeyEvent(0x01000022), 'Meta');
assert.strictEqual(api.conflictFor({}, 'settings.exitMoveMode', 'Esc'), null,
  'the same key may be used in mutually exclusive Settings move-mode and normal contexts');
assert.strictEqual(api.conflictFor({}, 'dashboard.backOrClose', 'Esc'), null,
  'Dashboard may reuse Escape because its context is mutually exclusive with Settings');
assert.ok(api.conflictFor({}, 'settings.search.previous', 'F3'),
  'overlapping Settings actions may not share the same sequence');
let updated = api.setBinding({}, 'shell.toggleLauncher', 'Meta+Alt');
assert.strictEqual(updated.ok, true, 'shell-level actions accept modifier-only global chords');
assert.strictEqual(api.sequenceFor(updated.bindings, 'shell.toggleLauncher'), 'Alt+Meta');
assert.strictEqual(api.setBinding(updated.bindings, 'shell.openDashboard', 'Meta+Alt').ok, false,
  'modifier-only chords still conflict within the shared shell context');
assert.strictEqual(api.setBinding({}, 'settings.close', 'Ctrl+Meta').ok, false,
  'modifier-only chords are limited to globally registered shell actions');
updated = api.setBinding({}, 'shell.toggleLauncher', 'ctrl+space');
assert.strictEqual(updated.ok, true);
assert.strictEqual(api.sequenceFor(updated.bindings, 'shell.toggleLauncher'), 'Ctrl+Space');
updated = api.setBinding(updated.bindings, 'shell.openDashboard', 'Ctrl+Space');
assert.strictEqual(updated.ok, false, 'conflicting actions in the same context are rejected');
updated = api.setBinding(updated.bindings, 'settings.close', '');
assert.strictEqual(updated.ok, true, 'a default binding can be explicitly cleared');
assert.strictEqual(api.sequenceFor(updated.bindings, 'settings.close'), '');
assert.strictEqual(api.resetBinding(updated.bindings, 'settings.close')['settings.close'], undefined);
assert.strictEqual(api.sequenceFor(api.resetBinding(updated.bindings, 'settings.close'), 'settings.close'), 'Esc');
assert.strictEqual(api.actionsForCategory('Оболочка').length, 0, 'shell trigger actions are grouped with the features they open');
assert.strictEqual(api.actionsForCategory('Dashboard').length, 5, 'Dashboard tab contains open, history, card-edit and DND actions');
assert.strictEqual(api.sequenceFor({}, 'dashboard.openNotificationHistory'), '', 'history shortcut is opt-in');
assert.strictEqual(api.sequenceFor({}, 'dashboard.toggleCardEditMode'), '', 'card-edit shortcut is opt-in');
assert.strictEqual(api.actionById('dashboard.openNotificationHistory').context, 'dashboard');
assert.strictEqual(api.actionById('dashboard.toggleCardEditMode').context, 'dashboard');
assert.strictEqual(api.setBinding({}, 'dashboard.openNotificationHistory', 'Meta+H').ok, true);
assert.strictEqual(api.setBinding({}, 'dashboard.toggleCardEditMode', 'Meta+E').ok, true);
assert.strictEqual(api.setBinding({ 'dashboard.openNotificationHistory': 'Meta+H' }, 'dashboard.toggleCardEditMode', 'Meta+H').ok, false,
  'Dashboard contextual actions share conflict validation');
assert.strictEqual(api.actionById('shell.toggleDnd').defaultSequence, '', 'DND hotkey is optional and does not change default behavior');
assert.strictEqual(api.actionById('shell.toggleDnd').context, 'shell', 'DND toggle is registered globally like other shell actions');
assert.strictEqual(api.setBinding({}, 'shell.toggleDnd', 'Meta+N').ok, true, 'DND toggle accepts a customizable global binding');
assert.strictEqual(api.actionsForCategory('Окно настроек').length, 5, 'Settings tab contains the shell open action and local Settings actions');
assert.strictEqual(api.actionsForCategory('Лаунчер').length, 14, 'Launcher tab contains the shell toggle plus tab and contextual actions');
assert.strictEqual(api.actionById('shell.toggleLauncher').category, 'Лаунчер');
assert.strictEqual(api.actionById('shell.openSettings').category, 'Окно настроек');
assert.strictEqual(api.actionById('shell.openDashboard').category, 'Dashboard');
assert.strictEqual(api.actionById('shell.openDashboard').context, 'shell', 'UI grouping does not change the global dispatch context');
assert.strictEqual(api.sequenceFor({}, 'launcher.tab.1'), 'Alt+1');
assert.strictEqual(api.sequenceFor({}, 'launcher.tab.0'), 'Alt+0');
assert.strictEqual(api.sequenceFor({}, 'launcher.showApps'), 'Ctrl+0');
assert.strictEqual(api.sequenceFor({}, 'launcher.emoji.toggleFavorite'), 'Ctrl+Shift+F');
assert.strictEqual(api.sequenceFor({}, 'launcher.nix.openAddCommand'), 'Ctrl+Enter');
updated = api.setBinding({}, 'launcher.tab.1', 'Meta+1');
assert.strictEqual(updated.ok, true, 'Launcher tab shortcut can be customized');
assert.strictEqual(api.setBinding(updated.bindings, 'launcher.tab.2', 'Meta+1').ok, false,
  'custom Launcher tab chords conflict within the Launcher context');
assert.strictEqual(api.setBinding({}, 'launcher.showApps', 'Ctrl+Alt+0').ok, true,
  'Apps shortcut can be customized independently');
assert.strictEqual(api.setBinding({}, 'launcher.emoji.toggleFavorite', 'Meta+F').ok, true,
  'emoji favorite action can be customized');
assert.strictEqual(api.setBinding({}, 'launcher.nix.openAddCommand', 'Meta+Enter').ok, true,
  'Nix add action can be customized');
assert.strictEqual(api.setBinding({ 'launcher.emoji.toggleFavorite': 'Meta+F' }, 'launcher.nix.openAddCommand', 'Meta+F').ok, false,
  'contextual Launcher actions still share conflict validation');
assert.strictEqual(api.setBinding({}, 'launcher.tab.1', 'Meta+Z').ok, true);
assert.strictEqual(api.setBinding({ 'launcher.tab.1': 'Meta+Z' }, 'shell.openDashboard', 'Meta+Z').ok, false,
  'shell and Launcher actions reject duplicate bindings because both can be active while Launcher is open');
assert.strictEqual(api.setBinding({}, 'launcher.tab.1', 'Meta+Alt').ok, false,
  'modifier-only shortcuts remain limited to KDE global shell actions');
console.log('hotkey registry normalization, capture, conflict, contexts and reset: PASS');
NODE
