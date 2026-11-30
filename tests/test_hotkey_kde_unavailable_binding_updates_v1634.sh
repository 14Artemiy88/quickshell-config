#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const read = p => fs.readFileSync(path.join(root, p), 'utf8');
const manager = read('components/hotkeys/HotkeyManager.qml');

const defer = manager.match(/function deferKdeGlobalBindingsSync\(message\)\s*\{([\s\S]*?)\n    \}/);
assert(defer, 'deferred binding synchronization has an explicit invalidation path');
const body = defer[1];
assert(body.includes('kdeSyncRequestId += 1'), 'defer advances the request generation');
assert(body.includes('kdeSyncPending = false') && body.includes('kdeSyncTimeout.stop()'),
  'defer clears pending/timeout state for the obsolete operation');
assert(body.includes('if (kdeSyncProcess.running)') && body.includes('kdeSyncProcess.running = false'),
  'an obsolete in-flight registration is stopped');
assert(body.includes('kdeSignalMonitorSyncPending = true'),
  'the newest profile binding state remains queued for backend recovery');
assert(body.includes('currentGlobalBindingSequences()')
  && body.includes('KdeStatusParser.waitingStatuses'),
  'waiting diagnostics are regenerated from the current profile bindings');

const restartBranch = manager.match(/if \(kdeBackendRestarting\)\s*\{([\s\S]*?)\n        \}/);
assert(restartBranch && restartBranch[1].includes('deferKdeGlobalBindingsSync'),
  'binding changes during KGlobalAccel owner loss invalidate old registration results');
const signalBranch = manager.match(/if \(!kdeSignalMonitorReady\)\s*\{([\s\S]*?)\n        \}/);
assert(signalBranch && signalBranch[1].includes('deferKdeGlobalBindingsSync'),
  'binding changes while the signal channel is unavailable retain only the latest state');
assert(/if \(!running && root\.kdeSession && !root\.kdeSignalMonitorStopping\)[\s\S]*?root\.deferKdeGlobalBindingsSync/.test(manager),
  'unexpected monitor exit invalidates registrations before recovery starts');
assert(manager.includes('function onHotkeyBindingsChanged() { root.syncKdeGlobalBindings() }'),
  'profile binding changes immediately apply or defer their latest desired values');
assert(manager.includes('kdeSignalMonitorSyncPending || kdeSignalMonitorWasStarted')
  && manager.includes('queueKdeGlobalBindingsSync()'),
  'a recovered signal channel queues one registration for the latest bindings');
assert(manager.includes('parsed.requestId !== String(kdeSyncRequestId)'),
  'responses from invalidated registrations cannot publish stale readiness');
console.log('KDE hotkey updates while backend unavailable: PASS');
NODE
