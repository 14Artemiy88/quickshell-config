#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const vm = require('vm');
const path = require('path');
const root = process.argv[2];
const source = fs.readFileSync(path.join(root, 'js/hotkeys/HotkeyRegistry.js'), 'utf8').replace(/^\.pragma library\s*$/gm, '');
const context = {};
vm.runInNewContext(source + '\nthis.api = { normalizeSequence, isModifierOnlySequence, normalizeModifierSequence, modifierNameFromKeyEvent, qtCombinedKeyCode, setBinding, normalizeBindings, sequenceFor };', context);
const api = context.api;
assert.strictEqual(api.normalizeModifierSequence(['Meta', 'Alt']), 'Alt+Meta');
assert.strictEqual(api.normalizeModifierSequence(['Ctrl', 'Meta']), 'Ctrl+Meta');
assert.strictEqual(api.normalizeModifierSequence(['Meta']), '');
assert.strictEqual(api.qtCombinedKeyCode('Alt+Meta'), 0x18000000);
assert.strictEqual(api.qtCombinedKeyCode('Ctrl+Meta'), 0x14000000);
assert.strictEqual(api.isModifierOnlySequence('Ctrl+Meta'), true);
assert.strictEqual(api.isModifierOnlySequence('Meta+Space'), false);
assert.strictEqual(api.modifierNameFromKeyEvent(0x01000020), 'Shift');
assert.strictEqual(api.modifierNameFromKeyEvent(0x01000021), 'Ctrl');
assert.strictEqual(api.modifierNameFromKeyEvent(0x01000022), 'Meta');
assert.strictEqual(api.modifierNameFromKeyEvent(0x01000023), 'Alt');
let result = api.setBinding({}, 'shell.toggleLauncher', 'Meta+Alt');
assert.strictEqual(result.ok, true);
assert.strictEqual(api.sequenceFor(result.bindings, 'shell.toggleLauncher'), 'Alt+Meta');
result = api.setBinding(result.bindings, 'shell.openDashboard', 'Ctrl+Meta');
assert.strictEqual(result.ok, true);
assert.strictEqual(api.sequenceFor(result.bindings, 'shell.openDashboard'), 'Ctrl+Meta');
assert.strictEqual(api.setBinding(result.bindings, 'shell.openSettings', 'Meta+Alt').ok, false,
  'same shell context rejects duplicate modifier-only chords');
assert.strictEqual(api.setBinding({}, 'settings.close', 'Ctrl+Meta').ok, false,
  'modifier-only chords cannot be attached to a local-only action');
assert.strictEqual(Object.keys(api.normalizeBindings({ 'settings.close': 'Ctrl+Meta' })).length, 0,
  'legacy stored modifier-only values for local actions are ignored');
const section = fs.readFileSync(path.join(root, 'components/settings/sections/SettingsHotkeysSection.qml'), 'utf8');
assert(section.includes('Keys.onReleased') && section.includes('recordingObservedModifiers'));
assert(section.includes('HotkeyRegistry.normalizeModifierSequence(root.recordingObservedModifiers)'));
assert(section.includes('Одиночный модификатор не назначается'));
const manager = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');
assert(manager.includes('HotkeyRegistry.isModifierOnlySequence(sequence) ? "" : sequence'));
assert(manager.includes('String(qtCombinedKeyCodeFor("shell.toggleLauncher"))'));
console.log('modifier-only hotkey capture, normalization, conflicts and KDE key encoding: PASS');
NODE
