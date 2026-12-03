#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
FILE="$ROOT/components/TimerWidget.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'timerIconEnabled' \
 'timerAlarmIconEnabled' \
 'Config.timerIconEnabled' \
 'Config.timerAlarmIconEnabled'; do
 qsw_assert_contains "$FILE" "$needle" "timer/alarm icon visibility contract: $needle"
done
qsw_assert_not_contains "$FILE" 'visible: true // forced icon visibility' 'icon visibility must stay configurable'
echo 'timer and alarm icon visibility settings: OK'
