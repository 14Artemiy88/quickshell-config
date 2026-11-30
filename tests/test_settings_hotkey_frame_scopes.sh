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
vm.runInNewContext(registrySource + '\nthis.api = { actionsForIds, actionById };', context);
const groups = [
  { title: 'Открытие Лаунчера', index: 0, ids: ['shell.toggleLauncher'] },
  { title: 'Переключение вкладок', index: 0, ids: ['launcher.tab.1','launcher.tab.2','launcher.tab.3','launcher.tab.4','launcher.tab.5','launcher.tab.6','launcher.tab.7','launcher.tab.8','launcher.tab.9','launcher.tab.0','launcher.showApps'] },
  { title: 'Действия поиска', index: 0, ids: ['launcher.emoji.toggleFavorite','launcher.nix.openAddCommand'] },
  { title: 'Управление окном', index: 1, ids: ['shell.openSettings','settings.close'] },
  { title: 'Поиск и перемещение', index: 1, ids: ['settings.search.next','settings.search.previous','settings.exitMoveMode'] },
  { title: 'Открытие панели', index: 2, ids: ['shell.openDashboard'] },
  { title: 'История и закрытие', index: 2, ids: ['dashboard.openNotificationHistory','dashboard.backOrClose'] },
  { title: 'Редактирование карточек', index: 2, ids: ['dashboard.toggleCardEditMode'] },
  { title: 'Не беспокоить', index: 2, ids: ['shell.toggleDnd'] }
];
const seen = new Set();
for (const group of groups) {
  const actions = Array.from(context.api.actionsForIds(group.ids));
  assert.deepStrictEqual(actions.map(item => item.id), group.ids, `${group.title}: action IDs are stable and in expected order`);
  for (const id of group.ids) {
    assert(!seen.has(id), `action ${id} belongs to exactly one frame`);
    seen.add(id);
    assert(context.api.actionById(id), `action ${id} exists in the central registry`);
  }
}
const allIds = read('js/hotkeys/HotkeyRegistry.js').match(/id: "(?:shell|launcher|settings|dashboard)\.[^"]+"/g) || [];
assert.strictEqual(seen.size, 24, 'all 24 registered actions are assigned to a visual frame');
assert.strictEqual(allIds.length, 24, 'registry currently exposes 24 hotkey actions');
const qml = read('components/settings/sections/SettingsHotkeysSection.qml');
for (const group of groups) {
  const start = qml.indexOf(`heading: "${group.title}"`);
  assert(start >= 0, `frame heading ${group.title} is rendered`);
  const blockStart = qml.lastIndexOf('    SettingsGroup {', start);
  const blockEnd = qml.indexOf('\n    SettingsGroup {', start + 1);
  const block = qml.slice(blockStart, blockEnd < 0 ? qml.length : blockEnd);
  assert(block.includes('showFrame: true'), `${group.title}: frame is visible`);
  assert(block.includes(`settingsSearchSubTabIndex: ${group.index}`), `${group.title}: search points to parent subtab`);
  assert(block.includes(`visible: root.host && root.host.currentPageSubTabIndex === ${group.index}`), `${group.title}: frame appears only in parent subtab`);
  const selectorMatch = block.match(/changeKeys: \(\{ nested: \{ hotkeyBindings: \[([\s\S]*?)\] \} \}\)/);
  assert(selectorMatch, `${group.title}: frame has an explicit dirty-state selector`);
  const selectorIds = Array.from(selectorMatch[1].matchAll(/"([^"]+)"/g), match => match[1]);
  assert.deepStrictEqual(selectorIds, group.ids, `${group.title}: dirty-state selector matches its actions exactly`);
  for (const id of group.ids) assert(block.includes(`"${id}"`), `${group.title}: ${id} is included in frame and dirty selector`);
}
assert.strictEqual((qml.match(/showFrame: true/g) || []).length, 9);
assert(qml.includes('function subTabIndexForAction(actionId)') && qml.includes('onCurrentPageSubTabIndexChanged()'),
  'recording safely cancels when user leaves its parent subtab');
const nav = read('components/settings/SettingsNavigationController.qml');
const pageRegistry = read('js/settings/SettingsPageRegistry.js');
assert(pageRegistry.includes('subTabs: ["Лаунчер", "Окно настроек", "Dashboard"]'), 'three feature subtabs remain registered');
assert(nav.includes('"hotkeys": ['), 'parent subtab dirty scopes remain independent');
console.log('Hotkey frame grouping: all actions covered once, logical selectors isolated, three subtabs retained: PASS');
NODE
