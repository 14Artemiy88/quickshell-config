#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
APPLY_CORE="$ROOT/js/settings/SettingsApplyCore.js"
APPLY_PLAYER="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
NAV="$ROOT/js/settings/SettingsSubTabScopes.js"
UI="$ROOT/components/settings/sections/SettingsPlayerSection.qml"
PLAYER="$ROOT/components/Player.qml"

qsw_assert_contains "$CONFIG" 'property string playerSilenceOutlineColor: SettingsDefaults.value("playerSilenceOutlineColor")' 'silence outline color default'
qsw_assert_contains "$CONFIG" 'property int playerSilenceOutlineWidth: SettingsDefaults.value("playerSilenceOutlineWidth")' 'silence outline width default'
qsw_assert_contains "$DEFAULTS" 'playerSilenceOutlineColor: "#000000"' 'profile default color'
qsw_assert_contains "$DEFAULTS" 'playerSilenceOutlineWidth: 1' 'profile default width'
qsw_assert_contains "$PERSISTENCE" 'playerSilenceOutlineColor: String(config.playerSilenceOutlineColor)' 'color persistence'
qsw_assert_contains "$PERSISTENCE" 'playerSilenceOutlineWidth: config.playerSilenceOutlineWidth' 'width persistence'
qsw_assert_contains "$APPLY_CORE" 'if (o.playerSilenceOutlineColor !== undefined) Config.playerSilenceOutlineColor = String(o.playerSilenceOutlineColor)' 'color apply wiring'
qsw_assert_contains "$APPLY_PLAYER" '["playerSilenceOutlineWidth", 0, 4]' 'width clamp'
qsw_assert_contains "$RESETS" '"playerSilenceOutlineColor", "playerSilenceOutlineWidth"' 'reset keys'
qsw_assert_contains "$UI" '"playerSilenceOutlineColor", "playerSilenceOutlineWidth"' 'UI reset keys'
qsw_assert_contains "$UI" 'targetProperty: "playerSilenceOutlineColor"' 'color control target'
qsw_assert_contains "$UI" 'targetProperty: "playerSilenceOutlineWidth"' 'width control target'
qsw_assert_contains "$UI" 'minimum: 0' 'width minimum'
qsw_assert_contains "$UI" 'maximum: 4' 'width maximum'
qsw_assert_contains "$NAV" '{ prefixes: ["playerSilence"], keys: ["playerFont"] }' 'silence font and outline dirty scope'
qsw_assert_contains "$PLAYER" 'readonly property var silenceOutlineOffsets' 'silence outline geometry'
qsw_assert_contains "$PLAYER" 'Primitives.StyledText {' 'silence text uses the shared outline renderer'
qsw_assert_contains "$PLAYER" 'styleId: "playerFont"' 'silence text reads its shared role outline settings'
qsw_assert_contains "$PLAYER" 'model: (Config.textStyleOutlineSettings || ({})).playerFont ? [] : root.silenceOutlineOffsets' 'legacy silence outline is retained only until the shared role entry exists'
qsw_assert_contains "$PLAYER" 'color: Config.playerSilenceOutlineColor' 'legacy fallback keeps the original silence outline color'
qsw_assert_contains "$PLAYER" 'style: Text.Normal' 'silence text does not inherit metadata outline'
qsw_assert_section_not_contains "$PLAYER" 'id: silenceText' '// Metadata grows upward' 'style: Config.playerTextOutlineEnabled ? Text.Outline : Text.Normal' 'silence fallback does not inherit metadata outline toggle'
awk '
  index($0, "// Metadata grows upward") { after = 1 }
  after && index($0, "outlineEnabled: Config.playerTextOutlineEnabled") { found = 1 }
  END { exit(found ? 0 : 1) }
' "$PLAYER" || { printf 'FAIL: metadata section must retain its own outline toggle\n' >&2; exit 1; }

printf 'Player Silence outline rendering/settings/profile/reset wiring: OK\n'
