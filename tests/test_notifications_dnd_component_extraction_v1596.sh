#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'JS'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
const parentPath = 'components/settings/sections/SettingsNotificationsSection.qml';
const childPath = 'components/settings/sections/SettingsNotificationsDndSection.qml';
const parent = read(parentPath);
const child = read(childPath);
const pageContent = read('components/settings/SettingsPageContent.qml');

assert(parent.includes('SettingsNotificationsDndSection {'), 'Notifications page composes its dedicated DND/history component');
assert.strictEqual((parent.match(/SettingsNotificationsDndSection\s*\{/g) || []).length, 1,
  'the parent owns one extracted component instance');
assert(parent.includes('host: root.host') && parent.includes('settings: root.settings') && parent.includes('pageId: root.pageId'),
  'host, settings service and stable route identity are forwarded');
assert(parent.includes('root.pageId === "notificationsDnd"'), 'the extracted route is gated to notificationsDnd');
assert(pageContent.includes('pageId: "notifications"') && pageContent.includes('pageId: "notificationsDnd"'),
  'the existing page instances and stable route IDs are unchanged');

for (const marker of [
  'function normalizedDndRuleIds(value)',
  'function migrateLegacyDndCharacterRules()',
  'function setDndApplicationRule(kind, appIds, enabled, legacyAliases)',
  'function removeDndApplication(entry)',
  'NotificationAppSearch.buildRows(',
  'NotificationAppCatalog.summarizeSenders(',
  'Component.onCompleted: Qt.callLater(root.migrateLegacyDndCharacterRules)',
  'notifications-dnd-sender-search',
  'notifications-history-limit',
  'notifications-history-retention',
  'notifications-dnd-history-ignore-',
  'Правила приложений',
  'История уведомлений'
]) assert(child.includes(marker), `extracted component retains ${marker}`);
assert(!parent.includes('NotificationAppSearch.buildRows(') && !parent.includes('function setDndApplicationRule'),
  'DND-specific model and rule handlers are no longer duplicated in the main Notifications section');
assert(!child.includes('notificationsDoNotDisturbCheck'), 'the DND master switch remains in Notifications > Behavior');
assert(parent.includes('notificationsDoNotDisturbCheck') && parent.includes('heading: "Режим Не беспокоить"'),
  'the DND master switch remains on the original Behavior subtab');
assert.strictEqual((child.match(/^    SettingsGroup\s*\{/gm) || []).length, 1,
  'the two DND/history subtabs retain their shared conditional SettingsGroup');

// Basic delimiter validation for both QML files, ignoring comments and quoted strings.
function assertBalanced(source, file) {
  const stack = [];
  let state = 'code';
  for (let i = 0; i < source.length; i++) {
    const c = source[i], n = source[i + 1];
    if (state === 'line') { if (c === '\n') state = 'code'; continue; }
    if (state === 'block') { if (c === '*' && n === '/') { state = 'code'; i++; } continue; }
    if (state === 'single' || state === 'double') {
      if (c === '\\') { i++; continue; }
      if ((state === 'single' && c === "'") || (state === 'double' && c === '"')) state = 'code';
      continue;
    }
    if (c === '/' && n === '/') { state = 'line'; i++; continue; }
    if (c === '/' && n === '*') { state = 'block'; i++; continue; }
    if (c === "'") { state = 'single'; continue; }
    if (c === '"') { state = 'double'; continue; }
    if ('({['.includes(c)) stack.push(c);
    else if (')}]'.includes(c)) {
      const expected = ({ ')': '(', '}': '{', ']': '[' })[c];
      assert.strictEqual(stack.pop(), expected, `${file}: matching ${c} at offset ${i}`);
    }
  }
  assert.strictEqual(state, 'code', `${file}: no unterminated comment or string`);
  assert.deepStrictEqual(stack, [], `${file}: all QML delimiters are balanced`);
}
assertBalanced(parent, parentPath);
assertBalanced(child, childPath);
console.log('Notifications DND/history component extraction, page ownership and QML delimiter checks: OK');
JS
