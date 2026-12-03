#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

source "$ROOT/tests/lib/assertions.sh"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
BACKEND="$ROOT/scripts/kde_global_hotkeys.sh"
for fragment in 'property int kdeSyncTimeoutRequestId: 0' 'kdeSyncTimeoutRequestId = kdeSyncRequestId' 'kdeSyncTimeout.interval = Math.max(1000, Number(timeoutMs || 25000))' 'beginKdeSyncRequest(12000)' 'beginKdeSyncRequest(25000)'; do
    qsw_assert_contains "$MANAGER" "$fragment" "Hotkey watchdog: $fragment"
done
qsw_assert_section_contains "$MANAGER" 'function handleKdeSyncTimeout()' '    function ' 'if (!kdeSyncPending || kdeSyncTimeoutRequestId !== kdeSyncRequestId)' 'Stale watchdog generation guard'
qsw_assert_section_before "$MANAGER" 'function handleKdeSyncTimeout()' '    function ' 'kdeSyncRequestId += 1' 'kdeSyncProcess.running = false' 'Timeout invalidates generation before cancelling process'
qsw_assert_section_contains "$MANAGER" 'function handleKdeSyncTimeout()' '    function ' 'if (kdeSyncProcess.running)' 'Watchdog stops hung helper'
qsw_assert_section_contains "$MANAGER" 'function handleKdeSyncTimeout()' '    function ' 'kdeSyncProcess.running = false' 'Watchdog cancellation'
qsw_assert_section_contains "$MANAGER" 'function handleKdeSyncTimeout()' '    function ' 'if (kdeBindingsSuspended)' 'Suspended watchdog path'
qsw_assert_section_contains "$MANAGER" 'function handleKdeSyncTimeout()' '    function ' 'setKdeBackendFailure(' 'Watchdog bounded recovery'
qsw_assert_ancestor_object_contains "$MANAGER" 'Timer {' 'id: kdeSyncTimeout' 'root.handleKdeSyncTimeout()' 'Watchdog Timer calls timeout handler'
qsw_assert_ancestor_object_not_contains "$MANAGER" 'Timer {' 'id: kdeSyncTimeout' 'kdeSyncReceivedProtocolOutput' 'Partial output cannot disable watchdog'
qsw_assert_contains "$BACKEND" '"$BUSCTL_BIN" --timeout=2 --user call' 'D-Bus calls have finite timeouts'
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
token="qs-timeout-test"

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
