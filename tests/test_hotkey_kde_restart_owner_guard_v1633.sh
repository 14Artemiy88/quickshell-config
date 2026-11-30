#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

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
old_token="qs-old-manager"
new_token="qs-new-manager"

# The new Quickshell instance registers after the old one has scheduled its
# detached suspend. The old cleanup must not deactivate the new registration.
output="$(bash "$script" register 101 "$old_token" 268435546 268435488 0 0)"
grep -Fq 'REQUEST|101' <<< "$output"
output="$(bash "$script" register 201 "$new_token" 268435547 268435489 0 0)"
grep -Fq 'REQUEST|201' <<< "$output"
owner_file="$XDG_RUNTIME_DIR/quickshell-widgets-kde-hotkeys-${UID}/owner"
[[ "$(cat "$owner_file")" == "$new_token" ]]
[[ "$(stat -c '%a' "$(dirname "$owner_file")")" == "700" ]]

: > "$BUSCTL_LOG"
output="$(bash "$script" suspend 102 "$old_token")"
grep -Fq 'REQUEST|102' <<< "$output"
grep -Fq 'STATUS|SKIPPED|STALE_OWNER' <<< "$output"
! grep -Fq 'setInactive' "$BUSCTL_LOG"
[[ "$(cat "$owner_file")" == "$new_token" ]]

# The current owner can still suspend itself (e.g. during key capture).
output="$(bash "$script" suspend 202 "$new_token")"
grep -Fq 'REQUEST|202' <<< "$output"
grep -Fq 'STATUS|SUSPENDED' <<< "$output"
[[ "$(grep -c 'setInactive as 4' "$BUSCTL_LOG")" -eq 4 ]]
[[ ! -e "$owner_file" ]]

# A newer manager can claim ownership again after the current instance suspends.
output="$(bash "$script" register 301 "$new_token" 268435546 0 0 0)"
grep -Fq 'REQUEST|301' <<< "$output"
[[ "$(cat "$owner_file")" == "$new_token" ]]

node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const manager = fs.readFileSync(path.join(root, 'components/hotkeys/HotkeyManager.qml'), 'utf8');
const script = fs.readFileSync(path.join(root, 'scripts/kde_global_hotkeys.sh'), 'utf8');
assert(manager.includes('readonly property string kdeManagerInstanceToken'), 'each manager lifetime must own a unique token');
assert(manager.includes('String(registrationRequestId), kdeManagerInstanceToken'), 'registration must claim the current manager token');
assert(manager.includes('String(suspendRequestId),\n                    kdeManagerInstanceToken'), 'capture suspension must be scoped to its manager');
assert(manager.includes('String(kdeSyncRequestId + 1), kdeManagerInstanceToken'), 'destruction cleanup must carry the old manager token');
assert(script.includes('flock -x 9'), 'register/suspend operations must be serialized');
assert(script.includes('STATUS|SKIPPED|STALE_OWNER'), 'stale shutdowns must be ignored');
assert(script.includes('active_token') && script.includes('instance_token'), 'suspension must verify ownership');
console.log('KDE hotkey manager restart ownership guard: PASS');
NODE

printf 'KDE hotkey stale shutdown after manager restart: PASS\n'
