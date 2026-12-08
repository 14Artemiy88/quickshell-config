#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SECTION="$ROOT/components/settings/sections/SettingsPlayerSection.qml"
PLAYER="$ROOT/components/Player.qml"
STYLED="$ROOT/components/primitives/StyledText.qml"

qsw_assert_contains "$CONFIG" 'property int playerSilenceLineSpacing: SettingsDefaults.value("playerSilenceLineSpacing")' 'Config exposes the Silence line-spacing setting'
qsw_assert_contains "$DEFAULTS" 'playerSilenceLineSpacing: 0' 'legacy and new profiles retain natural line spacing by default'
qsw_assert_contains "$APPLY" '["playerSilenceLineSpacing", 0, 30]' 'profile loading clamps line spacing to the supported range'
qsw_assert_contains "$PERSIST" 'playerSilenceLineSpacing: config.playerSilenceLineSpacing' 'line spacing is written to profile snapshots'
qsw_assert_contains "$RESETS" '"playerSilenceLongFontSize", "playerSilenceLineSpacing"' 'Player reset includes the new setting'
qsw_assert_contains "$SCOPES" '{ prefixes: ["playerSilence"], keys: ["playerFont"] }' 'the Player Silence subtab captures this key through its prefix scope'

qsw_assert_contains "$SECTION" '"playerSilenceLongFontSize", "playerSilenceLineSpacing"' 'Silence group Save/Reset scope includes line spacing'
qsw_assert_contains "$SECTION" 'label: "Доп. интервал между строками"' 'the setting is labelled separately from metadata spacing'
qsw_assert_contains "$SECTION" 'value: Config.playerSilenceLineSpacing' 'the field follows active profile and Reset values'
qsw_assert_contains "$SECTION" 'minimum: 0' 'zero disables additional spacing'
qsw_assert_contains "$SECTION" 'maximum: 30' 'the field has a bounded range'
qsw_assert_contains "$SECTION" 'targetProperty: "playerSilenceLineSpacing"' 'the field writes to the dedicated Config key'
qsw_assert_contains "$SECTION" 'saveOnEdit: true' 'the setting saves through the standard settings field'

qsw_assert_contains "$PLAYER" 'readonly property int effectivePlayerSilenceLineSpacing:' 'runtime scales additional spacing with Player presentation'
qsw_assert_contains "$PLAYER" 'readonly property real silenceTextLineHeight:' 'runtime converts the spacing into a proportional line-height'
qsw_assert_contains "$PLAYER" 'lineHeight: silenceText.needsMultiline ? root.silenceTextLineHeight : 1' 'main Silence text applies spacing only when wrapped'
qsw_assert_contains "$PLAYER" 'lineHeight: needsMultiline ? root.silenceTextLineHeight : 1' 'outline copies use the same multiline line-height'
qsw_assert_count "$PLAYER" 'lineHeightMode: Text.ProportionalHeight' 2 'main and outline Silence text use proportional line-height'
qsw_assert_contains "$STYLED" 'property alias lineHeight: fillText.lineHeight' 'the shared text primitive exposes line-height'
qsw_assert_contains "$STYLED" 'lineHeight: fillText.lineHeight' 'the shared outline layer mirrors the text line-height'
qsw_assert_contains "$STYLED" 'lineHeightMode: fillText.lineHeightMode' 'the shared outline copies mirror the selected line-height mode'

for file in "$CONFIG" "$PLAYER" "$SECTION" "$STYLED" "$APPLY" "$PERSIST" "$RESETS" "$SCOPES"; do
    qsw_assert_delimiter_balance "$file" "Silence line-spacing delimiter balance: $(basename "$file")"
done

printf 'Player Silence multiline line spacing, settings persistence, Reset and outline alignment: PASS\n'
