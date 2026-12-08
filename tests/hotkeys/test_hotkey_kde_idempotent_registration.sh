#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

BACKEND="$ROOT/scripts/kde_global_hotkeys.sh"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
STATE="$TMP/state"
LOG="$TMP/busctl.log"

cat > "$TMP/busctl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$BUSCTL_LOG"
method="${7:-}"
unique="${11:-}"
case "$method" in
  doRegister)
    if [[ "${BUSCTL_REGISTER_FAIL:-0}" == 1 ]]; then exit 1; fi
    exit 0
    ;;
  shortcut)
    value="$(awk -v key="$unique" '$1 == key { print $2 }' "$BUSCTL_STATE")"
    if [[ -n "$value" ]]; then printf 'ai 1 %s\n' "$value"; else printf 'ai 0\n'; fi
    ;;
  setShortcut)
    if [[ "${BUSCTL_FAIL_SET:-0}" == 1 ]]; then
      printf 'Call failed: org.freedesktop.DBus.Error.UnknownMethod: setShortcut unavailable\n' >&2
      exit 1
    fi
    if [[ "${14:-}" == 0 ]]; then code=0; else code="${15:-}"; fi
    tmp="${BUSCTL_STATE}.tmp"
    awk -v key="$unique" '$1 != key { print }' "$BUSCTL_STATE" > "$tmp"
    if [[ "$code" != 0 ]]; then printf '%s %s\n' "$unique" "$code" >> "$tmp"; fi
    mv "$tmp" "$BUSCTL_STATE"
    if [[ "$code" == 0 ]]; then printf 'ai 0\n'; else printf 'ai 1 %s\n' "$code"; fi
    ;;
  getComponent) printf 'o "/component/quickshell_widgets"\n' ;;
  *) exit 0 ;;
esac
MOCK
chmod +x "$TMP/busctl"
export BUSCTL="$TMP/busctl"
export BUSCTL_STATE="$STATE"
export BUSCTL_LOG="$LOG"
export XDG_RUNTIME_DIR="$TMP/runtime"

cat > "$STATE" <<'STATE'
toggle_launcher 268435546
open_dashboard 268435488
open_settings 268435489
STATE
script="$BACKEND"

# Existing KDE assignments remain authoritative even if doRegister reports
# that the component/action is already known. The SetPresent write must still
# reactivate the action after a previous manager lifetime suspended it.
export BUSCTL_REGISTER_FAIL=1
output="$(bash "$script" register 801 qs-idempotent 268435546 268435488 268435489 0 0)"
grep -Fq 'RESULT|toggle_launcher|OK|268435546' <<< "$output"
grep -Fq 'RESULT|open_dashboard|OK|268435488' <<< "$output"
grep -Fq 'RESULT|open_settings|OK|268435489' <<< "$output"
grep -Fq 'RESULT|toggle_dnd|DISABLED|0' <<< "$output"
grep -Fq 'RESULT|toggle_power_window|DISABLED|0' <<< "$output"
! grep -Fq ' shortcut ' "$LOG" || { echo 'backend performed an unnecessary status query' >&2; exit 1; }
[[ "$(grep -c ' setShortcut ' "$LOG")" -eq 5 ]]
grep -Fq ' setShortcut asaiu ' "$LOG" || { echo 'backend did not use the flat QList<int> D-Bus signature' >&2; exit 1; }
! grep -Fq 'setShortcutKeys' "$LOG" || { echo 'backend still uses nested QKeySequence D-Bus serialization' >&2; exit 1; }
grep -Fqx 'toggle_launcher 268435546' "$STATE"
grep -Fqx 'open_dashboard 268435488' "$STATE"
grep -Fqx 'open_settings 268435489' "$STATE"
unset BUSCTL_REGISTER_FAIL

# A real profile change targets only the action whose key code changed.
: > "$LOG"
output="$(bash "$script" register 802 qs-idempotent 268435546 268435490 268435489 0 0 open_dashboard)"
grep -Fq 'RESULT|open_dashboard|OK|268435490' <<< "$output"
[[ "$(grep -c ' setShortcut ' "$LOG")" -eq 1 ]]
[[ "$(grep -c ' doRegister ' "$LOG")" -eq 1 ]]

# Clearing a previously assigned shortcut remains a real write, then becomes
# read-only on subsequent syncs.
: > "$LOG"
output="$(bash "$script" register 803 qs-idempotent 268435546 268435490 268435489 268435491 0 toggle_dnd)"
grep -Fq 'RESULT|toggle_dnd|OK|268435491' <<< "$output"
[[ "$(grep -c ' setShortcut ' "$LOG")" -eq 1 ]]
: > "$LOG"
output="$(bash "$script" register 804 qs-idempotent 268435546 268435490 268435489 0 0 toggle_dnd)"
grep -Fq 'RESULT|toggle_dnd|DISABLED|0' <<< "$output"
[[ "$(grep -c ' setShortcut ' "$LOG")" -eq 1 ]]

# A KDE/D-Bus method error is retained in the machine-readable result instead
# of being collapsed into the generic "KDE could not activate" message.
: > "$LOG"
if output="$(BUSCTL_FAIL_SET=1 bash "$script" register 805 qs-idempotent 268435546 268435492 268435489 0 0 open_dashboard)"; then
    echo 'expected D-Bus setShortcut error to fail the registration' >&2
    exit 1
fi
grep -Fq 'RESULT|open_dashboard|ERROR|registration-failed|Call failed: org.freedesktop.DBus.Error.UnknownMethod: setShortcut unavailable' <<< "$output"

# The QML manager also suppresses registration when the requested binding
# signature has not changed, and invalidates that cache on suspend/reconnect.
grep -Fq 'property string kdeLastBindingSignature: ""' "$MANAGER"
grep -Fq 'function currentKdeBindingSignature()' "$MANAGER"
grep -Fq 'function changedKdeBindingActionIds(previousSignature, nextSignature)' "$MANAGER"
grep -Fq 'targetActionIds = changedKdeBindingActionIds(kdeLastBindingSignature, requestedSignature)' "$MANAGER"
grep -Fq 'kdeLastBindingSignature === requestedSignature' "$MANAGER"
grep -Fq 'kdeLastBindingSignature = ""' "$MANAGER"
grep -Fq 'kdeLastBindingSignature = parsed.suspended ? "" : currentKdeBindingSignature()' "$MANAGER"

printf 'KDE hotkey activation and targeted profile updates: PASS\n'
