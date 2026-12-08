#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

cat > "$TMP/busctl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$BUSCTL_LOG"
case " $* " in
  *" getComponent "*) printf 'o "/component/quickshell_widgets"\n' ;;
  *" setInactive "*)
    if [[ "${BUSCTL_FAIL_INACTIVE:-}" == "toggle_launcher" && " $* " == *" quickshell_widgets toggle_launcher "* ]]; then
      exit 1
    fi
    ;;
  *" setShortcut "*)
    code="${@: -2:1}"
    if [[ "$code" == "0" ]]; then printf 'ai 0\n'; else printf 'ai 1 %s\n' "$code"; fi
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
output="$(bash "$script" register 101 "$old_token" 268435546 268435488 0 0 0)"
grep -Fq 'REQUEST|101' <<< "$output"
output="$(bash "$script" register 201 "$new_token" 268435547 268435489 0 0 0)"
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
[[ "$(grep -c 'setInactive as 4' "$BUSCTL_LOG")" -eq 5 ]]
[[ ! -e "$owner_file" ]]

# A newer manager can claim ownership again after the current instance suspends.
output="$(bash "$script" register 301 "$new_token" 268435546 0 0 0 0)"
grep -Fq 'REQUEST|301' <<< "$output"
[[ "$(cat "$owner_file")" == "$new_token" ]]

# A failure for one action must not short-circuit teardown of the remaining
# global shortcuts, and partial suspension must retain the current owner token.
: > "$BUSCTL_LOG"
if output="$(BUSCTL_FAIL_INACTIVE=toggle_launcher bash "$script" suspend 302 "$new_token")"; then
    printf 'KDE hotkey teardown unexpectedly accepted a partial suspension\n' >&2
    exit 1
fi
grep -Fq 'REQUEST|302' <<< "$output"
grep -Fq 'STATUS|PARTIAL_SUSPEND' <<< "$output"
[[ "$(grep -c 'setInactive as 4' "$BUSCTL_LOG")" -eq 5 ]]
[[ "$(cat "$owner_file")" == "$new_token" ]]

# A later full teardown can still complete and release the ownership marker.
: > "$BUSCTL_LOG"
output="$(bash "$script" suspend 303 "$new_token")"
grep -Fq 'REQUEST|303' <<< "$output"
grep -Fq 'STATUS|SUSPENDED' <<< "$output"
[[ "$(grep -c 'setInactive as 4' "$BUSCTL_LOG")" -eq 5 ]]
[[ ! -e "$owner_file" ]]

source "$ROOT/tests/lib/assertions.sh"
manager="$ROOT/components/hotkeys/HotkeyManager.qml"
script="$ROOT/scripts/kde_global_hotkeys.sh"
qsw_assert_contains "$manager" 'readonly property string kdeManagerInstanceToken' 'manager lifetime token'
qsw_assert_contains "$manager" 'String(registrationRequestId), kdeManagerInstanceToken' 'registration token'
qsw_assert_contains "$manager" $'String(suspendRequestId),\n                    kdeManagerInstanceToken' 'capture suspension token'
qsw_assert_contains "$manager" 'String(kdeSyncRequestId + 1), kdeManagerInstanceToken' 'destruction cleanup token'
qsw_assert_contains "$script" 'flock -x 9' 'serialized registration operations'
qsw_assert_contains "$script" 'STATUS|SKIPPED|STALE_OWNER' 'stale shutdown ignored'
qsw_assert_contains "$script" 'active_token' 'owner verification active token'
qsw_assert_contains "$script" 'instance_token' 'owner verification instance token'

printf 'KDE hotkey stale shutdown after manager restart: PASS\n'
