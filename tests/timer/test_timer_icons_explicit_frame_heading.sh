#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsTimersSection.qml"
qsw_assert_count "$SECTION" 'heading: "Иконки таймера и будильника"' 1 'one explicit timer icon frame heading exists'
qsw_assert_not_contains "$SECTION" 'text: "Иконки таймера и будильника"' 'legacy nested title is removed'
for token in 'showFrame: true' 'host.currentPageSubTabIndex === 2' '"Иконка"' '"Размер"' '"X"' '"Y"' 'Config.timerIcon' 'Config.timerAlarmIcon'; do
    qsw_assert_ancestor_object_contains "$SECTION" 'SettingsGroup {' 'heading: "Иконки таймера и будильника"' "$token" 'timer icon controls remain inside the framed group'
done
qsw_assert_ancestor_object_not_contains "$SECTION" 'SettingsGroup {' 'heading: "Иконки таймера и будильника"' 'text: "Иконки таймера и будильника"' 'timer icon heading is not duplicated inside the group'
qsw_assert_delimiter_balance "$SECTION" 'Timer settings QML delimiter balance'
printf 'Timer icon explicit frame heading: OK (heading moved to frame; controls preserved)\n'
