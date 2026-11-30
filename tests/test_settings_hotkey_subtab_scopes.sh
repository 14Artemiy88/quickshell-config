#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const base = process.argv[2];
const read = p => fs.readFileSync(path.join(base, p), 'utf8');
const settingsQml = read('Settings.qml');
const navigation = read('components/settings/SettingsNavigationController.qml');
const section = read('components/settings/sections/SettingsHotkeysSection.qml');
const registrySource = read('js/settings/SettingsPageRegistry.js').replace(/^\.pragma library\s*$/gm, '');
const searchController = read('components/settings/SettingsSearchController.qml');
const pageHeading = read('components/settings/primitives/SettingsPageHeading.qml');

const routeText = '{ id: "hotkeys", saveScope: "hotkeys", subTabs: ["Лаунчер", "Окно настроек", "Dashboard"] }';
assert(read('js/settings/SettingsPageRegistry.js').includes(routeText), 'Hotkeys page owns three horizontal subtabs in the canonical category order');

const registryContext = {};
vm.runInNewContext(registrySource + '\nthis.api = { subtabsForPageId, subTabMetadataForPageId };', registryContext);
const subTabs = registryContext.api.subtabsForPageId('hotkeys');
assert.deepStrictEqual(Array.from(subTabs), ['Лаунчер', 'Окно настроек', 'Dashboard']);
const subMetadata = registryContext.api.subTabMetadataForPageId('hotkeys');
assert.strictEqual(subMetadata.length, 3);
assert(subMetadata.every(item => item.id.startsWith('hotkeys.') && item.keywords.length > 0), 'all subtabs have stable IDs and search aliases');

const categories = [
  { label: 'Лаунчер', index: 0, ids: ['shell.toggleLauncher','launcher.tab.1','launcher.tab.2','launcher.tab.3','launcher.tab.4','launcher.tab.5','launcher.tab.6','launcher.tab.7','launcher.tab.8','launcher.tab.9','launcher.tab.0','launcher.showApps','launcher.emoji.toggleFavorite','launcher.nix.openAddCommand'] },
  { label: 'Окно настроек', index: 1, ids: ['shell.openSettings','settings.exitMoveMode','settings.close','settings.search.next','settings.search.previous'] },
  { label: 'Dashboard', index: 2, ids: ['shell.openDashboard','dashboard.openNotificationHistory','dashboard.backOrClose','dashboard.toggleCardEditMode','shell.toggleDnd'] }
];
const frameHeadings = ['Открытие Лаунчера', 'Переключение вкладок', 'Действия поиска', 'Управление окном', 'Поиск и перемещение', 'Открытие панели', 'История и закрытие', 'Редактирование карточек', 'Не беспокоить'];
assert.strictEqual((section.match(/SettingsGroup \{/g) || []).length, 9, 'three subtabs retain nine logical frames');
assert.strictEqual((section.match(/showFrame: true/g) || []).length, 9, 'all nine logical groups have visible frames');
assert.strictEqual((section.match(/settingsSearchSubTabIndex: 0/g) || []).length, 3);
assert.strictEqual((section.match(/settingsSearchSubTabIndex: 1/g) || []).length, 2);
assert.strictEqual((section.match(/settingsSearchSubTabIndex: 2/g) || []).length, 4);
for (const heading of frameHeadings)
  assert(section.includes(`heading: "${heading}"`), `framed group ${heading} exists`);
assert(section.includes('visible: root.host && root.host.currentPageSubTabIndex === 0')
    && section.includes('visible: root.host && root.host.currentPageSubTabIndex === 1')
    && section.includes('visible: root.host && root.host.currentPageSubTabIndex === 2'), 'frames remain inside their three parent subtabs');
assert(section.includes('function subTabIndexForAction(actionId)')
    && section.includes('function onCurrentPageSubTabIndexChanged()')
    && section.includes('Запись сочетания отменена при переключении подвкладки.'),
  'switching away from a category cancels an in-progress hotkey capture safely');

const hs = settingsQml.indexOf('    function hasResetChanges(scope, argument) {');
const he = settingsQml.indexOf('\n    function activeProfileData()', hs);
assert(hs >= 0 && he > hs, 'extract actual sparse-override predicate');
const hasSource = settingsQml.slice(hs, he).trim();
const ss = navigation.indexOf('    function settingsSubTabChangeSpec(pageId, sub) {');
const se = navigation.indexOf('\n    function settingsSubTabHasChanges', ss);
assert(ss >= 0 && se > ss, 'extract actual subtab selector table');
const specSource = navigation.slice(ss, se).trim();
const owner = { activeProfile: 'Work', profiles: { Work: {} }, resetOverrides: {} };
const context = { root: owner, activeProfile: owner.activeProfile, profiles: owner.profiles, colorNames: [] };
vm.createContext(context);
vm.runInContext(hasSource + '\nthis.hasResetChanges = hasResetChanges;', context);
vm.runInContext(specSource + '\nthis.settingsSubTabChangeSpec = settingsSubTabChangeSpec;', context);
const has = (scope, argument) => context.hasResetChanges(scope, argument);
const spec = (sub) => context.settingsSubTabChangeSpec('hotkeys', sub);
const overrides = value => { owner.resetOverrides = value; };
for (const category of categories) {
  for (const id of category.ids) {
    overrides({ hotkeyBindings: { [id]: 'Ctrl+Alt+K' } });
    assert.strictEqual(has('keys', spec(category.index)), true, `${category.label} tab lights for its own changed action ${id}`);
    for (const other of categories.filter(candidate => candidate.index !== category.index))
      assert.strictEqual(has('keys', spec(other.index)), false, `${other.label} stays clean when ${category.label} changes`);
  }
}
overrides({ hotkeyBindings: { 'shell.toggleLauncher': 'Meta+Space' } });
assert.strictEqual(has('hotkeys'), true, 'whole hotkeys page Save/Reset scope still detects changes');
assert.strictEqual(has('all'), true, 'global Save All still includes hotkey bindings');
overrides({});
assert.strictEqual(has('hotkeys'), false);
assert.strictEqual(has('all'), false);
assert(pageHeading.includes('profileController.saveAll()') && pageHeading.includes('profileController.saveScope(root.resolvedSaveScope)'),
  'global and current-page save controls remain intact');
assert(searchController.includes('function settingsSearchSubTabIndex(item, pageRoot)')
    && searchController.includes('root.host.currentPageSubTabIndex = entry.subTabIndex'),
  'search navigation climbs to subtab metadata and switches to the matching category');
console.log('Hotkey subtabs: stable navigation, search routing, isolated dirty markers and profile Save/Reset: PASS');
NODE
