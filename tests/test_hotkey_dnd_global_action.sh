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
vm.runInNewContext(registrySource + '\nthis.api = { ACTIONS, actionById, setBinding, sequenceFor, conflictFor };', context);
const registry = context.api;
const action = registry.actionById('shell.toggleDnd');
assert(action, 'DND toggle action has a stable registry identity');
assert.strictEqual(action.category, 'Dashboard');
assert.strictEqual(action.context, 'shell', 'DND is available as a shell-level action');
assert.strictEqual(action.defaultSequence, '', 'DND does not add an unsolicited default binding');
const assigned = registry.setBinding({}, 'shell.toggleDnd', 'Meta+N');
assert.strictEqual(assigned.ok, true, 'DND accepts a user-defined global chord');
assert.strictEqual(registry.sequenceFor(assigned.bindings, 'shell.toggleDnd'), 'Meta+N');
assert.strictEqual(registry.setBinding(assigned.bindings, 'shell.openDashboard', 'Meta+N').ok, false,
  'DND shares global conflict validation with other shell actions');

const manager = read('components/hotkeys/HotkeyManager.qml');
assert(manager.includes('case "shell.toggleDnd"')
  && manager.includes('Config.notificationsDoNotDisturb = !Config.notificationsDoNotDisturb')
  && manager.includes('Settings.save()'), 'DND dispatch changes the persisted DND setting');
assert(manager.includes('case "toggle_dnd": activate("shell.toggleDnd")'), 'KDE signal routes DND to the central dispatcher');
assert(manager.includes('qtCombinedKeyCodeFor("shell.toggleDnd")'), 'KDE receives the encoded DND binding');
assert(manager.includes('String(actionId || "") === "shell.toggleDnd" && !Settings.notifications')
  && manager.includes('function onNotificationsChanged() { root.syncKdeGlobalBindings() }'),
  'DND registration is inactive while Notifications is disabled and is refreshed when the module changes');
assert(manager.includes('root.localSequenceFor("shell.toggleDnd")'), 'non-KDE has a local Qt shortcut fallback');

const script = read('scripts/kde_global_hotkeys.sh');
assert(script.includes('"toggle_dnd|Переключить режим Не беспокоить"'), 'KGlobalAccel registers a DND action');
assert(script.includes('codes=("${1:-0}" "${2:-0}" "${3:-0}" "${4:-0}")') && script.includes('setInactive as 4'), 'registration and suspension cover all four global actions after the optional request token is removed');

const section = read('components/settings/sections/SettingsHotkeysSection.qml');
assert(section.includes('heading: "Не беспокоить"')
  && section.includes('actionIds: ["shell.toggleDnd"]'), 'DND has its own Dashboard frame');
assert(section.includes('settingsSearchSubTabIndex: 2')
  && section.includes('changeKeys: ({ nested: { hotkeyBindings: ["shell.toggleDnd"] } })'),
  'DND frame has its own dirty-state selector within Dashboard subtab');
const navigation = read('components/settings/SettingsNavigationController.qml');
assert(navigation.includes('"shell.openDashboard", "dashboard.openNotificationHistory", "dashboard.backOrClose", "dashboard.toggleCardEditMode", "shell.toggleDnd"'),
  'Dashboard subtab dirty-state aggregates DND while keeping its frame independent');
const osd = read('components/osd/SystemOsd.qml');
assert(osd.includes('notificationsDoNotDisturb') || osd.includes('onNotificationsDoNotDisturbChanged'),
  'the existing OSD continues to observe DND state changes');
console.log('Global DND hotkey: registry, KDE/local dispatch, profile scope and OSD wiring: PASS');
NODE
