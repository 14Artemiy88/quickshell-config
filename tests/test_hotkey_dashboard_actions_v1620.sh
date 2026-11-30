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
vm.runInNewContext(registrySource + '\nthis.api = { ACTIONS, actionById, sequenceFor, setBinding, conflictFor };', context);
const registry = context.api;
for (const id of ['dashboard.openNotificationHistory', 'dashboard.toggleCardEditMode']) {
  const action = registry.actionById(id);
  assert(action, `${id}: stable action ID exists`);
  assert.strictEqual(action.context, 'dashboard', `${id}: limited to the Dashboard context`);
  assert.strictEqual(action.defaultSequence, '', `${id}: no unsolicited default binding`);
}
assert.strictEqual(registry.setBinding({}, 'dashboard.openNotificationHistory', 'Meta+H').ok, true,
  'notification history can be assigned independently');
assert.strictEqual(registry.setBinding({}, 'dashboard.toggleCardEditMode', 'Meta+E').ok, true,
  'card editing can be assigned independently');
assert.strictEqual(registry.setBinding({ 'dashboard.openNotificationHistory': 'Meta+H' }, 'dashboard.toggleCardEditMode', 'Meta+H').ok, false,
  'both Dashboard shortcuts share conflict validation');

const manager = read('components/hotkeys/HotkeyManager.qml');
assert(manager.includes('case "dashboard.openNotificationHistory"')
  && manager.includes('dashboardHost.historyRequested()'), 'history opens through the existing Dashboard signal');
assert(manager.includes('Settings.notifications')
  && manager.includes('dashboardHost.notificationHistoryModel.length === 0'),
  'history shortcut requires enabled notifications and at least one history entry');
assert(manager.includes('!dashboardHost.historyViewActive'), 'history action is disabled when history is already visible');
assert(manager.includes('case "dashboard.toggleCardEditMode"')
  && manager.includes('dashboardHost.toggleDashboardCardEditMode()'),
  'card edit action reuses the existing Dashboard toggle');
assert(manager.includes('dashboardHost.historyViewActive) return'),
  'card edit action is disabled while viewing notification history');
assert(manager.includes('sequence: root.sequenceFor("dashboard.openNotificationHistory")')
  && manager.includes('sequence: root.sequenceFor("dashboard.toggleCardEditMode")'),
  'both actions are routed through the shared local Shortcut layer');

const section = read('components/settings/sections/SettingsHotkeysSection.qml');
assert(section.includes('"dashboard.openNotificationHistory", "dashboard.backOrClose"'),
  'notification history action belongs to the history frame');
assert(section.includes('heading: "Редактирование карточек"')
  && section.includes('actionIds: ["dashboard.toggleCardEditMode"]'),
  'card edit action has its own Dashboard frame');
const pageRegistry = read('js/settings/SettingsPageRegistry.js');
assert(pageRegistry.includes('"история уведомлений", "открыть историю уведомлений", "открыть историю"'),
  'Dashboard history action remains discoverable through Settings search aliases');
assert(pageRegistry.includes('"редактирование карточек", "режим редактирования карточек"'),
  'Dashboard card-edit action remains discoverable through Settings search aliases');
const nav = read('components/settings/SettingsNavigationController.qml');
assert(nav.includes('"dashboard.openNotificationHistory"')
  && nav.includes('"dashboard.toggleCardEditMode"'),
  'Dashboard subtab Save/Reset aggregates both new actions');
console.log('Dashboard contextual history and card-edit hotkeys: PASS');
NODE
