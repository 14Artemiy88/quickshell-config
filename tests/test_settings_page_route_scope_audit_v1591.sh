#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const rootPath = process.argv[2];
const registryPath = path.join(rootPath, 'js/settings/SettingsPageRegistry.js');
const registrySource = fs.readFileSync(registryPath, 'utf8').replace(/^\.pragma library\s*/, '');
const registry = {};
vm.runInNewContext(registrySource, registry, { filename: registryPath });

const tabs = registry.tabDefinitions();
const groups = registry.navigationGroupDefinitions();
const routes = registry.otherPageDefinitions();
assert.strictEqual(groups.length, 6, 'the six navigation groups remain canonical');
assert.strictEqual(tabs.length, 27, 'all 27 stable page IDs remain registered');
assert.strictEqual(new Set(tabs.map(page => page.id)).size, tabs.length, 'page IDs remain unique');
assert.strictEqual(routes.length, 25, '25 pages use the shared page host and route metadata');
for (const page of routes) {
  assert.strictEqual(registry.saveScopeForPageId(page.id, 0), page.saveScope,
    `${page.id} resolves the profile Save/Reset scope declared by its route`);
}
assert.strictEqual(registry.saveScopeForPageId('modules', 0), '',
  'Modules remains an explicit special-page scope rather than a shared route');
assert.strictEqual(registry.saveScopeForPageId('themes', 0), '',
  'Themes remains an explicit special-page scope rather than a shared route');
assert.deepStrictEqual(
  Array.from(routes.map(page => page.id).sort()),
  Array.from(tabs.map(page => page.id).filter(id => !['modules', 'themes'].includes(id)).sort()),
  'every non-special page has exactly one shared route'
);

const componentsPath = path.join(rootPath, 'components/settings');
function collectQml(dir) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap(entry => {
    const filePath = path.join(dir, entry.name);
    return entry.isDirectory() ? collectQml(filePath)
      : (entry.isFile() && entry.name.endsWith('.qml') ? [fs.readFileSync(filePath, 'utf8')] : []);
  }).join('\n');
}
const content = collectQml(componentsPath);
for (const page of tabs) {
  assert.ok(content.includes(`settings-search-page:${page.id}`), `${page.id} has a search/navigation page root`);
}

// Each keyword array is indexed by the same stable subtab index used by the
// visible tab row, search breadcrumbs, and scoped dirty-state indicators.
for (const page of routes) {
  const keywords = registry.SUBTAB_KEYWORDS[page.id];
  if (page.subTabs.length === 0) {
    assert.ok(!keywords || keywords.length === 0, `${page.id} has no orphaned subtab keyword entries`);
    continue;
  }
  assert.ok(Array.isArray(keywords), `${page.id} has keyword metadata for each subtab`);
  assert.strictEqual(keywords.length, page.subTabs.length,
    `${page.id} keyword count matches its visible subtab count`);
  for (let i = 0; i < page.subTabs.length; ++i) {
    assert.ok(Array.isArray(keywords[i]), `${page.id}.${i} keyword list is an array`);
    assert.ok(keywords[i].every(value => typeof value === 'string' && value.trim()),
      `${page.id}.${i} contains only non-empty search aliases`);
  }
}
for (const pageId of Object.keys(registry.SUBTAB_KEYWORDS)) {
  const page = routes.find(item => item.id === pageId);
  assert.ok(page, `${pageId} keyword metadata has a registered shared page`);
  assert.strictEqual(registry.SUBTAB_KEYWORDS[pageId].length, page.subTabs.length,
    `${pageId} has no orphaned or missing keyword subtab entries`);
}
const dndMeta = registry.subTabMetadataForPageId('notificationsDnd');
assert.deepStrictEqual(Array.from(dndMeta.map(item => item.label)), ['Приложения', 'История']);
assert.ok(dndMeta[0].keywords.includes('исключения приложений'),
  'DND application-rule aliases belong to the Applications subtab');
assert.ok(dndMeta[1].keywords.includes('история уведомлений'),
  'notification-history aliases belong to the History subtab');

// Dirty-state selectors must line up with the registry's visible subtab list.
const controllerPath = path.join(rootPath, 'components/settings/SettingsNavigationController.qml');
const controller = fs.readFileSync(controllerPath, 'utf8');
const selectorStart = controller.indexOf('    function settingsSubTabChangeSpec(pageId, sub) {');
const selectorEnd = controller.indexOf('\n    function settingsSubTabHasChanges', selectorStart);
assert.ok(selectorStart >= 0 && selectorEnd > selectorStart, 'extract the actual subtab dirty-state selector');
const selectorSource = controller.slice(selectorStart, selectorEnd);
const selectorContext = { root: {} };
vm.createContext(selectorContext);
vm.runInContext(selectorSource + '\nthis.getSpec = settingsSubTabChangeSpec;', selectorContext);
const pagesWithScopedSubtabs = [
  'timers', 'player', 'weather', 'cava', 'cpuRam', 'network', 'volume', 'osd',
  'calendar', 'settingsWindow', 'mopidy', 'hotkeys', 'launcher', 'launcherSearch',
  'launcherActions', 'notifications', 'notificationsDnd'
];
for (const pageId of pagesWithScopedSubtabs) {
  const page = routes.find(item => item.id === pageId);
  assert.ok(page, `${pageId} route exists`);
  for (let i = 0; i < page.subTabs.length; ++i) {
    assert.ok(selectorContext.getSpec(pageId, i), `${pageId} subtab ${i} has a dirty-state selector`);
  }
  assert.strictEqual(selectorContext.getSpec(pageId, page.subTabs.length), null,
    `${pageId} has no dirty-state selector beyond its registered subtabs`);
}
assert.strictEqual(selectorContext.getSpec('general', 0), null,
  'General profile/storage subtabs do not expose an unrelated scoped dirty marker');

// Exercise the actual sidebar dirty-state dispatcher for every registered page.
const dirtyStart = controller.indexOf('    function settingsTabHasChanges(id) {');
const dirtyEnd = controller.indexOf('\n    function selectSettingsTab', dirtyStart);
assert.ok(dirtyStart >= 0 && dirtyEnd > dirtyStart, 'extract the actual page dirty-state dispatcher');
const dirtySource = controller.slice(dirtyStart, dirtyEnd);
const dirtyCalls = [];
let dirtyReturnAtCall = 1;
const dirtyContext = {
  root: {
    host: { profileController: { hasActiveProfile: true } },
    launcherPageHasChanges: pageId => `launcher:${pageId}`,
    settingsSubTabChangeSpec: (pageId, index) => ({ pageId, index })
  },
  settings: { hasResetChanges: (scope, spec) => { dirtyCalls.push([scope, spec]); return dirtyCalls.length === dirtyReturnAtCall; } }
};
vm.createContext(dirtyContext);
vm.runInContext(dirtySource + '\nthis.pageDirty = settingsTabHasChanges;', dirtyContext);
const expectedDirtyScopes = {
  modules: 'modules', dashboard: 'dashboard', themes: 'themes', interface: 'general', hotkeys: 'hotkeys',
  timers: 'timer', player: 'player', mopidy: 'mopidy', weather: 'weather', cava: 'cava',
  cpuRam: 'cpu', network: 'network', volume: 'volume', osd: 'osd', calendar: 'calendar',
  time: 'clock', settingsWindow: 'settingsWindow'
};
for (const page of tabs) {
  dirtyCalls.length = 0;
  dirtyReturnAtCall = (page.id === 'notificationsDnd') ? 2 : (page.id === 'notifications' ? 4 : 1);
  const result = dirtyContext.pageDirty(page.id);
  if (page.id.startsWith('launcher')) {
    assert.strictEqual(result, `launcher:${page.id}`, `${page.id} uses its local Launcher dirty-state selector`);
  } else if (page.id === 'notifications' || page.id === 'notificationsDnd') {
    const expectedCount = page.id === 'notificationsDnd' ? 2 : 4;
    assert.strictEqual(dirtyCalls.length, expectedCount, `${page.id} reaches the last registered dirty subtab`);
    assert.deepStrictEqual(dirtyCalls[expectedCount - 1][1], { pageId: page.id, index: expectedCount - 1 },
      `${page.id} checks the correct final subtab index`);
    assert.ok(result, `${page.id} reports the shared Notifications scope when a matching subtab is dirty`);
  } else if (page.id === 'general') {
    assert.strictEqual(result, false, 'General profile/storage page has no unrelated sidebar dirty scope');
  } else {
    assert.ok(Object.prototype.hasOwnProperty.call(expectedDirtyScopes, page.id), `${page.id} has a declared sidebar dirty scope`);
    assert.strictEqual(result, true, `${page.id} reports changes from its expected scope`);
    assert.deepStrictEqual(dirtyCalls[0], [expectedDirtyScopes[page.id], undefined],
      `${page.id} checks the same profile scope family as its save/reset route`);
  }
}

// Search activation must route to the stable page ID and its indexed subtab.
const searchSource = fs.readFileSync(path.join(rootPath, 'components/settings/SettingsSearchController.qml'), 'utf8');
assert.ok(searchSource.includes('root.host.currentPageId = entry.pageId'), 'search activation routes to the registered stable page ID');
assert.ok(searchSource.includes('root.host.currentPageSubTabIndex = subTabIndex'), 'search activation selects the matched subtab index');

// Execute the real stable-ID reset dispatcher against spies. General deliberately
// has no page-level reset; Modules and Themes use their own custom page actions.
const resetStart = controller.indexOf('    function resetCurrentSettingsPage() {');
const resetEnd = controller.indexOf('\n    function setSettingsTabLabel', resetStart);
assert.ok(resetStart >= 0 && resetEnd > resetStart, 'extract the actual page reset dispatcher');
const resetSource = controller.slice(resetStart, resetEnd);
const resetContext = { root: { currentPageId: '' }, settings: {} };
const calls = [];
for (const method of [
  'resetClockSettings', 'resetDashboardSettings', 'resetGeneralSettings', 'resetTimerSettings',
  'resetPlayerSettings', 'resetWeatherSettings', 'resetCavaSettings', 'resetCpuSettings',
  'resetNetworkSettings', 'resetVolumeSettings', 'resetOsdSettings', 'resetCalendarSettings',
  'resetSettingsWindow', 'resetMopidySettings', 'resetLauncherSettings', 'resetNotificationsSettings'
]) resetContext.settings[method] = () => calls.push(method);
vm.createContext(resetContext);
vm.runInContext(resetSource + '\nthis.dispatchReset = resetCurrentSettingsPage;', resetContext);
const expectedReset = {
  time: 'resetClockSettings', dashboard: 'resetDashboardSettings', interface: 'resetGeneralSettings',
  timers: 'resetTimerSettings', player: 'resetPlayerSettings', weather: 'resetWeatherSettings',
  cava: 'resetCavaSettings', cpuRam: 'resetCpuSettings', network: 'resetNetworkSettings',
  volume: 'resetVolumeSettings', osd: 'resetOsdSettings', calendar: 'resetCalendarSettings',
  settingsWindow: 'resetSettingsWindow', mopidy: 'resetMopidySettings',
  launcher: 'resetLauncherSettings', launcherSearch: 'resetLauncherSettings',
  launcherTabs: 'resetLauncherSettings', launcherProjects: 'resetLauncherSettings',
  launcherActions: 'resetLauncherSettings', launcherAnimation: 'resetLauncherSettings',
  launcherApplications: 'resetLauncherSettings', notifications: 'resetNotificationsSettings',
  notificationsDnd: 'resetNotificationsSettings'
};
for (const [pageId, method] of Object.entries(expectedReset)) {
  resetContext.root.currentPageId = pageId;
  calls.length = 0;
  resetContext.dispatchReset();
  assert.deepStrictEqual(calls, [method], `${pageId} dispatches to ${method}`);
}
resetContext.root.currentPageId = 'general';
calls.length = 0;
resetContext.dispatchReset();
assert.deepStrictEqual(calls, [], 'General profile/storage page has no unrelated reset dispatch');

const widget = fs.readFileSync(path.join(rootPath, 'components/settings/SettingsWidget.qml'), 'utf8');
const heading = fs.readFileSync(path.join(rootPath, 'components/settings/primitives/SettingsPageHeading.qml'), 'utf8');
const modules = fs.readFileSync(path.join(rootPath, 'components/settings/sections/SettingsModulesSection.qml'), 'utf8');
const themes = fs.readFileSync(path.join(rootPath, 'components/settings/sections/SettingsColorsSection.qml'), 'utf8');
assert.ok(widget.includes('SettingsPageRegistry.saveScopeForPageId('), 'shared page save scope resolves from the stable registry');
assert.ok(heading.includes('root.host.profileController.saveScope(root.resolvedSaveScope)'), 'page Save uses its resolved profile scope');
assert.ok(modules.includes('saveScope: "modules"') && modules.includes('modulesSection.settings.resetModules()'),
  'Modules special page declares its custom Save/Reset scope');
assert.ok(themes.includes('saveScope: "themes"'), 'Themes special page declares its custom save scope');
console.log('Settings route/scope audit: 6 groups, 27 pages, 25 shared routes, 72 subtabs: OK');
NODE
