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
const source = read('js/hotkeys/KdeStatusParser.js').replace(/^\.pragma library\s*$/gm, '');
const context = {};
vm.runInNewContext(source + '\nthis.api = { parseOutput, localFallbackStatuses, suspendedStatuses, failureStatuses };', context);
const api = context.api;
const sequences = {
  'shell.toggleLauncher': 'Meta+Space',
  'shell.openDashboard': 'Ctrl+Meta',
  'shell.openSettings': 'Alt+S',
  'shell.toggleDnd': 'Meta+N'
};

let parsed = api.parseOutput([
  'RESULT|toggle_launcher|CONFLICT|268435488',
  'RESULT|open_dashboard|CONFLICT|402653184',
  'RESULT|open_settings|OK|134217808',
  'RESULT|toggle_dnd|OK|268435470'
].join('\n'), sequences, true);
assert.strictEqual(parsed.statuses['shell.toggleLauncher'].state, 'conflict');
assert(parsed.statuses['shell.toggleLauncher'].message.includes('Локальный fallback остаётся доступен внутри Quickshell'),
  'main-key conflicts retain a local in-shell fallback');
assert.strictEqual(parsed.statuses['shell.openSettings'].message, 'Глобально зарегистрировано в KDE.');
assert.strictEqual(parsed.statuses['shell.openDashboard'].state, 'conflict');
assert(
  parsed.statuses['shell.openDashboard'].message.includes('занято другим глобальным shortcut')
    && !parsed.statuses['shell.openDashboard'].message.includes('Локальный fallback'),
  'modifier-only KDE conflicts must not promise a local fallback'
);
assert.deepStrictEqual(Array.from(parsed.conflicts), ['shell.toggleLauncher', 'shell.openDashboard']);
assert.strictEqual(parsed.statuses['shell.toggleDnd'].state, 'active');

parsed = api.parseOutput('RESULT|toggle_dnd|DISABLED|0', sequences, false);
assert.strictEqual(parsed.statuses['shell.toggleDnd'].state, 'inactive');
assert(parsed.statuses['shell.toggleDnd'].message.includes('Уведомления'));
assert.strictEqual(parsed.statuses['shell.toggleLauncher'].state, 'unknown',
  'missing assigned registrations are reported rather than silently shown as ready');

parsed = api.parseOutput('STATUS|SUSPENDED', sequences, true);
assert.strictEqual(parsed.suspended, true);
for (const id of Object.keys(sequences))
  assert.strictEqual(parsed.statuses[id].state, 'suspended');

const local = api.localFallbackStatuses(sequences, true);
assert.strictEqual(local['shell.toggleLauncher'].state, 'local');
assert(local['shell.toggleLauncher'].message.includes('когда Settings и Dashboard закрыты'),
  'local fallback status describes its active context');
assert.strictEqual(local['shell.openDashboard'].state, 'unsupported',
  'modifier-only shortcuts are not reported as working in the local Qt fallback');
const failed = api.failureStatuses(sequences, true, 'service unavailable');
assert.strictEqual(failed['shell.toggleLauncher'].state, 'error');
assert(failed['shell.openDashboard'].message.includes('fallback для сочетаний только из модификаторов недоступен'));

const manager = read('components/hotkeys/HotkeyManager.qml');
const widget = read('components/settings/SettingsWidget.qml');
const section = read('components/settings/sections/SettingsHotkeysSection.qml');
const rows = read('components/settings/sections/HotkeyActionRows.qml');
assert(manager.includes('KdeStatusParser.parseOutput')
  && manager.includes('var mergedStatuses = ({})')
  && manager.includes('setKdeActionBackendStatuses(mergedStatuses)'),
  'manager publishes parsed per-action KDE states to Settings');
assert(manager.includes('KdeStatusParser.localFallbackStatuses')
  && manager.includes('KdeStatusParser.suspendedStatuses')
  && manager.includes('KdeStatusParser.failureStatuses'),
  'local, suspended and failed backend states are represented explicitly');
assert(widget.includes('property var hotkeyActionBackendStates: ({})'),
  'SettingsWidget exposes per-action backend states');
assert(section.includes('function backendStatusForAction(actionId)')
  && section.includes('function backendStatusColor(state)'),
  'Settings controller provides per-action status and severity');
assert(section.includes('Под каждым назначенным глобальным действием отображается фактический статус регистрации'),
  'Settings explains where per-action backend status appears');
assert(rows.includes('backendState.message')
  && rows.includes('backendStatusColor(backendState.state)')
  && rows.includes('currentSequence(modelData.id).length > 0'),
  'assigned global actions display their own backend status under the row');
assert(rows.includes('SettingsRow {') && rows.includes('SettingsButton {'),
  'status presentation does not replace or reorder the existing hotkey controls');
console.log('Per-action KDE global shortcut diagnostics and local fallback status: PASS');
NODE
