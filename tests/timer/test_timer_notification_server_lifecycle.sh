#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SCRIPT="$ROOT/scripts/timer-notification"
[[ -s "$SCRIPT" ]] || { printf 'FAIL: timer notification notifier is missing\n' >&2; exit 1; }
qsw_assert_contains "$SCRIPT" 'GetNameOwner s org.freedesktop.Notifications' 'notifier reads the current notification server unique owner'
qsw_assert_contains "$SCRIPT" 'timer-remaining-notification.owner' 'notification server owner is persisted between snapshots'
qsw_assert_contains "$SCRIPT" 'previous_owner" != "$current_owner"' 'a changed server owner invalidates old notification IDs'
qsw_assert_contains "$SCRIPT" 'Drop local IDs' 'old server IDs are discarded without closing IDs on the replacement server'
qsw_assert_contains "$SCRIPT" 'reconcile_notification_server_owner' 'owner reconciliation runs before update and close operations'

mock_dir="$(mktemp -d)"
trap 'rm -rf -- "$mock_dir"' EXIT
mkdir -p "$mock_dir/bin" "$mock_dir/runtime"

cat > "$mock_dir/bin/busctl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$BUS_LOG"
case " $* " in
    *" GetNameOwner "*) printf 's "%s"\n' "$MOCK_NOTIFICATION_OWNER" ;;
    *) : ;;
esac
MOCK

cat > "$mock_dir/bin/notify-send" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$NOTIFY_LOG"
replace_id=""
for arg in "$@"; do
    case "$arg" in --replace-id=*) replace_id="${arg#*=}" ;; esac
done
if [[ -n "$replace_id" ]]; then
    printf '%s\n' "$replace_id"
else
    exec {counter_fd}>>"$NOTIFY_COUNTER.lock"
    flock -x "$counter_fd"
    current=400
    [[ ! -r "$NOTIFY_COUNTER" ]] || IFS= read -r current < "$NOTIFY_COUNTER"
    current=$((current + 1))
    printf '%s\n' "$current" > "$NOTIFY_COUNTER.tmp.$$"
    mv -f -- "$NOTIFY_COUNTER.tmp.$$" "$NOTIFY_COUNTER"
    printf '%s\n' "$current"
fi
MOCK

for fallback in gdbus qdbus6 qdbus; do
    cat > "$mock_dir/bin/$fallback" <<'MOCK'
#!/usr/bin/env bash
exit 1
MOCK
    chmod +x "$mock_dir/bin/$fallback"
done
chmod +x "$mock_dir/bin/busctl" "$mock_dir/bin/notify-send"
export PATH="$mock_dir/bin:$PATH"
export XDG_RUNTIME_DIR="$mock_dir/runtime"
export BUS_LOG="$mock_dir/bus.log"
export NOTIFY_LOG="$mock_dir/notify.log"
export NOTIFY_COUNTER="$mock_dir/notify-counter"
export MOCK_NOTIFICATION_OWNER=":1.100"

fixture='[{"file":"/runtime/timer/restart","comment":"Restart test","timer":"00:30","color":"#123456","duration_minutes":1,"remaining_seconds":30,"paused":0,"ding":0}]'
key="$(printf '%s' '/runtime/timer/restart' | sha256sum | cut -d' ' -f1)"
state_dir="$XDG_RUNTIME_DIR/quickshell-widgets"
state_file="$state_dir/timer-remaining-notification.$key.id"
owner_file="$state_dir/timer-remaining-notification.owner"

"$SCRIPT" update "$fixture" background '' clockwise shrink left-to-right 0
[[ "$(cat "$state_file")" == "401" ]] || { printf 'first notification ID was not stored\n' >&2; exit 1; }
[[ "$(cat "$owner_file")" == ":1.100" ]] || { printf 'initial server owner was not stored\n' >&2; exit 1; }

# The same server owner keeps the existing ID and replaces that notification.
"$SCRIPT" update "$fixture" background '' clockwise shrink left-to-right 0
[[ "$(cat "$state_file")" == "401" ]] || { printf 'stable server owner did not preserve notification ID\n' >&2; exit 1; }
tail -n 1 "$NOTIFY_LOG" | grep -Fq -- '--replace-id=401' || { printf 'stable owner did not replace existing notification\n' >&2; exit 1; }

# A new unique owner means the old numeric ID belongs to a dead server and
# must never be sent to the replacement server as replace-id or CloseNotification.
export MOCK_NOTIFICATION_OWNER=":1.200"
bus_lines_before="$(wc -l < "$BUS_LOG" | tr -d '[:space:]')"
notify_lines_before="$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')"
"$SCRIPT" update "$fixture" background '' clockwise shrink left-to-right 0
[[ "$(cat "$owner_file")" == ":1.200" ]] || { printf 'new server owner was not stored\n' >&2; exit 1; }
[[ "$(cat "$state_file")" == "402" ]] || { printf 'replacement server did not allocate a fresh notification ID\n' >&2; exit 1; }
[[ "$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')" == "$((notify_lines_before + 1))" ]] || { printf 'server restart did not emit exactly one replacement notification\n' >&2; exit 1; }
if tail -n 1 "$NOTIFY_LOG" | grep -q -- '--replace-id='; then
    printf 'old server notification ID was reused after server restart\n' >&2
    exit 1
fi
if grep -Fq -- 'CloseNotification u 401' "$BUS_LOG"; then
    printf 'old notification ID was closed against replacement server\n' >&2
    exit 1
fi
[[ "$(wc -l < "$BUS_LOG" | tr -d '[:space:]')" -gt "$bus_lines_before" ]]

# A normal close under the same server owner closes the current ID.
"$SCRIPT" close
[[ ! -e "$state_file" ]] || { printf 'close did not remove current notification state\n' >&2; exit 1; }
grep -Fq -- 'CloseNotification u 402' "$BUS_LOG" || { printf 'close did not target current server notification ID\n' >&2; exit 1; }

# If the server changes before a close request, stale IDs are discarded
# locally instead of being sent to the new server where IDs may have collided.
"$SCRIPT" update "$fixture" background '' clockwise shrink left-to-right 0
[[ "$(cat "$state_file")" == "403" ]]
printf '499\n' > "$state_dir/timer-remaining-notification.id"
export MOCK_NOTIFICATION_OWNER=":1.300"
"$SCRIPT" close
[[ ! -e "$state_file" ]] || { printf 'server restart close retained stale per-timer state\n' >&2; exit 1; }
[[ ! -e "$state_dir/timer-remaining-notification.id" ]] || { printf 'server restart close retained stale legacy state\n' >&2; exit 1; }
if grep -Fq -- 'CloseNotification u 403' "$BUS_LOG" || grep -Fq -- 'CloseNotification u 499' "$BUS_LOG"; then
    printf 'stale notification ID was closed against replacement server\n' >&2
    exit 1
fi

# A vanished well-known owner must not leave old replace IDs for notify-send
# to pass to a newly activated server a moment later.
export MOCK_NOTIFICATION_OWNER=":1.300"
"$SCRIPT" update "$fixture" background '' clockwise shrink left-to-right 0
[[ "$(cat "$state_file")" == "404" ]]
export MOCK_NOTIFICATION_OWNER=""
notify_lines_before="$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')"
"$SCRIPT" update "$fixture" background '' clockwise shrink left-to-right 0
[[ ! -e "$owner_file" ]] || { printf 'owner state remained after owner became unavailable\n' >&2; exit 1; }
[[ "$(cat "$state_file")" == "405" ]] || { printf 'unavailable-owner update did not allocate a fresh notification ID\n' >&2; exit 1; }
[[ "$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')" == "$((notify_lines_before + 1))" ]]
if tail -n 1 "$NOTIFY_LOG" | grep -q -- '--replace-id='; then
    printf 'stale ID was reused while the notification server had no owner\n' >&2
    exit 1
fi
export MOCK_NOTIFICATION_OWNER=":1.400"
"$SCRIPT" update "$fixture" background '' clockwise shrink left-to-right 0
[[ "$(cat "$owner_file")" == ":1.400" ]]
[[ "$(cat "$state_file")" == "405" ]] || { printf 'fresh owner adoption discarded the newly allocated notification ID\n' >&2; exit 1; }

# Exercise the GDBus fallback without a working busctl. The mock rejects
# malformed command lines with duplicate --object-path options, so this also
# protects the exact GDBus call signature used by the production notifier.
gdbus_bin="$mock_dir/gdbus-bin"
mkdir -p "$gdbus_bin"
original_path="$PATH"
for utility in bash notify-send jq sha256sum sed flock mkdir rm mv grep cut tr cat; do
    utility_path="$(command -v "$utility")"
    [[ -n "$utility_path" ]] || { printf 'missing utility for GDBus fallback test: %s\n' "$utility" >&2; exit 1; }
    ln -sf "$utility_path" "$gdbus_bin/$utility"
done
cat > "$gdbus_bin/gdbus" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$GDBUS_LOG"
args=("$@")
object_path_count=0
object_path_value=""
for ((i = 0; i < ${#args[@]}; ++i)); do
    if [[ "${args[$i]}" == "--object-path" ]]; then
        ((object_path_count += 1))
        ((i += 1))
        object_path_value="${args[$i]-}"
    fi
done
[[ "$object_path_count" == 1 && "$object_path_value" == "/org/freedesktop/DBus" ]] || {
    printf 'GDBus call must contain exactly one valid --object-path (count=%s, value=%s)\n' \
        "$object_path_count" "$object_path_value" >&2
    exit 64
}
case " $* " in
    *" org.freedesktop.DBus.GetNameOwner org.freedesktop.Notifications "*)
        printf "(':1.900',)\n"
        ;;
    *) exit 65 ;;
esac
MOCK
chmod +x "$gdbus_bin/gdbus"
export GDBUS_LOG="$mock_dir/gdbus.log"
PATH="$gdbus_bin"; export PATH
"$SCRIPT" update "$fixture" background '' clockwise shrink left-to-right 0
[[ "$(cat "$owner_file")" == ":1.900" ]] || {
    printf 'GDBus fallback did not resolve and persist NotificationServer owner\n' >&2
    exit 1
}
grep -Fq 'GetNameOwner org.freedesktop.Notifications' "$GDBUS_LOG" || {
    printf 'GDBus fallback did not invoke GetNameOwner\n' >&2
    exit 1
}
export PATH="$original_path"

printf 'Timer notification server lifecycle: PASS\n'
