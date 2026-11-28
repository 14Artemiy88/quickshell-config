#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'JS'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const rootDir = process.argv[2];
const read = relative => fs.readFileSync(path.join(rootDir, relative), 'utf8');

// Canonical page IDs, visible subtabs and profile Save scopes must remain
// aligned after the General and Notifications components were extracted.
const registryContext = {};
vm.createContext(registryContext);
vm.runInContext(read('js/settings/SettingsPageRegistry.js').replace(/^\.pragma library\s*/m, ''), registryContext);
const registry = registryContext;
const general = registry.pageMetadataForId('general');
const dnd = registry.pageMetadataForId('notificationsDnd');
const notifications = registry.pageMetadataForId('notifications');
assert.deepStrictEqual(Array.from(general.subTabs.map(tab => tab.label)), ['Профили', 'Хранилища']);
assert.strictEqual(general.saveScope, '');
assert.strictEqual(registry.saveScopeForPageId('general', 0), '');
assert.strictEqual(registry.saveScopeForPageId('notificationsDnd', 0), 'notifications');
assert.strictEqual(registry.saveScopeForPageId('notificationsDnd', 1), 'notifications');
assert.deepStrictEqual(Array.from(dnd.subTabs.map(tab => tab.label)), ['Приложения', 'История']);
assert.strictEqual(notifications.subTabs.length, 4);

const pageContent = read('components/settings/SettingsPageContent.qml');
const generalQml = read('components/settings/sections/SettingsGeneralSection.qml');
const windowQml = read('components/settings/sections/SettingsWindowSection.qml');
const notificationsQml = read('components/settings/sections/SettingsNotificationsSection.qml');
const dndQml = read('components/settings/sections/SettingsNotificationsDndSection.qml');
const searchQml = read('components/settings/SettingsSearchController.qml');
const navQml = read('components/settings/SettingsNavigationController.qml');
const widgetQml = read('components/settings/SettingsWidget.qml');

assert(pageContent.includes('objectName: "settings-search-page:general"') && pageContent.includes('SettingsGeneralSection {'),
  'General remains a mounted searchable page');
assert(pageContent.includes('objectName: "settings-search-page:notificationsDnd"') && pageContent.includes('pageId: "notificationsDnd"'),
  'the DND/history route remains a separately searchable page root');
assert(generalQml.includes('visible: host && host.currentPageId === "general"'),
  'General content is visible only on the canonical General page');
assert(generalQml.includes('settingsSearchSubTabIndex: 0') && generalQml.includes('settingsSearchSubTabIndex: 1'),
  'profile and storage controls retain their separate search subtab routing');
assert(generalQml.includes('function syncProfileComboToActiveProfile()') && generalQml.includes('settings.resetAllSettings()'),
  'profile lifecycle and explicit Reset All remain in General');
assert(!windowQml.includes('profileController') && !windowQml.includes('pendingDeleteProfileName'),
  'Settings Window no longer owns General profile state');
assert(notificationsQml.includes('SettingsNotificationsDndSection {')
  && notificationsQml.includes('pageId: root.pageId')
  && notificationsQml.includes('settings: root.settings')
  && notificationsQml.includes('host: root.host'),
  'the parent forwards the existing host/settings/route contract');
assert(dndQml.includes('visible: host && host.currentPageId === root.pageId'),
  'extracted DND/history content is gated by its stable route');

// Exercise actual registry dirty-state selectors for the moved DND subtabs.
const selectorStart = navQml.indexOf('    function settingsSubTabChangeSpec(pageId, sub) {');
const selectorEnd = navQml.indexOf('\n    function settingsSubTabHasChanges', selectorStart);
assert(selectorStart >= 0 && selectorEnd > selectorStart, 'locate the canonical subtab dirty-state selector');
const selectorContext = { root: {} };
vm.createContext(selectorContext);
vm.runInContext(navQml.slice(selectorStart, selectorEnd) + '\nthis.getSpec = settingsSubTabChangeSpec;', selectorContext);
const appSpec = selectorContext.getSpec('notificationsDnd', 0);
const historySpec = selectorContext.getSpec('notificationsDnd', 1);
assert.deepStrictEqual(Array.from(appSpec.keys), [
  'notificationsDndAllowedApps', 'notificationsDndBlockedApps', 'notificationsHistoryIgnoredApps'
]);
assert.deepStrictEqual(Array.from(historySpec.keys), ['notificationsHistoryLimit', 'notificationsHistoryRetentionDays']);
assert.strictEqual(selectorContext.getSpec('notificationsDnd', 2), null);

// Search helpers must resolve the extracted controls back to the stable page
// root and the intended subtab, rather than creating a new component-local ID.
function extractBetween(source, startMarker, endMarker, exportedName, context) {
  const start = source.indexOf(startMarker);
  const end = source.indexOf(endMarker, start);
  assert(start >= 0 && end > start, `extract ${exportedName}`);
  vm.createContext(context);
  vm.runInContext(source.slice(start, end) + `\nthis.${exportedName} = ${exportedName};`, context);
  return context[exportedName];
}
const pageInfo = extractBetween(searchQml,
  '    function settingsSearchPageInfo(item, inheritedPageId, inheritedPageRoot) {',
  '\n    function settingsSearchSiblingLabel', 'settingsSearchPageInfo', {});
const pageRoot = { objectName: 'settings-search-page:notificationsDnd' };
assert.strictEqual(pageInfo({ objectName: '' }, 'notifications', null).id, 'notifications');
assert.strictEqual(pageInfo(pageRoot, 'notifications', null).id, 'notificationsDnd');
const subTabIndex = extractBetween(searchQml,
  '    function settingsSearchSubTabIndex(item, pageRoot) {',
  '\n    // Return a compact, user-facing route', 'settingsSearchSubTabIndex', {});
const nestedDndControl = { settingsSearchSubTabIndex: 0, parent: pageRoot };
const nestedHistoryControl = { settingsSearchSubTabIndex: 1, parent: pageRoot };
assert.strictEqual(subTabIndex(nestedDndControl, pageRoot), 0);
assert.strictEqual(subTabIndex(nestedHistoryControl, pageRoot), 1);
assert(dndQml.includes('notifications-dnd-sender-search')
  && dndQml.includes('notifications-history-limit')
  && dndQml.includes('notifications-history-retention'),
  'DND and history controls retain their explicit stable search identities');

// Reset remains explicit and page-scoped. General continues to expose its own
// Reset All action rather than the shared page Reset button.
const resetStart = navQml.indexOf('    function resetCurrentSettingsPage() {');
const resetEnd = navQml.indexOf('\n    function setSettingsTabLabel', resetStart);
assert(resetStart >= 0 && resetEnd > resetStart, 'locate the actual page Reset dispatcher');
const resetCalls = [];
const resetContext = { root: { currentPageId: 'notificationsDnd' }, settings: {
  resetNotificationsSettings: () => resetCalls.push('notifications')
} };
vm.createContext(resetContext);
vm.runInContext(navQml.slice(resetStart, resetEnd), resetContext);
resetContext.root.currentPageId = 'notificationsDnd';
resetContext.resetCurrentSettingsPage();
assert.deepStrictEqual(resetCalls, ['notifications']);
resetContext.root.currentPageId = 'general';
resetContext.resetCurrentSettingsPage();
assert.deepStrictEqual(resetCalls, ['notifications'], 'General does not silently trigger a page-level Reset');
assert(widgetQml.includes('root.currentPageId !== "general"'),
  'the shared Reset action remains hidden on General');

// Both extracted pages keep scaled typography and reuse keyboard-accessible
// shared controls rather than introducing bespoke unscaled/unfocusable buttons.
for (const [name, source] of [['General', generalQml], ['Notifications DND/History', dndQml]]) {
  assert(source.includes('Config.settingsUiSize('), `${name} uses the shared Settings scale`);
}
const settingsButton = read('components/settings/primitives/SettingsButton.qml');
assert(settingsButton.includes('activeFocusOnTab: root.enabled')
  && settingsButton.includes('Accessible.role: Accessible.Button')
  && settingsButton.includes('Qt.Key_Return')
  && settingsButton.includes('Qt.Key_Space'),
  'reused Settings buttons remain keyboard and accessibility operable');
assert(generalQml.includes('activeFocusOnTab: true'), 'the profile-name input remains keyboard focusable');
assert(read('components/settings/primitives/SettingsTextField.qml').includes('accessibleLabel: root.settingsSearchLabel'),
  'reused searchable text fields expose an accessible label');

console.log('Settings post-refactor integration v1597: route, Save/Reset, search, lifecycle ownership, keyboard and scale PASS');
JS
