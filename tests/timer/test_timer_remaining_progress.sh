#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SECTION="$ROOT/components/settings/sections/SettingsTimersSection.qml"
WIDGET="$ROOT/components/TimerWidget.qml"
NOTIFICATIONS="$ROOT/components/notifications/Notifications.qml"
TIMEOUT="$ROOT/js/notifications/NotificationTimeout.js"
SCRIPT="$ROOT/scripts/timer-notification"
APP_SHELL="$ROOT/shell.qml"
CHECK="$ROOT/CHECK.sh"

for file in "$CONFIG" "$DEFAULTS" "$APPLY" "$PERSIST" "$SCHEMA" "$RESETS" "$SCOPES" "$SECTION" "$WIDGET" "$NOTIFICATIONS" "$TIMEOUT" "$SCRIPT"; do
    [[ -s "$file" ]] || { printf 'Timer remaining notification: missing %s\n' "$file" >&2; exit 1; }
done

for key in timerRemainingNotificationEnabled timerRemainingIndicatorStyle timerRemainingIndicatorColor timerRemainingIndicatorDirection timerRemainingBackgroundMode timerRemainingBackgroundDirection timerRemainingNotificationCompact; do
    case "$key" in
        timerRemainingNotificationEnabled) declaration='property bool timerRemainingNotificationEnabled: SettingsDefaults.value("timerRemainingNotificationEnabled")' ;;
        timerRemainingIndicatorStyle) declaration='property string timerRemainingIndicatorStyle: SettingsDefaults.value("timerRemainingIndicatorStyle")' ;;
        timerRemainingIndicatorColor) declaration='property string timerRemainingIndicatorColor: SettingsDefaults.value("timerRemainingIndicatorColor")' ;;
        timerRemainingIndicatorDirection) declaration='property string timerRemainingIndicatorDirection: SettingsDefaults.value("timerRemainingIndicatorDirection")' ;;
        timerRemainingBackgroundMode) declaration='property string timerRemainingBackgroundMode: SettingsDefaults.value("timerRemainingBackgroundMode")' ;;
        timerRemainingBackgroundDirection) declaration='property string timerRemainingBackgroundDirection: SettingsDefaults.value("timerRemainingBackgroundDirection")' ;;
        timerRemainingNotificationCompact) declaration='property bool timerRemainingNotificationCompact: SettingsDefaults.value("timerRemainingNotificationCompact")' ;;
    esac
    qsw_assert_contains "$CONFIG" "$declaration" "$key is declared in Config"
    qsw_assert_contains "$DEFAULTS" "$key:" "$key has a default for new profiles"
    qsw_assert_contains "$APPLY" "Config.$key" "$key is restored when a profile is applied"
    qsw_assert_contains "$PERSIST" "$key:" "$key is persisted in profile snapshots"
    qsw_assert_contains "$SCHEMA" "$key" "$key is normalized by the profile schema"
    qsw_assert_contains "$RESETS" "$key" "$key participates in Timer Reset"
    qsw_assert_contains "$SCOPES" "$key" "$key belongs to the remaining-notification settings scope"
done

qsw_assert_contains "$SECTION" 'heading: "Оставшееся время в уведомлении"' 'Timer settings own the notification visualization controls'
qsw_assert_contains "$SECTION" 'text: "Показывать оставшееся время в системном уведомлении"' 'the independent notification toggle is visible'
qsw_assert_contains "$SECTION" 'model: ["Полоса", "Рамка", "Фон"]' 'bar/frame/background styles are configurable'
qsw_assert_contains "$SECTION" 'Config.timerRemainingIndicatorStyle = ["bar", "border", "background"][index]' 'style selection is persisted'
qsw_assert_contains "$SECTION" 'visible: Config.timerRemainingIndicatorStyle === "border"' 'frame direction appears only for frame style'
qsw_assert_contains "$SECTION" 'model: ["Уменьшение", "Затухание"]' 'timer Background supports shrink and OSD fade variants'
qsw_assert_contains "$SECTION" 'model: ["Слева направо", "Справа налево", "Сверху вниз", "Снизу вверх"]' 'shrinking Background has four directions'
qsw_assert_contains "$SECTION" 'text: "Компактный вид уведомлений таймера"' 'timer notification compact mode is selectable'
qsw_assert_contains "$SECTION" 'Для каждого активного таймера создаётся отдельное системное уведомление' 'settings describe one independent system notification per timer'
qsw_assert_not_contains "$SECTION" 'Одно системное уведомление обновляется' 'the obsolete shared-notification description is removed'
qsw_assert_contains "$SECTION" 'Не зависит от включения виджета «Уведомления»' 'timer notifications remain independent from the in-shell module'

qsw_assert_contains "$WIDGET" 'function syncRemainingTimeNotification(items)' 'TimerWidget synchronizes the native notification'
qsw_assert_contains "$WIDGET" 'TimerRemainingNotification.resolveSyncRequest(' 'notification sync requests are resolved from an authoritative settings/snapshot state'
qsw_assert_contains "$WIDGET" 'if (request.action === "defer") return' 'temporary Settings reloads preserve active notifications'
qsw_assert_contains "$WIDGET" 'JSON.stringify(request.items)' 'only the resolved snapshot is sent to the notifier'
qsw_assert_contains "$WIDGET" 'TimerRemainingNotification.js' 'TimerWidget imports the lifecycle decision helper'
qsw_assert_contains "$WIDGET" '"update",' 'TimerWidget refreshes the persistent notification'
qsw_assert_contains "$WIDGET" 'JSON.stringify(request.items)' 'the resolved daemon timer snapshot reaches the notification script'
qsw_assert_contains "$WIDGET" 'property string remainingNotificationSession:' 'each TimerWidget lifetime has a unique notifier session token'
qsw_assert_contains "$WIDGET" 'property double remainingNotificationSequence: Date.now() * 1000' 'each TimerWidget lifetime starts with a fresh snapshot sequence'
qsw_assert_contains "$WIDGET" 'function nextRemainingNotificationSequence()' 'every update and close receives a monotonic snapshot sequence'
qsw_assert_contains "$WIDGET" '"close", sequence, root.remainingNotificationSession' 'disabling Timer invalidates older updates and identifies the current widget lifetime'
qsw_assert_contains "$SCRIPT" 'snapshot_sequence_is_newer()' 'the notifier rejects out-of-order snapshots under its lock'
qsw_assert_contains "$SCRIPT" 'previous_session" == "$snapshot_session"' 'new widget sessions can restart their local sequence without accepting old-session callbacks'
qsw_assert_contains "$SCRIPT" 'timer-remaining-notification.sequence' 'the last accepted snapshot sequence and session persist across detached processes'
qsw_assert_not_contains "$WIDGET" '!Settings.notifications' 'desktop timer notifications do not depend on the in-shell Notifications module'
qsw_assert_contains "$WIDGET" 'if (!Settings.timer)' 'stale timer reminders close only when the Timer module is disabled'
qsw_assert_contains "$WIDGET" 'signal timerFinished(string file, string comment, string color, string timerText)' 'finished-timer signal retains its notification payload'
qsw_assert_contains "$APP_SHELL" 'function onTimerFinished(file, comment, color, timerText)' 'shell keeps the native finished-timer notification route'
qsw_assert_not_contains "$WIDGET" 'RemainingProgress.js' 'TimerWidget no longer imports row progress math'
qsw_assert_not_contains "$WIDGET" 'Primitives.ProgressTrack' 'no remaining-time progress is drawn in timer rows'
qsw_assert_not_contains "$WIDGET" 'timerShowRemainingProgress' 'the obsolete row progress option is removed'

qsw_assert_contains "$NOTIFICATIONS" 'x-qsw-timer-remaining' 'notification cards detect the dedicated timer hint'
qsw_assert_contains "$NOTIFICATIONS" 'timerRemainingStyle === "bar"' 'timer notification supports a progress strip'
qsw_assert_contains "$NOTIFICATIONS" 'timerRemainingStyle === "border"' 'timer notification supports a perimeter frame'
qsw_assert_contains "$NOTIFICATIONS" 'timerRemainingStyle === "background"' 'timer notification supports a background fill'
qsw_assert_contains "$NOTIFICATIONS" 'card.timerRemainingFraction' 'visualization is driven by remaining time, not card expiry'
qsw_assert_contains "$NOTIFICATIONS" 'card.timerRemainingBackgroundMode === "fade"' 'timer Background can use the OSD fade mode'
qsw_assert_contains "$NOTIFICATIONS" 'card.timerRemainingBackgroundDirection === "right-to-left"' 'timer Background supports reverse direction'
qsw_assert_contains "$NOTIFICATIONS" 'readonly property bool timerRemainingCompact: timerRemainingNotification' 'compact mode is scoped to timer notifications'
qsw_assert_contains "$NOTIFICATIONS" 'card.effectiveCardPadding' 'compact timer cards use reduced padding'

qsw_assert_contains "$SCRIPT" 'type == "array" and all(.[];' 'only a complete timer array is trusted for notification cleanup'
qsw_assert_contains "$SCRIPT" 'Preserve the last confirmed notifications' 'malformed snapshots do not close confirmed timer notifications'
qsw_assert_contains "$SCRIPT" 'declare -A active_keys=()' 'each timer tracks its own notification identity'
qsw_assert_contains "$SCRIPT" "sha256sum | cut -d' ' -f1" 'timer file identity is safely hashed for per-timer state'
qsw_assert_contains "$SCRIPT" '"${state_prefix}${key_hash}.id"' 'each timer has its own persistent notification ID file'
qsw_assert_contains "$SCRIPT" '--replace-id=$previous_id' 'successive timer ticks update only that timer notification'
qsw_assert_contains "$SCRIPT" '--urgency=normal' 'active timer reminders remain visible as ordinary desktop notifications'
qsw_assert_contains "$SCRIPT" '--hint=int:value:$progress' 'each system notification receives its own determinate remaining-time value'
qsw_assert_contains "$SCRIPT" '--hint=string:x-qsw-timer-style:$style' 'visual style is passed to every timer notification'
qsw_assert_contains "$SCRIPT" '--hint=string:x-qsw-timer-background-mode:$background_mode' 'timer Background shrink/fade mode is passed to notifications'
qsw_assert_contains "$SCRIPT" '--hint=string:x-qsw-timer-background-direction:$background_direction' 'timer Background direction is passed to notifications'
qsw_assert_contains "$SCRIPT" '--hint=string:x-qsw-timer-compact:$compact' 'timer compact mode is passed to notifications'
qsw_assert_contains "$SCRIPT" 'for state_file in "$state_prefix"*.id' 'notifications for removed timers are closed'
qsw_assert_contains "$SCRIPT" 'close_all_notifications' 'closing the Timer module closes every timer notification'
qsw_assert_not_contains "$SCRIPT" 'min_by((.remaining_seconds | tonumber? // 0))' 'no shared next-finishing-timer indicator remains'
qsw_assert_contains "$CHECK" 'test_timer_remaining_progress.sh' 'the timer remaining-notification test is registered in CHECK'

qsw_assert_contains "$NOTIFICATIONS" 'x: !fadeMode && horizontalDirection && card.timerRemainingBackgroundDirection === "right-to-left"' 'right-to-left Background moves the fill origin'
qsw_assert_contains "$NOTIFICATIONS" 'y: !fadeMode && !horizontalDirection && card.timerRemainingBackgroundDirection === "bottom-to-top"' 'bottom-to-top Background moves the fill origin'
qsw_assert_contains "$NOTIFICATIONS" 'width: fadeMode || !horizontalDirection ? parent.width : parent.width * card.timerRemainingFraction' 'horizontal Background fill shrinks with remaining time'
qsw_assert_contains "$NOTIFICATIONS" 'height: fadeMode || horizontalDirection ? parent.height : parent.height * card.timerRemainingFraction' 'vertical Background fill shrinks with remaining time'
qsw_assert_contains "$NOTIFICATIONS" 'opacity: fadeMode ? 0.46 * card.timerRemainingFraction : 1' 'timer Background can fade like OSD or shrink like fill'
qsw_assert_not_contains "$NOTIFICATIONS" 'opacity: 0.34 * card.timerRemainingFraction' 'timer Background no longer fades away'
qsw_assert_contains "$NOTIFICATIONS" 'NotificationTimeout.backgroundIndicatorGeometry(' 'ordinary notification Background uses the shared geometry helper'
qsw_assert_contains "$TIMEOUT" 'function backgroundIndicatorGeometry(width, height, fraction, mode, direction)' 'ordinary notification Background geometry is centralized'
qsw_assert_contains "$TIMEOUT" 'var fillWidth = fade || !horizontal ? w : w * progress' 'horizontal shrink geometry follows the remaining fraction'
qsw_assert_contains "$TIMEOUT" 'var fillHeight = fade || horizontal ? h : h * progress' 'vertical shrink geometry follows the remaining fraction'
qsw_assert_contains "$TIMEOUT" 'opacity: fade ? 0.46 * progress : 1' 'ordinary notification Fade changes opacity while Shrink stays opaque'
qsw_assert_contains "$TIMEOUT" 'dir === "right-to-left"' 'right-to-left fill direction is supported by the shared helper'
qsw_assert_contains "$TIMEOUT" 'dir === "bottom-to-top"' 'bottom-to-top fill direction is supported by the shared helper'
qsw_assert_contains "$ROOT/components/osd/SystemOsd.qml" 'OsdTimeoutIndicator.backgroundGeometry(' 'OSD Background renders from the shared Fade/Shrink geometry helper'
qsw_assert_contains "$ROOT/js/osd/OsdTimeoutIndicator.js" 'opacity: shrinking ? 1 : 0.46 * progress' 'OSD Background preserves Fade and opaque Shrink treatments'
qsw_assert_contains "$ROOT/Config.qml" 'property string volumeOsdTimeoutBackgroundMode: SettingsDefaults.value("volumeOsdTimeoutBackgroundMode")' 'OSD preserves the former soft-fade treatment by default'

for legacy_key in timerShowRemainingProgress timerRemainingSystemNotificationEnabled timerRemainingNotificationFormat; do
    qsw_assert_not_contains "$CONFIG" "$legacy_key" "legacy setting $legacy_key is absent from Config"
    qsw_assert_not_contains "$DEFAULTS" "$legacy_key" "legacy setting $legacy_key is absent from defaults"
    qsw_assert_not_contains "$SECTION" "$legacy_key" "legacy setting $legacy_key is absent from UI"
done
qsw_assert_contains "$SCHEMA" 'delete p.timerShowRemainingProgress' 'the former widget-strip setting is removed from saved profiles'
qsw_assert_contains "$SCHEMA" 'delete p.timerRemainingNotificationFormat' 'the former text notification format is removed from saved profiles'

# Exercise the actual shell notifier with a mocked desktop notification service.
mock_dir="$(mktemp -d)"
trap 'rm -rf -- "$mock_dir"' EXIT
mkdir -p "$mock_dir/bin" "$mock_dir/runtime"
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
    current=40
    [[ -r "$NOTIFY_COUNTER" ]] && IFS= read -r current < "$NOTIFY_COUNTER"
    current=$((current + 1))
    printf '%s\n' "$current" > "$NOTIFY_COUNTER.tmp.$$"
    mv -f -- "$NOTIFY_COUNTER.tmp.$$" "$NOTIFY_COUNTER"
    printf '%s\n' "$current"
fi
MOCK
cat > "$mock_dir/bin/busctl" <<'MOCK'
#!/usr/bin/env bash
case " $* " in
    *" GetNameOwner "*) printf 's \"%s\"\n' ':1.80' ;;
    *) printf '%s\n' "$*" >> "$BUS_LOG" ;;
esac
MOCK
chmod +x "$mock_dir/bin/notify-send" "$mock_dir/bin/busctl"
export PATH="$mock_dir/bin:$PATH"
export XDG_RUNTIME_DIR="$mock_dir/runtime"
export NOTIFY_LOG="$mock_dir/notify.log"
export NOTIFY_COUNTER="$mock_dir/notify-counter"
export BUS_LOG="$mock_dir/bus.log"
fixture='[{"file":"/runtime/timer/one","comment":"Первый","timer":"00:30","color":"#ff0000","duration_minutes":1,"remaining_seconds":30,"paused":0,"ding":0},{"file":"/runtime/timer/two","comment":"Второй","timer":"01:30","color":"#00ff00","duration_minutes":2,"remaining_seconds":90,"paused":0,"ding":0}]'
key_one="$(printf '%s' '/runtime/timer/one' | sha256sum | cut -d' ' -f1)"
key_two="$(printf '%s' '/runtime/timer/two' | sha256sum | cut -d' ' -f1)"
state_dir="$XDG_RUNTIME_DIR/quickshell-widgets"
"$SCRIPT" update "$fixture" border '' counterclockwise shrink left-to-right 1
[[ "$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')" == 2 ]] || { printf 'expected two independent notifications\n' >&2; exit 1; }
[[ "$(cat "$state_dir/timer-remaining-notification.$key_one.id")" == "41" ]]
[[ "$(cat "$state_dir/timer-remaining-notification.$key_two.id")" == "42" ]]
grep -Fq -- '--urgency=normal' "$NOTIFY_LOG"
grep -Fq -- '--hint=int:value:50' "$NOTIFY_LOG"
grep -Fq -- '--hint=int:value:75' "$NOTIFY_LOG"
grep -Fq -- '--hint=string:x-qsw-timer-color:#ff0000' "$NOTIFY_LOG"
grep -Fq -- '--hint=string:x-qsw-timer-color:#00ff00' "$NOTIFY_LOG"
grep -Fq -- '--hint=string:x-qsw-timer-style:border' "$NOTIFY_LOG"
grep -Fq -- '--hint=string:x-qsw-timer-direction:counterclockwise' "$NOTIFY_LOG"
grep -Fq -- '--hint=string:x-qsw-timer-background-mode:shrink' "$NOTIFY_LOG"
grep -Fq -- '--hint=string:x-qsw-timer-background-direction:left-to-right' "$NOTIFY_LOG"
grep -Fq -- '--hint=string:x-qsw-timer-compact:1' "$NOTIFY_LOG"
grep -Fq -- 'Осталось времени · Первый' "$NOTIFY_LOG"
grep -Fq -- 'Осталось времени · Второй' "$NOTIFY_LOG"

# A second tick replaces each ID separately; no timer overwrites the other.
fixture_updated='[{"file":"/runtime/timer/one","comment":"Первый","timer":"00:20","color":"#ff0000","duration_minutes":1,"remaining_seconds":20,"paused":0,"ding":0},{"file":"/runtime/timer/two","comment":"Второй","timer":"00:50","color":"#00ff00","duration_minutes":2,"remaining_seconds":50,"paused":0,"ding":0}]'
"$SCRIPT" update "$fixture_updated" background '' clockwise fade bottom-to-top 0
grep -Fq -- '--replace-id=41' "$NOTIFY_LOG"
grep -Fq -- '--replace-id=42' "$NOTIFY_LOG"
[[ "$(cat "$state_dir/timer-remaining-notification.$key_one.id")" == "41" ]]
[[ "$(cat "$state_dir/timer-remaining-notification.$key_two.id")" == "42" ]]
grep -Fq -- '--hint=string:x-qsw-timer-style:background' "$NOTIFY_LOG"
grep -Fq -- '--hint=string:x-qsw-timer-background-mode:fade' "$NOTIFY_LOG"
grep -Fq -- '--hint=string:x-qsw-timer-background-direction:bottom-to-top' "$NOTIFY_LOG"
grep -Fq -- '--hint=string:x-qsw-timer-compact:0' "$NOTIFY_LOG"

# Malformed JSON, non-array roots, and incomplete timer objects must preserve
# the last confirmed notification IDs instead of looking like an empty list.
notify_count_before="$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')"
bus_count_before=0
[[ ! -f "$BUS_LOG" ]] || bus_count_before="$(wc -l < "$BUS_LOG" | tr -d '[:space:]')"
"$SCRIPT" update
"$SCRIPT" update '{broken-json' bar '' clockwise shrink left-to-right 0
"$SCRIPT" update '{"file":"/runtime/timer/one"}' bar '' clockwise shrink left-to-right 0
"$SCRIPT" update '[{"file":"/runtime/timer/one","duration_minutes":1,"ding":0,"paused":0}]' bar '' clockwise shrink left-to-right 0
[[ "$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')" == "$notify_count_before" ]]
bus_count_after=0
[[ ! -f "$BUS_LOG" ]] || bus_count_after="$(wc -l < "$BUS_LOG" | tr -d '[:space:]')"
[[ "$bus_count_after" == "$bus_count_before" ]]
[[ "$(cat "$state_dir/timer-remaining-notification.$key_one.id")" == "41" ]]
[[ "$(cat "$state_dir/timer-remaining-notification.$key_two.id")" == "42" ]]

# A valid empty snapshot is authoritative and closes every timer notification.
"$SCRIPT" update '[]' bar '' clockwise shrink left-to-right 0
[[ ! -e "$state_dir/timer-remaining-notification.$key_one.id" ]]
[[ ! -e "$state_dir/timer-remaining-notification.$key_two.id" ]]
grep -Fq -- 'CloseNotification u 41' "$BUS_LOG"
grep -Fq -- 'CloseNotification u 42' "$BUS_LOG"

# Re-create two independent timers, then remove one without affecting the other.
"$SCRIPT" update "$fixture" bar '' clockwise shrink left-to-right 0
[[ "$(cat "$state_dir/timer-remaining-notification.$key_one.id")" == "43" ]]
[[ "$(cat "$state_dir/timer-remaining-notification.$key_two.id")" == "44" ]]
"$SCRIPT" update '[{"file":"/runtime/timer/one","comment":"Первый","timer":"00:20","color":"#ff0000","duration_minutes":1,"remaining_seconds":20,"paused":0,"ding":0}]' bar '' clockwise shrink left-to-right 0
[[ -e "$state_dir/timer-remaining-notification.$key_one.id" ]]
[[ ! -e "$state_dir/timer-remaining-notification.$key_two.id" ]]
grep -Fq -- 'CloseNotification u 44' "$BUS_LOG"

"$SCRIPT" close
[[ ! -e "$state_dir/timer-remaining-notification.$key_one.id" ]]
grep -Fq -- 'CloseNotification u 43' "$BUS_LOG"

# Detached updates may acquire flock in a different order from launch order.
# A newer snapshot must win even when an older snapshot arrives afterward.
sequence_fixture='[{"file":"/runtime/timer/sequence","comment":"Последовательность","timer":"00:30","color":"#123456","duration_minutes":1,"remaining_seconds":30,"paused":0,"ding":0}]'
sequence_key="$(printf '%s' '/runtime/timer/sequence' | sha256sum | cut -d' ' -f1)"
sequence_state="$state_dir/timer-remaining-notification.sequence"
session_a="widget-session-a"
"$SCRIPT" update "$sequence_fixture" bar '' clockwise shrink left-to-right 0 1000 "$session_a"
sequence_id="$(cat "$state_dir/timer-remaining-notification.$sequence_key.id")"
[[ "$sequence_id" == "45" ]]
sequence_notify_count="$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')"

# Pausing updates the same notification ID and holds the progress value.
sequence_paused='[{"file":"/runtime/timer/sequence","comment":"Последовательность","timer":"PAUSED","color":"#123456","duration_minutes":1,"remaining_seconds":20,"paused":1,"ding":0}]'
"$SCRIPT" update "$sequence_paused" bar '' clockwise shrink left-to-right 0 1002 "$session_a"
[[ "$(cat "$state_dir/timer-remaining-notification.$sequence_key.id")" == "$sequence_id" ]]
grep -Fq -- '--replace-id=45' "$NOTIFY_LOG"
grep -Fq -- 'Пауза' "$NOTIFY_LOG"

# A stale pre-pause snapshot must neither rewind progress nor issue a D-Bus update.
sequence_stale='[{"file":"/runtime/timer/sequence","comment":"Последовательность","timer":"00:40","color":"#123456","duration_minutes":1,"remaining_seconds":40,"paused":0,"ding":0}]'
"$SCRIPT" update "$sequence_stale" bar '' clockwise shrink left-to-right 0 1001 "$session_a"
[[ "$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')" == "$((sequence_notify_count + 1))" ]]

# Resuming advances the same notification, while an older close cannot cancel it.
sequence_resumed='[{"file":"/runtime/timer/sequence","comment":"Последовательность","timer":"00:19","color":"#123456","duration_minutes":1,"remaining_seconds":19,"paused":0,"ding":0}]'
"$SCRIPT" update "$sequence_resumed" bar '' clockwise shrink left-to-right 0 1003 "$session_a"
[[ "$(cat "$state_dir/timer-remaining-notification.$sequence_key.id")" == "$sequence_id" ]]
mapfile -t sequence_state_lines < "$sequence_state"
[[ "${sequence_state_lines[0]-}" == "$session_a" && "${sequence_state_lines[1]-}" == "1003" ]]
"$SCRIPT" close 1002 "$session_a"
[[ -e "$state_dir/timer-remaining-notification.$sequence_key.id" ]]

# A new widget lifetime may restart its local sequence, while callbacks from
# the prior lifetime remain invalid even if their numeric sequence is larger.
session_b="widget-session-b"
sequence_new_session='[{"file":"/runtime/timer/sequence","comment":"Последовательность","timer":"00:18","color":"#123456","duration_minutes":1,"remaining_seconds":18,"paused":0,"ding":0}]'
"$SCRIPT" update "$sequence_new_session" bar '' clockwise shrink left-to-right 0 1 "$session_b"
mapfile -t sequence_state_lines < "$sequence_state"
[[ "${sequence_state_lines[0]-}" == "$session_b" && "${sequence_state_lines[1]-}" == "1" ]]
sequence_notify_count="$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')"
"$SCRIPT" update "$sequence_new_session" bar '' clockwise shrink left-to-right 0 invalid-sequence "$session_b"
[[ "$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')" == "$sequence_notify_count" ]]
sequence_old_session='[{"file":"/runtime/timer/sequence","comment":"Старый снимок","timer":"00:40","color":"#123456","duration_minutes":1,"remaining_seconds":40,"paused":0,"ding":0}]'
sequence_notify_count="$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')"
"$SCRIPT" update "$sequence_old_session" bar '' clockwise shrink left-to-right 0 1005 "$session_a"
[[ "$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')" == "$sequence_notify_count" ]]
"$SCRIPT" close 1006 "$session_a"
[[ -e "$state_dir/timer-remaining-notification.$sequence_key.id" ]]
"$SCRIPT" close 2 "$session_b"
[[ ! -e "$state_dir/timer-remaining-notification.$sequence_key.id" ]]
mapfile -t sequence_state_lines < "$sequence_state"
[[ "${sequence_state_lines[0]-}" == "$session_b" && "${sequence_state_lines[1]-}" == "2" ]]
grep -Fq -- 'CloseNotification u 45' "$BUS_LOG"

# Retired widget sessions remain invalid after more than the previous 32-token
# retention window. A detached callback may wait behind a slow D-Bus operation
# while Quickshell is restarted many times; it must never become authoritative
# again merely because its token aged out of a bounded list.
current_session="$session_b"
for ((session_index = 1; session_index <= 40; ++session_index)); do
    next_session="widget-session-history-$session_index"
    "$SCRIPT" update "$sequence_new_session" bar '' clockwise shrink left-to-right 0 1 "$next_session"
    current_session="$next_session"
done
mapfile -t sequence_state_lines < "$sequence_state"
[[ "${sequence_state_lines[0]-}" == "$current_session" ]]
grep -Fxq -- "$session_a" "$sequence_state"
notify_count_before="$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')"
"$SCRIPT" update "$sequence_old_session" bar '' clockwise shrink left-to-right 0 999999 "$session_a"
"$SCRIPT" close 1000000 "$session_a"
[[ "$(wc -l < "$NOTIFY_LOG" | tr -d '[:space:]')" == "$notify_count_before" ]]
[[ -e "$state_dir/timer-remaining-notification.$sequence_key.id" ]]

# Simulate Quickshell teardown racing the new widget's first daemon snapshot.
# Whether the old close or the new update wins flock first, the final owner
# must be the new session and exactly one per-timer notification state remains.
for ((race_index = 1; race_index <= 12; ++race_index)); do
    old_session="$current_session"
    new_session="widget-session-race-$race_index"
    "$SCRIPT" close 2 "$old_session" &
    old_close_pid=$!
    "$SCRIPT" update "$sequence_new_session" bar '' clockwise shrink left-to-right 0 1 "$new_session" &
    new_update_pid=$!
    wait "$old_close_pid"
    wait "$new_update_pid"
    mapfile -t sequence_state_lines < "$sequence_state"
    [[ "${sequence_state_lines[0]-}" == "$new_session" ]]
    [[ -e "$state_dir/timer-remaining-notification.$sequence_key.id" ]]
    id_file_count="$(find "$state_dir" -maxdepth 1 -type f -name 'timer-remaining-notification.*.id' | wc -l | tr -d '[:space:]')"
    [[ "$id_file_count" == 1 ]]
    current_session="$new_session"
done

bash -n "$SCRIPT"
qsw_assert_delimiter_balance "$SECTION" 'Timer remaining-notification settings QML delimiters'
qsw_assert_delimiter_balance "$WIDGET" 'TimerWidget QML delimiters'
printf 'Timer per-notification remaining-time indicators, dual background modes, four-way fill direction, timer-only compact cards, independent IDs, cleanup, Timer widget separation, settings and profile handling: PASS\n'
