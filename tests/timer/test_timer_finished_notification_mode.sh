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
SHELL="$ROOT/shell.qml"
CHECK="$ROOT/CHECK.sh"
HELPER="$ROOT/js/timer/TimerFinishedNotification.js"
WIDGET="$ROOT/components/TimerWidget.qml"

for file in "$CONFIG" "$DEFAULTS" "$APPLY" "$PERSIST" "$SCHEMA" "$RESETS" "$SCOPES" "$SECTION" "$SHELL" "$HELPER" "$WIDGET"; do
    [[ -s "$file" ]] || { echo "Timer finished notification source missing: $file" >&2; exit 1; }
done

# The old popup remains the default. Profiles can select the desktop service or both.
qsw_assert_contains "$CONFIG" 'property string timerFinishedNotificationMode: SettingsDefaults.value("timerFinishedNotificationMode")'
qsw_assert_contains "$DEFAULTS" 'timerFinishedNotificationMode: "popup"'
qsw_assert_contains "$APPLY" 'if (o.timerFinishedNotificationMode !== undefined)'
qsw_assert_contains "$APPLY" '["popup", "system", "both"].indexOf(finishedNotificationMode) >= 0'
qsw_assert_contains "$APPLY" ': "popup"'
qsw_assert_contains "$PERSIST" 'timerFinishedNotificationMode: config.timerFinishedNotificationMode'
qsw_assert_contains "$SCHEMA" 'p.timerFinishedNotificationMode = "popup"'
qsw_assert_contains "$SCHEMA" 'else if (isSparse)' 
qsw_assert_contains "$RESETS" '"timerFinishedNotificationMode"'
qsw_assert_contains "$RESETS" 'timerDefaults.timerFinishedNotificationMode !== undefined'
qsw_assert_contains "$SCOPES" '{ prefixes: ["timerFinished"], keys: ["timerRemainingNotificationEnabled", "timerRemainingIndicatorStyle", "timerRemainingIndicatorColor", "timerRemainingIndicatorDirection", "timerRemainingBackgroundMode", "timerRemainingBackgroundDirection", "timerRemainingNotificationCompact"] }' 

# UI choice is on Timer -> Finished window and remains within the timerFinished save scope.
qsw_assert_contains "$SECTION" 'heading: "Оповещение об окончании"'
qsw_assert_contains "$SECTION" 'changeKeys: ({ keys: ["timerFinishedNotificationMode"] })'
qsw_assert_contains "$SECTION" 'model: ["Всплывающее окно", "Системное уведомление", "Оба варианта"]'
qsw_assert_contains "$SECTION" 'Config.timerFinishedNotificationMode = ["popup", "system", "both"][index] || "popup"'
qsw_assert_contains "$SECTION" 'settingsSearchId: "timers.finished.notification-mode"'
qsw_assert_contains "$SECTION" 'должен быть включён модуль «Уведомления»'
qsw_assert_contains "$SECTION" 'Новый режим применяется к следующим завершениям'

# Route the expiration event using the mode sampled at the completion transition.
qsw_assert_contains "$HELPER" 'function resolveCompletionDelivery(value)'
qsw_assert_contains "$HELPER" 'deliveryMode: normalizeMode(deliveryMode)'
qsw_assert_contains "$SHELL" 'TimerFinishedNotification.resolveCompletionDelivery(Config.timerFinishedNotificationMode)'
qsw_assert_contains "$SHELL" 'if (delivery.system)'
qsw_assert_contains "$SHELL" 'TimerFinishedNotification.systemNotificationCommand(notificationBody)'
qsw_assert_contains "$SHELL" 'if (delivery.popup)'
qsw_assert_contains "$SHELL" 'property var timerFinishedPopupQueue: []'
qsw_assert_contains "$SHELL" 'function enqueueTimerFinishedPopup(file, comment, color, timerText, deliveryMode)'
qsw_assert_contains "$SHELL" 'function dismissTimerFinishedPopup()'
qsw_assert_contains "$SHELL" 'TimerFinishedNotification.enqueuePopup(shell.timerFinishedPopupQueue, entry)'
qsw_assert_contains "$SHELL" 'TimerFinishedNotification.dequeuePopup(shell.timerFinishedPopupQueue)'
qsw_assert_contains "$SHELL" 'shell.enqueueTimerFinishedPopup(file, comment, color, timerText, delivery.mode)'
qsw_assert_contains "$SHELL" 'shell.dismissTimerFinishedPopup()'
qsw_assert_contains "$HELPER" '"notify-send"'
qsw_assert_contains "$HELPER" '"Таймер завершён"'
qsw_assert_contains "$HELPER" '"--expire-time=8000"'
qsw_assert_contains "$WIDGET" 'TimerFinishedNotification.updateDingState(root.dingState, items)'
qsw_assert_before "$WIDGET" 'TimerFinishedNotification.updateDingState(root.dingState, items)' 'const visible = (items || []).slice(0, 5)'
qsw_assert_contains "$WIDGET" 'root.timerFinished(item.file'

registered="$(grep -Fxc 'run_test "$ROOT/tests/timer/test_timer_finished_notification_mode.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo "Timer finished notification test must be registered exactly once (found $registered)" >&2; exit 1; }

qsw_assert_delimiter_balance "$SECTION" 'Timer finished notification Settings QML delimiters'
qsw_assert_delimiter_balance "$WIDGET" 'TimerWidget completion notification QML delimiters'
qsw_assert_delimiter_balance "$SHELL" 'Timer finished notification shell QML delimiters'
qsw_assert_delimiter_balance "$HELPER" 'Timer finished notification helper delimiters'

echo 'Timer finished notification mode: defaults, persistence, all-timer transitions, popup FIFO, UI and runtime routing: OK'
