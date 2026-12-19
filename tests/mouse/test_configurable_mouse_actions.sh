#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
GROUP="$ROOT/components/settings/groups/SettingsMouseActionsGroup.qml"

for module in cava volume weather clock player; do
    for button in Left Middle Right; do
        key="${module}Mouse${button}Action"
        qsw_assert_contains "$CONFIG" "property string $key: SettingsDefaults.value(\"$key\")" "$key is exposed by Config"
        qsw_assert_contains "$DEFAULTS" "$key:" "$key has a profile default"
        qsw_assert_contains "$PERSIST" "$key: config.$key" "$key is persisted"
    done
done

qsw_assert_contains "$SCHEMA" 'var moduleMouseDefaults' 'module mouse action IDs are normalized in profile schema'
qsw_assert_contains "$APPLY" 'var moduleMouseActions' 'module mouse action IDs are applied from profiles'
qsw_assert_contains "$APPLY" 'Config[field] = moduleMouseValid[moduleId].indexOf(action)' 'invalid module actions fall back to established defaults'
qsw_assert_contains "$APPLY" 'Config[field] = moduleMouseActions[moduleId][buttonId]' 'older sparse profiles explicitly restore established click defaults'
qsw_assert_contains "$DEFAULTS" 'cavaMouseLeftAction: "playback_toggle"' 'CAVA left-click keeps playback toggle by default'
qsw_assert_contains "$DEFAULTS" 'cavaMouseRightAction: "mopidy_toggle"' 'CAVA right-click keeps Mopidy toggle by default'
qsw_assert_contains "$DEFAULTS" 'volumeMouseRightAction: "streams_toggle"' 'volume right-click keeps stream expansion by default'
qsw_assert_contains "$DEFAULTS" 'weatherMouseRightAction: "manual_refresh"' 'weather right-click keeps manual refresh by default'
qsw_assert_contains "$DEFAULTS" 'clockMouseLeftAction: "calendar"' 'clock left-click keeps calendar toggle by default'
qsw_assert_contains "$DEFAULTS" 'clockMouseRightAction: "settings"' 'clock right-click keeps settings toggle by default'
qsw_assert_contains "$DEFAULTS" 'playerMouseLeftAction: "playback_toggle"' 'Player left-click keeps playback toggle by default'
qsw_assert_contains "$DEFAULTS" 'playerMouseRightAction: "mopidy_toggle"' 'Player right-click keeps Mopidy toggle by default'
qsw_assert_contains "$GROUP" 'model: root.buttonIds.length' 'settings group supports context-specific button sets'
qsw_assert_contains "$GROUP" 'import "../../.."' 'settings group imports the project qmldir so Config singleton resolves'
qsw_assert_contains "$GROUP" 'settings.save()' 'mouse action changes are saved'
qsw_assert_contains "$GROUP" 'function syncSelections()' 'mouse action selectors resync after profile application'
qsw_assert_contains "$GROUP" 'onCavaMouseLeftActionChanged()' 'mouse action selectors listen for Config updates'
qsw_assert_contains "$SCOPES" '"time": [' 'clock actions have a dedicated settings scope'
qsw_assert_contains "$RESETS" 'function resetCavaSettingsImplementation' 'CAVA reset is independently scoped'
qsw_assert_contains "$RESETS" 'function resetVolumeSettingsImplementation' 'volume reset is independently scoped'
qsw_assert_contains "$RESETS" 'function resetClockSettingsImplementation' 'clock reset is independently scoped'

qsw_assert_contains "$ROOT/components/Cava.qml" 'MouseActions.actionForButton' 'CAVA dispatches configurable button actions'
qsw_assert_contains "$ROOT/components/Volumes.qml" 'MouseActions.actionForButton' 'volume dispatches configurable button actions'
qsw_assert_contains "$ROOT/components/WeatherNow.qml" 'MouseActions.actionForButton' 'weather dispatches configurable button actions'
qsw_assert_contains "$ROOT/components/TimeWidget.qml" 'MouseActions.actionForButton' 'clock dispatches configurable button actions'
qsw_assert_contains "$ROOT/components/Player.qml" 'MouseActions.actionForButton' 'Player dispatches configurable button actions'
qsw_assert_contains "$ROOT/components/Volumes.qml" 'Qt.LeftButton | Qt.MiddleButton | Qt.RightButton' 'volume supports all configurable mouse buttons'
qsw_assert_contains "$ROOT/components/Volumes.qml" 'else mouse.accepted = false' 'unassigned volume clicks pass through to sliders'
qsw_assert_contains "$ROOT/components/Player.qml" 'Config.playerMouseLeftAction, Config.playerMouseMiddleAction, Config.playerMouseRightAction' 'Player resolves all three configured mouse buttons'
qsw_assert_contains "$ROOT/components/Player.qml" 'else mouse.accepted = false' 'Nothing leaves Player background clicks inert'

qsw_assert_delimiter_balance "$GROUP" 'mouse action settings component delimiters'
qsw_assert_delimiter_balance "$ROOT/components/Volumes.qml" 'volume mouse action QML delimiters'
qsw_assert_delimiter_balance "$ROOT/components/Player.qml" 'Player mouse action QML delimiters'
qsw_assert_delimiter_balance "$APPLY" 'module mouse action profile apply delimiters'
qsw_assert_delimiter_balance "$RESETS" 'mouse action reset delimiters'
printf 'Configurable mouse actions: profile plumbing, settings and module dispatch: OK\n'
