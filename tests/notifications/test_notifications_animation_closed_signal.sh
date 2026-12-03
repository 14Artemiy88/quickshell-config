#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/notifications/Notifications.qml"
source "$ROOT/tests/lib/assertions.sh"
qsw_assert_section_contains "$FILE" 'RetainableLock {' '// A single normalized transition' 'object: card.notification' 'notification delegate retains its source object'
qsw_assert_section_contains "$FILE" 'RetainableLock {' '// A single normalized transition' 'locked: card.notification !== null' 'notification delegate lock follows source object'
qsw_assert_before "$FILE" 'function onClosed(reason)' 'card.startNotificationExit("notification-closed")' 'closed signal handler starts exit'
qsw_assert_before "$FILE" 'card.startNotificationExit("notification-closed")' 'ListView.onRemove: card.startNotificationExit("listview-remove")' 'closed signal runs before ListView fallback'
for needle in 'if (removalPending)' 'ListView.delayRemove = true' 'root.activeNotificationExitCount += 1' 'exitAnimation.start()'; do
 qsw_assert_section_contains "$FILE" 'function startNotificationExit(trigger)' 'function finishNotificationExit()' "$needle" "notification exit lifecycle: $needle"
done
echo 'notification object retained; closed signal starts exit before model removal; duplicate trigger is guarded: OK'
