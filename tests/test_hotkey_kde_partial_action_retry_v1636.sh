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
const source = read('js/hotkeys/KdeStatusParser.js').replace(/^\.pragma library\s*$/gm, '');
const context = {};
vm.runInNewContext(source + '\nthis.api = { parseOutput };', context);
const parseOutput = context.api.parseOutput;
const sequences = {
  'shell.toggleLauncher': 'Meta+Space',
  'shell.openDashboard': 'Ctrl+Meta',
  'shell.openSettings': 'Alt+S',
  'shell.toggleDnd': 'Meta+N'
};

let parsed = parseOutput([
  'REQUEST|91',
  'RESULT|toggle_launcher|OK|268435488',
  'RESULT|open_dashboard|ERROR|registration-failed',
  'RESULT|open_settings|CONFLICT|134217808',
  'RESULT|toggle_dnd|ERROR|clear-failed'
].join('\n'), sequences, true);
assert.strictEqual(parsed.statuses['shell.toggleLauncher'].state, 'active');
assert.strictEqual(parsed.statuses['shell.openDashboard'].state, 'error');
assert.strictEqual(parsed.statuses['shell.openSettings'].state, 'conflict');
assert.strictEqual(parsed.statuses['shell.toggleDnd'].state, 'error');
assert.deepStrictEqual(Array.from(parsed.retryableActionIds), [
  'shell.openDashboard', 'shell.toggleDnd'
], 'only transient per-action errors are eligible for retry');

parsed = parseOutput([
  'REQUEST|92',
  'RESULT|open_dashboard|OK|268435488',
  'BACKEND|ERROR|не удалось получить D-Bus component path'
].join('\n'), sequences, true, ['shell.openDashboard']);
assert.deepStrictEqual(Object.keys(parsed.statuses), ['shell.openDashboard'],
  'a targeted response must not invent states for actions outside this retry');
assert.strictEqual(parsed.statuses['shell.openDashboard'].state, 'active');
assert.strictEqual(parsed.retryable, false,
  'an ancillary component-path diagnostic must not retry successful registrations');

parsed = parseOutput('REQUEST|93\nBACKEND|ERROR|busctl не найден', sequences, true,
  ['shell.openDashboard', 'shell.openSettings']);
assert.deepStrictEqual(Array.from(parsed.retryableActionIds), [
  'shell.openDashboard', 'shell.openSettings'
], 'backend unavailability retries only assigned actions in the current target set');

parsed = parseOutput('REQUEST|94\nRESULT|toggle_launcher|OK|1', sequences, true);
assert(!parsed.retryableActionIds.includes('shell.openDashboard'),
  'silence alone does not trigger futile retries for malformed input without a backend failure');

const manager = read('components/hotkeys/HotkeyManager.qml');
assert(manager.includes('property var kdeSyncTargetActionIds: []')
  && manager.includes('property var kdeRecoveryActionIds: []'),
  'the in-flight scope and recovery scope are tracked separately');
assert(manager.includes('if (parsed.retryable)')
  && manager.includes('parsed.retryableActionIds && parsed.retryableActionIds.length > 0')
  && manager.includes('kdeRecoveryActionIds = parsed.retryableActionIds.slice()'),
  'only parser-identified failed actions enter the retry queue');
assert(manager.includes('output, currentGlobalBindingSequences(), Settings.notifications, kdeSyncTargetActionIds'),
  'parser receives the precise action scope of the current process');
assert(manager.includes('kdeSyncTargetActionIds.indexOf(actionId) >= 0')
  && manager.includes('var targeted = targets.indexOf(actionId) >= 0')
  && manager.includes('kdeGlobalBindingsStatus[actionId]'),
  'results outside a targeted retry retain their previously published status');
assert(manager.includes('targetUniqueIds.join(",")')
  && manager.includes('registrationArgs.push(targetUniqueIds.join(","))'),
  'targeted retries pass an action filter to the backend helper');
console.log('KDE per-action partial recovery and status preservation: PASS');
NODE

cat > "$TMP/busctl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$BUSCTL_LOG"
case " $* " in
  *" getComponent "*) printf 'o "/component/quickshell_widgets"\n' ;;
  *" setShortcutKeys "*)
    code="${@: -2:1}"
    if [[ "$code" == "0" ]]; then printf 'a(ai) 0\n'; else printf 'a(ai) 1 1 %s\n' "$code"; fi
    ;;
  *) : ;;
esac
MOCK
chmod +x "$TMP/busctl"
export BUSCTL="$TMP/busctl"
export BUSCTL_LOG="$TMP/busctl.log"
export XDG_RUNTIME_DIR="$TMP/runtime"

output="$(bash "$ROOT/scripts/kde_global_hotkeys.sh" register 501 qs-v1636-filter-test \
  268435488 268435489 268435490 268435491 open_settings,toggle_dnd)"
grep -Fq 'REQUEST|501' <<< "$output"
grep -Fq 'RESULT|open_settings|OK|268435490' <<< "$output"
grep -Fq 'RESULT|toggle_dnd|OK|268435491' <<< "$output"
! grep -Fq 'RESULT|toggle_launcher|' <<< "$output"
! grep -Fq 'RESULT|open_dashboard|' <<< "$output"
grep -Fq 'open_settings' "$BUSCTL_LOG"
grep -Fq 'toggle_dnd' "$BUSCTL_LOG"
! grep -Fq 'toggle_launcher' "$BUSCTL_LOG"
! grep -Fq 'open_dashboard' "$BUSCTL_LOG"
[[ "$(wc -l < "$BUSCTL_LOG")" -eq 5 ]]

printf 'KDE backend selectively registers only requested actions: PASS\n'
