#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TIMERS="$ROOT/components/settings/sections/SettingsTimersSection.qml"; PLAYER="$ROOT/components/settings/sections/SettingsPlayerSection.qml"
for token in 'function moveTimerIconOrder(iconId, delta)' 'DragReorderHandle {' 'id: timerIconOrderRepeater' 'function moveTimerIconOrderTo(iconId, destination)' 'Config.timerIconOrder === "timer-left" ? ["timer", "alarm"] : ["alarm", "timer"]' 'text: modelData === "alarm" ? "Будильник" : "Таймер"' 'targetProperty: modelData === "timer" ? "timerIconSize" : "timerAlarmIconSize"' 'targetProperty: modelData === "timer" ? "timerIconX" : "timerAlarmIconX"' 'targetProperty: modelData === "timer" ? "timerIconY" : "timerAlarmIconY"'; do qsw_assert_contains "$TIMERS" "$token"; done
ROW_START='model: Config.timerIconOrder === "timer-left" ? ["timer", "alarm"] : ["alarm", "timer"]'
ROW_END='label: "Минимальная высота блока таймеров"'
for token in 'SettingsTextField {' 'targetProperty: modelData === "timer" ? "timerIconSize" : "timerAlarmIconSize"' 'targetProperty: modelData === "timer" ? "timerIconX" : "timerAlarmIconX"' 'targetProperty: modelData === "timer" ? "timerIconY" : "timerAlarmIconY"' 'DragReorderHandle {' 'listRepeater: timerIconOrderRepeater' 'root.moveTimerIconOrderTo(modelData, toIndex)'; do qsw_assert_section_contains "$TIMERS" "$ROW_START" "$ROW_END" "$token"; done
qsw_assert_section_not_contains "$TIMERS" "$ROW_START" 'DragReorderHandle {' 'Item {'
qsw_assert_not_contains "$TIMERS" 'timerIconOrderCombo'
for token in 'Config.timerIconX = Math.round(oldAlarmX)' 'Config.timerAlarmIconX = Math.round(oldTimerX)' 'root.settings.save()'; do qsw_assert_contains "$TIMERS" "$token"; done
qsw_assert_ancestor_prefix_contains "$PLAYER" 'Row {' 'text: "Высота"' 'Item { width: 210; height: 24 }'
qsw_assert_ancestor_prefix_contains "$PLAYER" 'Row {' 'value: Config.playerProgressY' 'Item { width: 210; height: 30 }'
for token in 'label: "Размер"' 'label: "Шрифт"' 'label: "Смещение по Y"' 'label: "Отступ справа"'; do qsw_assert_contains "$PLAYER" "$token"; done
for token in 'text: "Размер оставшегося времени"' 'text: "Шрифт оставшегося времени"' 'text: "Смещение оставшегося времени по Y"' 'text: "Отступ оставшегося времени справа"'; do qsw_assert_not_contains "$PLAYER" "$token"; done
for file in "$ROOT"/components/settings/sections/mopidy/*.qml; do
    qsw_assert_all_brace_blocks_not_contains "$file" 'Text {' 'width: 180' "${file##*/} text labels avoid legacy 180px width"
    qsw_assert_all_brace_blocks_not_contains "$file" 'Text {' 'width: 220' "${file##*/} text labels avoid legacy 220px width"
done
echo 'Settings label spacing and timer icon reorder: OK'
