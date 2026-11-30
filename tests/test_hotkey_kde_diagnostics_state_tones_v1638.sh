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
vm.runInNewContext(source + '\nthis.api = { presentationTone };', context);
const tone = context.api.presentationTone;

for (const state of ['active', 'local'])
  assert.strictEqual(tone(state), 'success', `${state} is a healthy/usable state`);
for (const state of ['conflict', 'error'])
  assert.strictEqual(tone(state), 'danger', `${state} is a hard failure`);
for (const state of ['unknown', 'warning'])
  assert.strictEqual(tone(state), 'warning', `${state} needs attention but is not confirmed failure`);
for (const state of ['connecting', 'suspended', 'inactive', 'unsupported', 'unassigned', '', 'future-state'])
  assert.strictEqual(tone(state), 'muted', `${state} must not be styled as a failure`);

const manager = read('components/hotkeys/HotkeyManager.qml');
const widget = read('components/settings/SettingsWidget.qml');
const section = read('components/settings/sections/SettingsHotkeysSection.qml');
const rows = read('components/settings/sections/HotkeyActionRows.qml');
assert(manager.includes('property string kdeBackendRegistrationState: ""')
  && manager.includes('property string kdeSignalMonitorIssueState: ""'),
  'registration and signal-monitor diagnoses have independent state fields');
assert(manager.includes('settingsHost.hotkeyBackendStatusState = overallState'),
  'the manager publishes a machine-readable overall status alongside its message');
assert(manager.includes('setKdeBackendStatus(') && manager.includes('"connecting"')
  && manager.includes('"suspended"') && manager.includes('"conflict"')
  && manager.includes('"active"') && manager.includes('"error"'),
  'backend transitions publish explicit semantic states');
assert(manager.includes('setKdeSignalMonitorIssue(') && manager.includes('"warning"'),
  'signal-monitor recovery publishes warning state independently');
assert(widget.includes('property string hotkeyBackendStatusState: ""'),
  'SettingsWidget exposes the global backend state');
assert(section.includes('KdeStatusParser.presentationTone(state)')
  && section.includes('root.backendStatusColor(root.host.hotkeyBackendStatusState)'),
  'global and per-action statuses share the semantic color mapping');
assert(!section.includes('indexOf("не принял")') && !section.includes('indexOf("Не удалось")'),
  'status color no longer depends on Russian message substring matching');
assert(rows.includes('backendStatusColor(backendState.state)'),
  'each action keeps its own status tone');
console.log('KDE diagnostics state/tone mapping and Settings propagation: PASS');
NODE
