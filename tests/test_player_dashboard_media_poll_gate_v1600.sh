#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'NODE'
const fs = require('fs');
const path = require('path');
const assert = require('assert');
const root = process.argv[2];
const player = fs.readFileSync(path.join(root, 'components/Player.qml'), 'utf8');
const defaults = fs.readFileSync(path.join(root, 'js/settings/SettingsDefaults.js'), 'utf8');
const shell = fs.readFileSync(path.join(root, 'shell.qml'), 'utf8');

assert.match(player, /readonly property bool dashboardMediaActive:\s*root\.dashboardActive\s*&&\s*Array\.isArray\(Config\.dashboardVisibleCards\)\s*&&\s*Config\.dashboardVisibleCards\.indexOf\("media"\)\s*>=\s*0/,
  'Dashboard media polling must depend on the media card being visible');
assert.match(player, /running: Settings\.loaded && Settings\.player && root\.dashboardMediaActive/,
  'the secondary Player process timer must stop when the Dashboard media card is hidden');
assert.match(player, /onTriggered: if \(Settings\.player && root\.dashboardMediaActive && !dashboardPlayersProc\.running\)/,
  'the timer callback must use the same media-card gate');
assert.match(player, /if \(root\.dashboardMediaActive && Settings\.player\)\s*root\.setDashboardPlayers/,
  'stale process output must not repopulate a hidden Dashboard media card');
assert.match(player, /onDashboardMediaActiveChanged:\s*\{\s*if \(!root\.dashboardMediaActive\)/,
  'closing Dashboard or hiding Media must clear dashboard-only snapshots');
assert.match(player, /Settings\.loaded && Settings\.player && root\.dashboardMediaActive && !dashboardPlayersProc\.running/,
  'player/load change handlers must not restart the dashboard poller for a hidden card');
assert.match(defaults, /dashboardVisibleCards:\s*\[[^\]]*"media"/,
  'the existing default Dashboard layout must keep Media enabled');
assert.match(shell, /dashboardActive:\s*Settings\.dashboard && shell\.dashboardVisible/,
  'the Dashboard lifecycle signal must remain connected to Player');
console.log('PASS: Dashboard all-player polling is gated by the actual Media card visibility');
NODE
