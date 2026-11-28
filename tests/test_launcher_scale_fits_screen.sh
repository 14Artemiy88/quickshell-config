#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'JS'
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const root = process.argv[2];
const helperPath = path.join(root, 'js/launcher/LauncherGeometry.js');
const helperSource = fs.readFileSync(helperPath, 'utf8').replace(/^\.pragma library\s*/m, '');
const helper = {};
vm.createContext(helper);
vm.runInContext(helperSource, helper);
const launcher = fs.readFileSync(path.join(root, 'components/launcher/Launcher.qml'), 'utf8');

assert.match(launcher, /import "\.\.\/\.\.\/js\/launcher\/LauncherGeometry\.js" as LauncherGeometry/);
assert.match(launcher, /launcherEffectiveUiScale:\s*LauncherGeometry\.fitScale\(/);
assert.match(launcher, /launcherPositionX:\s*LauncherGeometry\.itemPosition\(/);
assert.match(launcher, /launcherPositionY:\s*LauncherGeometry\.itemPosition\(/);
assert.ok(launcher.includes('scale: (entranceReady ? 1.0 : 0.97) * root.launcherEffectiveUiScale'));

const fit = helper.fitScale;
const position = helper.itemPosition;
const scenarios = [
  { label: '1920x1080 at 150%', request: 1.5, width: 1920, height: 1080, expected: 1.5 },
  { label: '1366x768 at 150%', request: 1.5, width: 1366, height: 768, expected: 1.2 },
  { label: '1024x600 at 150%', request: 1.5, width: 1024, height: 600, expected: 0.9375 },
  { label: '1920x1080 at 75%', request: 0.75, width: 1920, height: 1080, expected: 0.75 },
  { label: '640x480 at 150%', request: 1.5, width: 640, height: 480, expected: 0.75 },
];
for (const scenario of scenarios) {
  const actual = fit(scenario.request, 720, 640, scenario.width, scenario.height);
  assert.ok(Math.abs(actual - scenario.expected) < 1e-9, `${scenario.label}: expected ${scenario.expected}, got ${actual}`);
  assert.ok(720 * actual <= scenario.width + 1e-9, `${scenario.label}: launcher width must fit`);
  assert.ok(640 * actual <= scenario.height + 1e-9, `${scenario.label}: launcher height must fit`);
}

// Saved coordinates are visual edges, and must remain inside the monitor even
// after a larger scale is requested or the screen resolution changes.
const scale = fit(1.5, 720, 640, 1366, 768);
const x = position(1300, 720, scale, 1366);
const y = position(300, 640, scale, 768);
const insetX = (720 * scale - 720) / 2;
const insetY = (640 * scale - 640) / 2;
const visualLeft = x - insetX;
const visualTop = y - insetY;
assert.ok(visualLeft >= 0 && visualLeft + 720 * scale <= 1366 + 1e-9, 'saved X is clamped to screen bounds');
assert.ok(visualTop >= 0 && visualTop + 640 * scale <= 768 + 1e-9, 'saved Y is clamped to screen bounds');

// Unset geometry remains centered and uses the same transform-origin offset.
const centeredX = position(-999999, 720, 1.5, 1920);
const centeredY = position(-999999, 640, 1.5, 1080);
assert.equal(centeredX - (1080 - 720) / 2, 420);
assert.equal(centeredY - (960 - 640) / 2, 60);
console.log('PASS: Launcher effective scale and saved/default position stay within screen bounds at 75–150%.');
JS
