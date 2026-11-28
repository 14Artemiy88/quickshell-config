#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const root = process.argv[2];
const read = relative => fs.readFileSync(path.join(root, relative), 'utf8');

const registryPath = 'js/settings/SettingsPageRegistry.js';
const registrySource = read(registryPath).replace(/^\.pragma library\s*/, '');
const registryContext = {};
vm.runInNewContext(registrySource, registryContext, { filename: registryPath });
const routes = registryContext.otherPageDefinitions();
const route = id => routes.find(item => item.id === id);
const expectedTabs = {
  launcher: 4, launcherSearch: 4, launcherActions: 3,
  timers: 6, notifications: 4, notificationsDnd: 2,
  settingsWindow: 3, player: 8
};
for (const [id, count] of Object.entries(expectedTabs)) {
  assert.ok(route(id), `${id} route exists`);
  assert.strictEqual(route(id).subTabs.length, count, `${id} visible subtab metadata count`);
}

const sectionFiles = {
  launcher: ['components/settings/sections/SettingsLauncherSection.qml', 19],
  timers: ['components/settings/sections/SettingsTimersSection.qml', 9],
  notifications: ['components/settings/sections/SettingsNotificationsSection.qml', 11],
  settingsWindow: ['components/settings/sections/SettingsWindowSection.qml', 6],
  player: ['components/settings/sections/SettingsPlayerSection.qml', 7]
};
for (const [name, [relative, expectedGroups]] of Object.entries(sectionFiles)) {
  const source = read(relative);
  const count = (source.match(/^    SettingsGroup\s*\{/gm) || []).length;
  assert.strictEqual(count, expectedGroups, `${name} static top-level SettingsGroup audit snapshot`);
  assert.ok(source.includes('showFrame: true'), `${name} continues to use shared SettingsGroup frames`);
}

const launcher = read(sectionFiles.launcher[0]);
for (const pageId of ['launcher', 'launcherSearch', 'launcherTabs', 'launcherProjects', 'launcherActions', 'launcherAnimation', 'launcherApplications']) {
  assert.ok(launcher.includes(`settings-search-page:${pageId}`), `Launcher section exposes ${pageId} stable search/page root`);
}
const timers = read(sectionFiles.timers[0]);
assert.ok(timers.includes('text: "Оформление и показ"'), 'timer finish appearance remains one coherent group');
assert.ok(timers.includes('currentPageSubTabIndex === 5'), 'timer options remain on their own final subtab');

const notifications = read(sectionFiles.notifications[0]);
const notificationsDnd = read('components/settings/sections/SettingsNotificationsDndSection.qml');
assert.ok(notifications.includes('property string pageId: "notifications"'), 'Notifications section retains its route identity');
assert.ok(notifications.includes('SettingsNotificationsDndSection {'), 'Notifications page composes the extracted DND page component');
assert.ok(notificationsDnd.includes('property string pageId: "notificationsDnd"'), 'DND/history route has its own component identity');
assert.ok(notificationsDnd.includes('root.dndSubTab === 0 ? "Правила приложений" : "История уведомлений"'),
  'DND rules/history continue to share the conditional list group inside their component');
assert.strictEqual((notificationsDnd.match(/^    SettingsGroup\s*\{/gm) || []).length, 1, 'DND/history component owns exactly one shared group');
assert.ok(notifications.includes('SettingsAnimationGroup'), 'notification animations retain the shared animation primitive');

const settingsWindow = read(sectionFiles.settingsWindow[0]);
const general = read('components/settings/sections/SettingsGeneralSection.qml');
assert.ok(!settingsWindow.includes('currentPageId === "general"'),
  'Settings Window no longer owns General profile controls');
assert.ok(general.includes('currentPageId === "general" && host.currentPageSubTabIndex === 0'),
  'General profile subtab is owned by General section');
assert.ok(general.includes('currentPageId === "general" && host.currentPageSubTabIndex === 1'),
  'General storage subtab remains owned by the General section');

const playerPage = read('components/settings/pages/SettingsPlayerPage.qml');
const playerAnimation = read('components/settings/sections/SettingsPlayerAnimationSection.qml');
assert.ok(playerPage.includes('SettingsPlayerSection'), 'Player page composes the main Player section');
assert.ok(playerPage.includes('SettingsPlayerAnimationSection'), 'Player page composes a separate animation section');
assert.ok(playerAnimation.includes('currentPageSubTabIndex === 7'), 'Player animation remains on the eighth subtab');

const host = read('components/settings/SettingsPageHost.qml');
assert.ok(host.includes('Flickable {'), 'shared settings page host retains vertical scrolling');
assert.ok(host.includes('flickableDirection: Flickable.VerticalFlick'), 'settings scroll is vertical');
assert.ok(host.includes('otherFlick.contentHeight > otherFlick.height + 1'), 'scrollbar visibility follows content overflow');
assert.ok(host.includes('root.resetScroll()'), 'changing subtabs resets the scroll position');
const description = read('components/settings/primitives/SettingsDescription.qml');
assert.ok(description.includes('Config.settingsShowDescriptions'), 'helper descriptions remain controlled by the user preference');


console.log('Settings density structure, page metadata and shared scrolling: OK');
NODE
