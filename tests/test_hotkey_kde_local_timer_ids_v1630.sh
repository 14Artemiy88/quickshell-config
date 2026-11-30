#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const file = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');
const timers = ['kdeSignalLegacySuppressionTimer', 'kdeSignalMonitorStartupTimer'];
for (const timer of timers) {
  assert(new RegExp('\\bid: ' + timer + '\\b').test(file), `${timer} remains a locally declared QML id`);
  assert(!new RegExp('root\\.' + timer + '\\b').test(file), `${timer} is never accessed as a root property`);
}
assert(file.includes('kdeSignalLegacySuppressionTimer.stop()'), 'legacy suppression timer uses its QML id');
assert(file.includes('kdeSignalMonitorStartupTimer.restart()'), 'startup timer restart uses its QML id');
assert(file.includes('kdeSignalMonitorStartupTimer.stop()'), 'startup timer stop uses its QML id');
console.log('KDE hotkey local Timer id references: PASS');
NODE
