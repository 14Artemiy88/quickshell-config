#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SECTION="$ROOT/components/settings/sections/SettingsTimersSection.qml"
OPTIONS="$ROOT/components/TimerOptions.qml"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
RESETS="$ROOT/js/settings/SettingsResets.js"

qsw_assert_contains "$SECTION" 'SettingsIconStyleEditor {' 'Timer action icons use shared icon editor'
qsw_assert_contains "$SECTION" 'iconProperty: timerOptionsActionIconRow.keyPrefix + "Icon"' 'dynamic action glyph key is preserved'
qsw_assert_contains "$SECTION" 'sizeProperty: timerOptionsActionIconRow.keyPrefix + "IconSize"' 'dynamic icon size key is preserved'
qsw_assert_contains "$SECTION" 'colorProperty: timerOptionsActionIconRow.keyPrefix + "IconColor"' 'dynamic icon color key is present'
qsw_assert_contains "$SECTION" 'offsetXProperty: timerOptionsActionIconRow.keyPrefix + "IconX"' 'dynamic icon X key is present'
qsw_assert_contains "$SECTION" 'offsetYProperty: timerOptionsActionIconRow.keyPrefix + "IconY"' 'dynamic icon Y key is present'
qsw_assert_contains "$SECTION" 'enabledProperty: timerOptionsActionIconRow.keyPrefix + "IconEnabled"' 'dynamic visibility key is preserved'
qsw_assert_contains "$SECTION" 'DragReorderHandle {' 'action icon drag ordering remains available'
qsw_assert_contains "$SECTION" 'timerOptionsActionIconOrder' 'action order Config key remains unchanged'
for role in Comment Duration Refresh Pause Color; do
  for suffix in Color X Y; do
    key="timerOptions${role}Icon${suffix}"
    case "$suffix" in
      Color) qsw_assert_contains "$CONFIG" "property string $key:" "$key has a Config property" ;;
      X|Y) qsw_assert_contains "$CONFIG" "property int $key:" "$key has a Config property" ;;
    esac
    qsw_assert_contains "$DEFAULTS" "$key:" "$key has a profile default"
    qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted"
    qsw_assert_contains "$APPLY" "o.$key !== undefined" "$key is applied"
    qsw_assert_contains "$RESETS" "\"$key\"" "$key is included in Timer Reset"
  done
done
qsw_assert_contains "$OPTIONS" 'iconX: modelData.x' 'runtime uses action icon X offset'
qsw_assert_contains "$OPTIONS" 'iconY: modelData.y' 'runtime uses action icon Y offset'
qsw_assert_contains "$OPTIONS" 'modelData.color' 'runtime uses the per-action icon color'
qsw_assert_contains "$OPTIONS" 'baseColor: String(modelData.color || "").trim().length > 0' 'per-icon color takes precedence over selected timer color'
qsw_assert_not_contains "$OPTIONS" 'baseColor: root.selected && root.selected.color ? root.selected.color : Config.text' 'legacy color override no longer masks per-icon color'
qsw_assert_delimiter_balance "$SECTION" 'Timer section delimiter balance after icon editor migration'
qsw_assert_delimiter_balance "$OPTIONS" 'TimerOptions delimiter balance after icon style integration'

echo 'Timer action icons use complete shared six-field SettingsIconStyleEditor: PASS'
