#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const manager = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');
const parserSource = fs.readFileSync(path.join(root, 'js/hotkeys/KdeSignalParser.js'), 'utf8')
  .replace(/^\.pragma library\s*$/gm, '');
const context = {};
require('vm').runInNewContext(parserSource + '\nthis.api = { initialState, consumeLine };', context);
const consume = context.api.consumeLine;
function change(oldOwner, newOwner) {
  let state = context.api.initialState();
  const header = 'signal time=1 sender=org.freedesktop.DBus path=/org/freedesktop/DBus; interface=org.freedesktop.DBus; member=NameOwnerChanged';
  state = consume(state, header, 'quickshell_widgets').state;
  let result;
  for (const value of ['org.kde.kglobalaccel', oldOwner, newOwner]) {
    result = consume(state, `   string "${value}"`, 'quickshell_widgets');
    state = result.state;
  }
  return result;
}
const lost = change(':1.20', '');
assert.strictEqual(lost.backendOwnerChanged, true);
assert.strictEqual(lost.backendOwnerLost, true);
assert.strictEqual(lost.backendOwnerAcquired, false);
const acquired = change('', ':1.42');
assert.strictEqual(acquired.backendOwnerChanged, true);
assert.strictEqual(acquired.backendOwnerAcquired, true);
const replaced = change(':1.20', ':1.42');
assert.strictEqual(replaced.backendOwnerChanged, true);
assert.strictEqual(replaced.backendOwnerAcquired, true);
assert.strictEqual(replaced.backendOwnerLost, false);
const changedBlock = manager.slice(manager.indexOf('if (result.backendOwnerChanged)'), manager.indexOf('if (String(result.actionId'));
assert(changedBlock.includes('if (result.backendOwnerAcquired && kdeBackendRestarting)'),
  'acquisition is processed after invalidation in the same signal handler');
assert(!changedBlock.includes('} else if (result.backendOwnerAcquired'),
  'direct replacement cannot be swallowed by an else-if branch');
assert(changedBlock.indexOf('if (result.backendOwnerChanged)') < changedBlock.indexOf('if (result.backendOwnerAcquired'),
  'owner generation is invalidated before recovery is queued');
console.log('KGlobalAccel direct owner replacement recovery: PASS');
NODE
