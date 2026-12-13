#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/notifications/Notifications.qml"
HELPER="$ROOT/js/notifications/NotificationLifecycle.js"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
README="$ROOT/README.md"
SUITE="$ROOT/tests/qml/notifications/notification_lifecycle.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
CHECK="$ROOT/CHECK.sh"

for file in "$QML" "$HELPER" "$CONFIG" "$DEFAULTS" "$PERSIST" "$APPLY" "$SCHEMA" "$RESETS" "$README" "$SUITE" "$RUNNER"; do
    [[ -s "$file" ]] || { printf 'Notification lifecycle: missing %s\n' "$file" >&2; exit 1; }
done

qsw_assert_contains "$QML" 'import "../../js/notifications/NotificationLifecycle.js" as NotificationLifecycle' 'suppression deadline helper is imported'
qsw_assert_contains "$QML" 'NotificationLifecycle.upsertSuppressedRecord(' 'suppressed records use stable ID upsert'
qsw_assert_contains "$QML" 'function suppressNotification(notification, resetDeadline)' 'deadline reset is explicit'
qsw_assert_contains "$QML" 'function reconcileDndNotifications(resetDeadlineForId)' 'policy reconciliation can target one replaced notification'
qsw_assert_contains "$QML" 'function nextSuppressedExpirationAt()' 'DND expiry scheduler finds the nearest deadline'
qsw_assert_contains "$QML" 'function scheduleSuppressedExpiration()' 'DND expiry scheduler is restarted only when records change'
qsw_assert_contains "$QML" 'onDndSuppressedRecordsChanged: root.scheduleSuppressedExpiration()' 'DND record changes re-arm the one-shot timer'
qsw_assert_contains "$QML" 'dndSuppressedExpirationTimer.interval = Math.max(1, Math.ceil(next - Date.now()))' 'DND expiry sleeps until the nearest record deadline'
qsw_assert_not_contains "$QML" 'interval: 250' 'DND suppressed expiry must not poll every 250 ms'
qsw_assert_section_contains "$QML" 'id: dndSuppressedExpirationTimer' 'Timer {' 'repeat: false' 'DND suppressed expiration is a one-shot timer'
qsw_assert_contains "$QML" 'root.suppressNotification(notification, resetId !== "" && resetId === id)' 'only the targeted replacement restarts its deadline'
qsw_assert_contains "$QML" 'root.reconcileDndNotifications(id)' 'Notify(replacesId) refreshes only its own suppression deadline'
qsw_assert_contains "$HELPER" 'previous !== null && resetDeadline !== true' 'ordinary reconciliation preserves previous deadline'
qsw_assert_contains "$HELPER" 'firstMatchIndex' 'duplicate cleanup preserves the first FIFO slot'
qsw_assert_contains "$HELPER" 'duration > 0 ? currentTime + duration : 0' 'zero timeout remains non-expiring'
qsw_assert_contains "$HELPER" 'function canProcessDeferredRefresh(' 'deferred work is guarded by module generation'
qsw_assert_contains "$HELPER" 'function clearPendingRefreshForGeneration(' 'stale callbacks cannot clear pending IDs from a newer generation'
qsw_assert_contains "$QML" 'NotificationLifecycle.clearPendingRefreshForGeneration(' 'pending ID cleanup is generation-scoped'
qsw_assert_contains "$QML" 'root.notificationModuleGeneration += 1' 'every Notifications toggle invalidates deferred work'
qsw_assert_contains "$QML" 'NotificationLifecycle.canProcessDeferredRefresh(' 'replacesId refresh checks its scheduled generation'

qsw_assert_contains "$CONFIG" 'property bool notificationsDoNotDisturb: SettingsDefaults.value("notificationsDoNotDisturb")' 'DND has a stable default'
qsw_assert_contains "$DEFAULTS" 'notificationsDoNotDisturb: false' 'new profiles default to DND disabled'
qsw_assert_contains "$PERSIST" 'notificationsDoNotDisturb: config.notificationsDoNotDisturb' 'DND preference is persisted'
qsw_assert_contains "$PERSIST" 'notificationsDndAllowedApps: String(config.notificationsDndAllowedApps || "")' 'DND allow rules are persisted'
qsw_assert_contains "$PERSIST" 'notificationsDndBlockedApps: String(config.notificationsDndBlockedApps || "")' 'DND block rules are persisted'
qsw_assert_contains "$PERSIST" 'notificationsHistoryIgnoredApps: String(config.notificationsHistoryIgnoredApps || "")' 'history exclusion rules are persisted'
qsw_assert_contains "$APPLY" 'Config.notificationsDoNotDisturb = o.notificationsDoNotDisturb === true' 'DND preference is restored from settings'
qsw_assert_contains "$SCHEMA" 'p.notificationsDoNotDisturb' 'DND profile value is schema-normalized'
qsw_assert_contains "$RESETS" 'config.notificationsDoNotDisturb = defaults.notificationsDoNotDisturb === true' 'DND reset follows active profile defaults'
qsw_assert_not_contains "$PERSIST" 'notificationsSeenSenders' 'runtime sender catalog is not persisted'
qsw_assert_not_contains "$PERSIST" 'notificationHistory:' 'notification content history is not persisted'

qsw_assert_contains "$README" 'Полный перезапуск процесса уничтожает' 'README distinguishes process restart from QML reload'
qsw_assert_contains "$README" 'не восстанавливают с диска' 'README states that D-Bus notification objects do not survive process restart'
qsw_assert_contains "$README" 'настройки DND: главный переключатель и правила приложений' 'README documents persisted DND configuration'
qsw_assert_contains "$CHECK" 'test_notifications_lifecycle.sh' 'notification lifecycle test is registered'
[[ "$(grep -Fxc 'run_test "$ROOT/tests/notifications/test_notifications_lifecycle.sh"' "$CHECK" || true)" -eq 1 ]] || {
    echo 'Notification lifecycle test must be registered exactly once' >&2
    exit 1
}
qsw_assert_delimiter_balance "$HELPER" 'Notification lifecycle JavaScript delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Notification lifecycle QML test delimiters'

[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 10 ]] || {
    echo 'Notification lifecycle QML suite must contain ten cases' >&2
    exit 1
}
qsw_assert_contains "$SUITE" 'Test.finish("notification-lifecycle", 10)' 'Notification lifecycle suite marker is correct'
bash -n "$RUNNER" "$ROOT/tests/notifications/test_notifications_lifecycle.sh"
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: notification lifecycle QML suite not executed: %s\n' "$binary"
fi
printf 'Notification lifecycle deadline stability, duplicate cleanup, DND persistence and process-restart contract: PASS\n'
