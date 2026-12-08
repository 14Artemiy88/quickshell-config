#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASHBOARD="$ROOT/components/Dashboard.qml"
NOTIFICATIONS="$ROOT/components/notifications/Notifications.qml"
CONFIG="$ROOT/Config.qml"

# The persisted DND setting is the single state source; toggle must guard the
# disabled module before changing Config and saving.
qsw_assert_contains "$DASHBOARD" 'function toggleNotificationsDoNotDisturb()'
qsw_assert_before "$DASHBOARD" 'function toggleNotificationsDoNotDisturb()' 'if (!Settings.notifications)' 'DND toggle checks module availability'
qsw_assert_before "$DASHBOARD" 'if (!Settings.notifications)' 'Config.notificationsDoNotDisturb = !Config.notificationsDoNotDisturb' 'DND guard precedes state mutation'
qsw_assert_before "$DASHBOARD" 'Config.notificationsDoNotDisturb = !Config.notificationsDoNotDisturb' 'Settings.save()' 'DND state is persisted after toggle'

qsw_assert_contains "$DASHBOARD" 'id: notificationsDndButton'
qsw_assert_before "$DASHBOARD" 'id: notificationsDndButton' 'enabled: Settings.notifications' 'DND button is disabled with Notifications module'
qsw_assert_before "$DASHBOARD" 'enabled: Settings.notifications' 'Accessible.role: Accessible.Button' 'DND button retains accessible role'
qsw_assert_contains "$DASHBOARD" 'Accessible.name: Config.notificationsDoNotDisturb ? "Выключить режим Не беспокоить" : "Включить режим Не беспокоить"'
qsw_assert_contains "$DASHBOARD" 'color: !enabled ? "transparent"'
qsw_assert_contains "$DASHBOARD" 'dndVisualActive'
qsw_assert_contains "$DASHBOARD" '? Config.accent'
qsw_assert_contains "$DASHBOARD" 'border.width: activeFocus ? 2'
qsw_assert_contains "$DASHBOARD" 'color: notificationsDndButton.dndVisualActive'
qsw_assert_contains "$DASHBOARD" 'Config.black : (notificationsDndButton.activeFocus ? Config.accent'
qsw_assert_contains "$DASHBOARD" 'function onNotificationsDoNotDisturbChanged()'
qsw_assert_contains "$DASHBOARD" 'notificationsDndButton.dndVisualActive = Config.notificationsDoNotDisturb'
qsw_assert_contains "$DASHBOARD" 'id: dndMouse'
qsw_assert_contains "$DASHBOARD" 'root.toggleNotificationsDoNotDisturb()'
qsw_assert_contains "$DASHBOARD" 'Keys.onPressed: function(event)'
qsw_assert_contains "$NOTIFICATIONS" 'Config.notificationsDoNotDisturb'
qsw_assert_contains "$CONFIG" 'property bool notificationsDoNotDisturb: SettingsDefaults.value("notificationsDoNotDisturb")'
echo 'Dashboard DND control, persistence, accessibility and shared Notifications state: OK'
