#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
PLAYER="$ROOT/components/settings/sections/SettingsPlayerSection.qml"
start5=$'SettingsGroup {\n                visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 5'
start6=$'SettingsGroup {\n                visible: host && host.currentPageId === "player" && host.currentPageSubTabIndex === 6'
end=$'\n    SettingsGroup {'
qsw_assert_section_contains "$PLAYER" "$start5" "$start6" 'targetProperty: "playerProgressTrack"' 'player progress track color stays in progress tab'
qsw_assert_section_contains "$PLAYER" "$start5" "$start6" 'targetProperty: "playerProgressFill"' 'player progress fill color stays in progress tab'
qsw_assert_section_not_contains "$PLAYER" "$start5" "$start6" 'playerCoverOpacityField' 'cover opacity field is absent from progress tab'
qsw_assert_window_contains "$PLAYER" "$start6" 4000 'playerCoverOpacityField' 'cover opacity field stays in cover tab'
printf 'Player progress colors and cover-opacity placement: OK\n'
