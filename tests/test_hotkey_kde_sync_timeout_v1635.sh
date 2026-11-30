#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const manager = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');
const backend = fs.readFileSync(path.join(root, 'scripts/kde_global_hotkeys.sh'), 'utf8');

assert(manager.includes('property int kdeSyncTimeoutRequestId: 0'),
  'the watchdog records the generation it protects');
assert(manager.includes('kdeSyncTimeoutRequestId = kdeSyncRequestId'),
  'each new operation binds the watchdog to its exact request generation');
assert(manager.includes('kdeSyncTimeout.interval = Math.max(1000, Number(timeoutMs || 25000))'),
  'the operation deadline is explicit and bounded');
assert(manager.includes('beginKdeSyncRequest(12000)'),
  'capture suspension uses its shorter four-call deadline');
assert(manager.includes('beginKdeSyncRequest(25000)'),
  'registration uses a bounded deadline for the full multi-call sequence');

const timeoutStart = manager.indexOf('function handleKdeSyncTimeout()');
const timeoutEnd = manager.indexOf('\n    function ', timeoutStart + 10);
const timeout = manager.slice(timeoutStart, timeoutEnd);
assert(timeout.includes('if (!kdeSyncPending || kdeSyncTimeoutRequestId !== kdeSyncRequestId)'),
  'stale watchdog events cannot cancel a newer operation');
assert(timeout.indexOf('kdeSyncRequestId += 1') < timeout.indexOf('kdeSyncProcess.running = false'),
  'the timed-out generation is invalidated before process cancellation');
assert(timeout.includes('if (kdeSyncProcess.running)\n            kdeSyncProcess.running = false'),
  'a hung helper process is explicitly stopped');
assert(timeout.includes('if (kdeBindingsSuspended)'),
  'suspend timeouts do not schedule a registration retry while intentionally suspended');
assert(timeout.includes('setKdeBackendFailure('),
  'registration timeout enters the existing bounded recovery path');
const watchdog = manager.match(/Timer \{\s*id: kdeSyncTimeout[\s\S]*?\n    \}/);
assert(watchdog && watchdog[0].includes('root.handleKdeSyncTimeout()'),
  'the watchdog invokes the generation-aware timeout handler');
assert(!watchdog[0].includes('kdeSyncReceivedProtocolOutput'),
  'partial protocol output cannot disable the hard operation deadline');
assert(backend.includes('"$BUSCTL_BIN" --timeout=2 --user call'),
  'every D-Bus method call has an independent finite timeout');
console.log('KDE hotkey operation deadlines and cancellation contract: PASS');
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
script="$ROOT/scripts/kde_global_hotkeys.sh"
token="qs-v1635-timeout-test"

output="$(bash "$script" register 501 "$token" 268435546 268435488 0 0)"
grep -Fq 'REQUEST|501' <<< "$output"
grep -Fq 'PATH|/component/quickshell_widgets' <<< "$output"
[[ "$(wc -l < "$BUSCTL_LOG")" -eq 9 ]]
while IFS= read -r call; do
  [[ "$call" == --timeout=2\ --user\ call\ * ]]
done < "$BUSCTL_LOG"

: > "$BUSCTL_LOG"
output="$(bash "$script" suspend 502 "$token")"
grep -Fq 'STATUS|SUSPENDED' <<< "$output"
[[ "$(wc -l < "$BUSCTL_LOG")" -eq 4 ]]
while IFS= read -r call; do
  [[ "$call" == --timeout=2\ --user\ call\ * ]]
done < "$BUSCTL_LOG"

printf 'KDE hotkey backend applies finite busctl timeouts to register and suspend calls: PASS\n'
