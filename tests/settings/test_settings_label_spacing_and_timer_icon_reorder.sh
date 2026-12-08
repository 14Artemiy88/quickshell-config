#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
TIMERS="$ROOT/components/settings/sections/SettingsTimersSection.qml"
PLAYER="$ROOT/components/settings/sections/SettingsPlayerSection.qml"

for token in \
  'function moveTimerIconOrder(iconId, delta)' \
  'DragReorderHandle {' \
  'id: timerIconOrderRepeater' \
  'function moveTimerIconOrderTo(iconId, destination)' \
  'Config.timerIconOrder === "timer-left" ? ["timer", "alarm"] : ["alarm", "timer"]' \
  'sectionLabel: modelData === "alarm" ? "Будильник" : "Таймер"'; do
  qsw_assert_contains "$TIMERS" "$token"
done
ROW_START='model: Config.timerIconOrder === "timer-left" ? ["timer", "alarm"] : ["alarm", "timer"]'
ROW_END='label: "Минимальная высота блока таймеров"'
for token in \
  'SettingsIconStyleEditor {' \
  'iconProperty: modelData === "timer" ? "timerIcon" : "timerAlarmIcon"' \
  'sizeProperty: modelData === "timer" ? "timerIconSize" : "timerAlarmIconSize"' \
  'colorProperty: modelData === "timer" ? "timerIconColor" : "timerAlarmIconColor"' \
  'offsetXProperty: modelData === "timer" ? "timerIconX" : "timerAlarmIconX"' \
  'offsetYProperty: modelData === "timer" ? "timerIconY" : "timerAlarmIconY"' \
  'enabledProperty: modelData === "timer" ? "timerIconEnabled" : "timerAlarmIconEnabled"' \
  'DragReorderHandle {' \
  'listRepeater: timerIconOrderRepeater' \
  'root.moveTimerIconOrderTo(modelData, toIndex)'; do
  qsw_assert_section_contains "$TIMERS" "$ROW_START" "$ROW_END" "$token" "Timer icon row includes $token"
done
qsw_assert_section_not_contains "$TIMERS" "$ROW_START" "$ROW_END" 'SettingsTextField {' 'Timer icon glyph no longer uses a hand-built text field'
qsw_assert_not_contains "$TIMERS" 'timerIconOrderCombo'
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY_TIMER="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
APPLY_CORE="$ROOT/js/settings/SettingsApplyCore.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
RUNTIME="$ROOT/components/TimerWidget.qml"
for role in timerIcon timerAlarmIcon; do
  for suffix in Size Color X Y; do
    key="${role}${suffix}"
    case "$suffix" in
      Color) qsw_assert_contains "$CONFIG" "property string $key:" "$key has a Config property" ;;
      Size|X|Y) qsw_assert_contains "$CONFIG" "property int $key:" "$key has a Config property" ;;
    esac
    qsw_assert_contains "$DEFAULTS" "$key:" "$key has a profile default"
    qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted"
    qsw_assert_contains "$RESETS" "\"$key\"" "$key is included in Timer Reset"
    if [[ "$suffix" == "Color" ]]; then
      qsw_assert_contains "$APPLY_CORE" "\"$key\"" "$key is applied"
    else
      qsw_assert_contains "$APPLY_TIMER" "\"$key\"" "$key is normalized/applied"
    fi
    qsw_assert_contains "$RUNTIME" "Config.$key" "$key affects the Timer runtime"
  done
  qsw_assert_contains "$RUNTIME" "Config.${role}Enabled" "${role} visibility is applied at runtime"
done
for token in 'Config.timerIconX = Math.round(oldAlarmX)' 'Config.timerAlarmIconX = Math.round(oldTimerX)' 'root.settings.save()'; do qsw_assert_contains "$TIMERS" "$token"; done
qsw_assert_ancestor_prefix_contains "$PLAYER" 'Row {' 'text: "Высота"' 'Item { width: 210; height: 24 }'
qsw_assert_ancestor_prefix_contains "$PLAYER" 'Row {' 'value: Config.playerProgressY' 'Item { width: 210; height: 30 }'
for token in 'fontFamilyProperty: "playerTimeFont"' 'fontSizeProperty: "playerTimeFontSize"' 'offsetXProperty: "playerTimeX"' 'offsetYProperty: "playerTimeY"' 'heading: "Оставшееся время"'; do qsw_assert_contains "$PLAYER" "$token"; done
for token in 'text: "Размер оставшегося времени"' 'text: "Шрифт оставшегося времени"' 'text: "Смещение оставшегося времени по Y"' 'text: "Отступ оставшегося времени справа"'; do qsw_assert_not_contains "$PLAYER" "$token"; done
for file in "$ROOT"/components/settings/sections/mopidy/*.qml; do
  qsw_assert_all_brace_blocks_not_contains "$file" 'Text {' 'width: 180' "${file##*/} text labels avoid legacy 180px width"
  qsw_assert_all_brace_blocks_not_contains "$file" 'Text {' 'width: 220' "${file##*/} text labels avoid legacy 220px width"
done
echo 'Settings label spacing and Timer icon six-field editor/reorder: PASS'
