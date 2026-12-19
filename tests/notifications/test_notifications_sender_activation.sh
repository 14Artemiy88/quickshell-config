#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/notifications/Notifications.qml"
HELPER="$ROOT/js/notifications/NotificationActivation.js"
SUITE="$ROOT/tests/qml/notifications/sender_activation.qml"

[[ -s "$HELPER" && -s "$SUITE" ]] || { echo 'notification sender activation helper/QML suite is missing' >&2; exit 1; }
qsw_assert_contains "$QML" 'import "../../js/notifications/NotificationActivation.js" as NotificationActivation' 'Notifications imports sender activation resolver'
qsw_assert_contains "$QML" 'function notificationSenderDesktopEntry(notification)' 'sender desktop entry resolver is wired'
qsw_assert_contains "$QML" 'NotificationActivation.desktopEntryCandidates(' 'activation uses conservative candidate resolution'
qsw_assert_contains "$QML" 'function activateNotification(notification, defaultAction, desktopEntry)' 'notification activation has a shared handler'
qsw_assert_contains "$QML" 'root.requestNotificationWindowActivation(notification, windowEntry)' 'non-Telegram activation keeps the established post-action KWin raise'
qsw_assert_contains "$QML" 'function requestTelegramWindowActivationBeforeDefaultAction(notification, defaultAction, desktopEntry)' 'Telegram can queue KWin activation before invoking its default action'
qsw_assert_contains "$QML" 'NotificationActivation.isTelegramNotification(notification, windowEntry)' 'Telegram-specific ordering is selected only from a stable identity'
qsw_assert_contains "$QML" 'request.activateDefaultActionAfterRaise === true' 'Telegram default action runs only after the queued window raise completes'
qsw_assert_contains "$HELPER" 'function isTelegramNotification(notification, desktopEntry)' 'Telegram detection uses trusted desktop/window identities'
qsw_assert_contains "$HELPER" 'defaultAction.invoke()' 'protocol default action is invoked by the shared activation helper'
qsw_assert_contains "$HELPER" 'desktopEntry.execute()' 'generic fallback is executed by the shared activation helper'
qsw_assert_before "$HELPER" 'defaultAction.invoke()' 'desktopEntry.execute()' 'conversation-specific default action is preferred over generic application launch'
qsw_assert_contains "$QML" 'property var senderDesktopEntry: defaultAction && typeof defaultAction.invoke === "function"' 'cards with a protocol default action skip generic desktop lookup'
qsw_assert_contains "$QML" 'property var senderDesktopEntry' 'notification cards retain a resolved sender entry when default action is absent'
qsw_assert_contains "$QML" '(card.defaultAction !== null || card.senderDesktopEntry !== null)' 'body is clickable when a default action or installed sender exists'
qsw_assert_contains "$QML" 'onClicked: root.activateNotification(' 'body click uses the activation handler'
qsw_assert_contains "$QML" 'NotificationActivation.activate(' 'QML delegates activation ordering to the tested helper'
qsw_assert_contains "$QML" 'function() { return root.notificationSenderDesktopEntry(notification) }' 'generic app lookup remains lazy'
qsw_assert_contains "$QML" 'activation.source === "desktopEntry"' 'only generic app fallback uses local card dismissal'
qsw_assert_contains "$HELPER" 'if (observedIds.length > 1)' 'ambiguous observed names are rejected'
qsw_assert_contains "$HELPER" 'normalized(app.name) !== appName' 'installed-entry fallback requires an exact app name'
qsw_assert_contains "$HELPER" 'function windowActivationIdentifiers(notification, desktopEntry)' 'KWin bridge receives only conservative window identities'
qsw_assert_not_contains "$QML" 'Quickshell.execDetached(["sh"' 'notification sender activation does not execute shell command strings'
qsw_assert_delimiter_balance "$QML" 'Notifications QML delimiters'
qsw_assert_delimiter_balance "$HELPER" 'Notification activation helper delimiters'
qsw_assert_delimiter_balance "$SUITE" 'Notification sender activation QML suite delimiters'

echo 'notification sender activation, exact/default actions, and ambiguity guards: OK'
