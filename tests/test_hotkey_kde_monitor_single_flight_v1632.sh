#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const manager = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');

assert(manager.includes('property bool kdeSignalMonitorRecoveryScheduled: false'),
  'recovery scheduler exposes a single-flight guard');
const scheduleStart = manager.indexOf('function scheduleKdeSignalMonitorRecovery()');
const scheduleEnd = manager.indexOf('\n    function ', scheduleStart + 10);
const schedule = manager.slice(scheduleStart, scheduleEnd);
assert(schedule.includes('|| kdeSignalMonitorRecoveryScheduled'),
  'duplicate failure notifications cannot queue another recovery');
assert(schedule.includes('|| kdeSignalMonitor.running'),
  'a healthy/running monitor cannot be scheduled for recovery');
assert(schedule.includes('kdeSignalMonitorRecoveryScheduled = true'),
  'the guard is set before starting the timer');
assert(schedule.includes('kdeSignalMonitorRecoveryTimer.restart()'),
  'the first failure schedules bounded recovery');

const recoveryTimerStart = manager.indexOf('id: kdeSignalMonitorRecoveryTimer');
const recoveryTimerEnd = manager.indexOf('\n    Timer {', recoveryTimerStart);
const recoveryTimer = manager.slice(recoveryTimerStart, recoveryTimerEnd);
assert(recoveryTimer.includes('root.kdeSignalMonitorRecoveryScheduled = false'),
  'the queued state is cleared when the timer fires');
assert(recoveryTimer.includes('if (!root.kdeSession || root.kdeSignalMonitorStopping || kdeSignalMonitor.running)\n                return'),
  'timer callback rechecks session, teardown and process state before restart');

const processStart = manager.indexOf('id: kdeSignalMonitor\n');
const processEnd = manager.indexOf('\n    Connections {', processStart);
const processBlock = manager.slice(processStart, processEnd);
assert(processBlock.includes('kdeSignalMonitorRecoveryTimer.stop()'),
  'a successful/external start cancels a queued retry');
assert(processBlock.includes('root.kdeSignalMonitorRecoveryScheduled = false'),
  'a successful start releases the single-flight guard');
assert(manager.includes('kdeSignalMonitorRecoveryScheduled = false\n        kdeSignalMonitorStartupTimer.stop()'),
  'teardown clears recovery guard along with stopping the timer');
console.log('KDE signal monitor recovery single-flight and race handling: PASS');
NODE
