#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SETTINGS="$ROOT/components/settings/sections/SettingsNotificationsSection.qml"
README="$ROOT/README.md"
README_EN="$ROOT/README.en.md"
MANUAL="$ROOT/tests/notifications/NOTIFICATION_SERVER_KDE_MANUAL_TESTS.md"

qsw_assert_contains "$SETTINGS" 'heading: "Сервер уведомлений"' 'Notifications settings explain the active D-Bus server'
qsw_assert_contains "$SETTINGS" 'hideWhenDescriptionsHidden: true' 'description-only NotificationServer frame collapses when help descriptions are disabled'
qsw_assert_contains "$SETTINGS" 'не вытесняет уже работающий сервер' 'settings clarify that name ownership is not a priority mechanism'
qsw_assert_contains "$SETTINGS" 'Элементы → Системные службы' 'settings show how to disable the Plasma notification service'
qsw_assert_contains "$SETTINGS" 'busctl --user status org.freedesktop.Notifications' 'settings provide an owner verification command'
qsw_assert_contains "$SETTINGS" 'не отдельный тип System OSD' 'settings distinguish external update notifications from System OSD'
qsw_assert_contains "$README" 'отключите встроенный пункт **Уведомления**' 'Russian README documents Plasma service selection'
qsw_assert_contains "$README_EN" 'disable the built-in **Notifications** entry' 'English README documents Plasma service selection'
qsw_assert_contains "$MANUAL" 'notify-send' 'manual checklist validates the real D-Bus notification route'
qsw_assert_contains "$MANUAL" 'Do not kill `plasmashell`' 'manual checklist avoids terminating the entire desktop shell'
qsw_assert_contains "$ROOT/CHECK.sh" 'test_notifications_kde_server_guidance.sh' 'new KDE ownership test is registered in CHECK'
[[ "$(grep -Fxc 'run_test "$ROOT/tests/notifications/test_notifications_kde_server_guidance.sh"' "$ROOT/CHECK.sh" || true)" -eq 1 ]] || {
  echo 'KDE notification guidance test must be registered exactly once' >&2
  exit 1
}
echo 'KDE NotificationServer ownership guidance and external update notification classification: PASS'
