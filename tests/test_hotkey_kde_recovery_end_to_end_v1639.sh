#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');
const root = process.argv[2];
const read = p => fs.readFileSync(path.join(root, p), 'utf8');

function loadApi(file, names) {
  const source = read(file).replace(/^\.pragma library\s*$/gm, '');
  const context = {};
  vm.runInNewContext(source + `\nthis.api = { ${names.join(', ')} };`, context);
  return context.api;
}
const signal = loadApi('js/hotkeys/KdeSignalParser.js',
  ['initialState', 'consumeLine']);
const status = loadApi('js/hotkeys/KdeStatusParser.js', ['parseOutput']);
const manager = read('components/hotkeys/HotkeyManager.qml');
const sequences = {
  'shell.toggleLauncher': 'Meta+Space',
  'shell.openDashboard': 'Ctrl+Meta+D',
  'shell.openSettings': 'Alt+Meta+S',
  'shell.toggleDnd': 'Meta+N'
};
const all = Object.keys(sequences);

function ownerTransition(state, oldOwner, newOwner) {
  const header = 'signal time=1 sender=org.freedesktop.DBus path=/org/freedesktop/DBus; interface=org.freedesktop.DBus; member=NameOwnerChanged';
  state = signal.consumeLine(state, header, 'quickshell_widgets').state;
  let result;
  for (const value of ['org.kde.kglobalaccel', oldOwner, newOwner]) {
    result = signal.consumeLine(state, `   string "${value}"`, 'quickshell_widgets');
    state = result.state;
  }
  return { state, result };
}

// 1. Verify the full D-Bus owner-loss -> acquisition sequence and direct
// owner replacement, using the production signal parser.
let signalState = signal.initialState();
let transition = ownerTransition(signalState, ':1.20', '');
assert.strictEqual(transition.result.backendOwnerLost, true);
assert.strictEqual(transition.result.backendOwnerAcquired, false);
transition = ownerTransition(transition.state, '', ':1.42');
assert.strictEqual(transition.result.backendOwnerAcquired, true);
assert.strictEqual(transition.result.backendOwnerLost, false);
transition = ownerTransition(transition.state, ':1.42', ':1.57');
assert.strictEqual(transition.result.backendOwnerChanged, true);
assert.strictEqual(transition.result.backendOwnerAcquired, true,
  'direct owner replacement must request a fresh registration');

// 2. Interpret a complete initial registration, then a mixed result where
// only one action fails. The other three must retain their healthy state.
const initialOutput = [
  'REQUEST|101',
  'RESULT|toggle_launcher|OK|268435488',
  'RESULT|open_dashboard|OK|268435489',
  'RESULT|open_settings|OK|268435490',
  'RESULT|toggle_dnd|OK|268435491',
  'PATH|/component/quickshell_widgets'
].join('\n');
const initial = status.parseOutput(initialOutput, sequences, true, all);
assert.deepStrictEqual(all.map(id => initial.statuses[id].state),
  ['active', 'active', 'active', 'active']);

const mixedOutput = [
  'REQUEST|102',
  'RESULT|toggle_launcher|OK|268435488',
  'RESULT|open_dashboard|ERROR|register-failed',
  'RESULT|open_settings|OK|268435490',
  'RESULT|toggle_dnd|OK|268435491',
  'PATH|/component/quickshell_widgets'
].join('\n');
const mixed = status.parseOutput(mixedOutput, sequences, true, all);
assert.strictEqual(mixed.statuses['shell.toggleLauncher'].state, 'active');
assert.strictEqual(mixed.statuses['shell.openDashboard'].state, 'error');
assert.strictEqual(mixed.statuses['shell.openSettings'].state, 'active');
assert.strictEqual(mixed.statuses['shell.toggleDnd'].state, 'active');
assert.deepStrictEqual(Array.from(mixed.retryableActionIds), ['shell.openDashboard']);

// 3. A targeted recovery must only produce a result for the failed action;
// manager merge logic must retain all non-target statuses from the prior run.
const targeted = status.parseOutput([
  'REQUEST|103',
  'RESULT|open_dashboard|OK|268435489',
  'PATH|/component/quickshell_widgets'
].join('\n'), sequences, true, ['shell.openDashboard']);
assert.deepStrictEqual(Object.keys(targeted.statuses), ['shell.openDashboard']);
assert.strictEqual(targeted.statuses['shell.openDashboard'].state, 'active');

// 4. Assert that the real manager composes these stages with generation
// guards, owner recovery, per-action retry, and status preservation.
assert(manager.includes('if (parsed.requestId !== String(kdeSyncRequestId) || !parsed.hasProtocolOutput)'),
  'late responses must not publish after a newer request generation');
assert(manager.includes('result.backendOwnerChanged')
  && manager.includes('result.backendOwnerAcquired && kdeBackendRestarting'),
  'owner loss/acquisition must invalidate old state and trigger recovery');
assert(manager.includes('kdeRecoveryActionIds = parsed.retryableActionIds.slice()'),
  'only actions marked transient by the parser enter targeted recovery');
assert(manager.includes('kdeSyncTargetActionIds.indexOf(actionId) >= 0\n                ? parsed.statuses[actionId] : kdeGlobalBindingsStatus[actionId]'),
  'targeted recovery must preserve non-target action statuses');
assert(manager.includes('kdeSignalMonitorSyncPending = true')
  && manager.includes('queueKdeGlobalBindingsSync()'),
  'signal-monitor readiness and owner acquisition must queue a fresh sync');
console.log('KDE owner lifecycle -> mixed registration -> targeted recovery: PASS');
NODE

cat > "$TMP/busctl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
args=("$@")
joined=" $* "
if [[ "$joined" == *" doRegister "* ]]; then
  for i in "${!args[@]}"; do
    if [[ "${args[$i]}" == "quickshell_widgets" ]]; then
      action="${args[$((i + 1))]:-}"
      [[ -n "${FAIL_ACTION:-}" && "$action" == "$FAIL_ACTION" ]] && exit 1
      break
    fi
  done
elif [[ "$joined" == *" getComponent "* ]]; then
  printf 'o "/component/quickshell_widgets"\n'
elif [[ "$joined" == *" setShortcutKeys "* ]]; then
  code="${args[-2]}"
  printf 'a(ai) 1 1 %s\n' "$code"
fi
MOCK
chmod +x "$TMP/busctl"
export BUSCTL="$TMP/busctl"
export XDG_RUNTIME_DIR="$TMP/runtime"
mkdir -p "$XDG_RUNTIME_DIR"

# 5. Exercise the production helper through a mixed backend result, followed
# by a filtered retry that touches only the failed action.
initial="$(bash "$ROOT/scripts/kde_global_hotkeys.sh" register 201 manager-v1639 268435488 268435489 268435490 268435491)"
grep -Fq 'REQUEST|201' <<< "$initial"
[[ "$(grep -c 'RESULT|.*|OK|' <<< "$initial")" -eq 4 ]]

mixed="$(FAIL_ACTION=open_dashboard bash "$ROOT/scripts/kde_global_hotkeys.sh" register 202 manager-v1639 268435488 268435489 268435490 268435491)" || mixed_exit=$?
[[ "${mixed_exit:-0}" -eq 1 ]]
grep -Fq 'RESULT|toggle_launcher|OK|268435488' <<< "$mixed"
grep -Fq 'RESULT|open_dashboard|ERROR|register-failed' <<< "$mixed"
grep -Fq 'RESULT|open_settings|OK|268435490' <<< "$mixed"
grep -Fq 'RESULT|toggle_dnd|OK|268435491' <<< "$mixed"

retry="$(bash "$ROOT/scripts/kde_global_hotkeys.sh" register 203 manager-v1639 268435488 268435489 268435490 268435491 open_dashboard)"
grep -Fq 'REQUEST|203' <<< "$retry"
grep -Fq 'RESULT|open_dashboard|OK|268435489' <<< "$retry"
[[ "$(grep -c '^RESULT|' <<< "$retry")" -eq 1 ]]

printf 'KDE production backend initial/mixed/targeted recovery sequence: PASS\n'
