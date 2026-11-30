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
const source = read('js/hotkeys/KdeSignalParser.js').replace(/^\.pragma library\s*$/gm, '');
const context = {};
vm.runInNewContext(source + '\nthis.api = { initialState, consumeLine, expireLegacySuppression };', context);
const parser = context.api;

let state = parser.initialState();
let result = parser.consumeLine(state,
  'signal time=1 sender=:1.5 path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=pressed',
  'quickshell_widgets');
state = result.state;
result = parser.consumeLine(state, '   string "open_dashboard"', 'quickshell_widgets');
state = result.state;
assert.strictEqual(result.actionId, 'open_dashboard', 'modern signal dispatches immediately');
assert.strictEqual(state.suppressLegacyAction, 'open_dashboard', 'modern signal arms short-lived legacy dedupe');

result = parser.consumeLine(state,
  'signal time=2 sender=:1.5 path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=globalShortcutPressed',
  'quickshell_widgets');
state = result.state;
result = parser.consumeLine(state, '   string "quickshell_widgets"', 'quickshell_widgets');
state = result.state;
result = parser.consumeLine(state, '   string "open_dashboard"', 'quickshell_widgets');
state = result.state;
assert.strictEqual(result.actionId, '', 'immediate legacy companion is suppressed');
assert.strictEqual(result.skippedLegacy, true);

state = parser.expireLegacySuppression(state);
assert.strictEqual(state.suppressLegacyAction, '', 'expired marker cannot suppress a later key');
result = parser.consumeLine(state,
  'signal time=3 sender=:1.5 path=/component/quickshell_widgets; interface=org.kde.kglobalaccel.Component; member=globalShortcutPressed',
  'quickshell_widgets');
state = result.state;
result = parser.consumeLine(state, '   string "quickshell_widgets"', 'quickshell_widgets');
state = result.state;
result = parser.consumeLine(state, '   string "open_dashboard"', 'quickshell_widgets');
assert.strictEqual(result.actionId, 'open_dashboard', 'a later real legacy event is not swallowed');

const manager = read('components/hotkeys/HotkeyManager.qml');
assert(manager.includes('function scheduleKdeSignalMonitorRecovery()'), 'signal monitor has a dedicated recovery scheduler');
assert(manager.includes('var delays = [1000, 2000, 4000, 8000, 15000, 30000]'), 'signal monitor retries use bounded backoff');
assert(manager.includes('onRunningChanged:') && manager.includes('root.scheduleKdeSignalMonitorRecovery()'),
  'unexpected process exit and failed start schedule recovery');
assert(manager.includes('kdeSignalMonitor.running = true'), 'the monitor is restarted after the recovery delay');
assert(manager.includes('onStarted:') && manager.includes('root.kdeSignalState = KdeSignalParser.initialState()'),
  'every new monitor session starts with a clean parser state');
assert(manager.includes('var isReconnect = root.kdeSignalMonitorWasStarted')
    && manager.includes('root.syncKdeGlobalBindings()'), 'a recovered signal channel revalidates KGlobalAccel registrations');
assert(manager.includes('kdeSignalMonitorHealthyTimer.restart()')
    && manager.includes('interval: 60000'), 'a stable monitor session resets accumulated retry backoff');
assert(manager.includes('kdeSignalLegacySuppressionTimer')
    && manager.includes('KdeSignalParser.expireLegacySuppression'), 'legacy dedupe expires after the correlation window');
assert(manager.includes('kdeSignalMonitorStopping = true'), 'shutdown prevents scheduling a new monitor');
console.log('KDE signal monitor lifecycle, bounded recovery and duplicate guard: PASS');
NODE
