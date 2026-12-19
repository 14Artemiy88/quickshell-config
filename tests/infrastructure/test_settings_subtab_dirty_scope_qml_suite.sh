#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/subtab_dirty_indicators.qml"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" ]] || { echo 'Settings subtab dirty-scope QML runner is missing' >&2; exit 1; }
[[ -f "$SUITE" && -f "$SCOPES" && -f "$CHECK" ]] || { echo 'Settings subtab dirty-scope sources are missing' >&2; exit 1; }

grep -Fq '{ keys: ["playerMouseLeftAction", "playerMouseMiddleAction", "playerMouseRightAction", "playerPriority", "playerUpdateInterval"] }' "$SCOPES" || { echo 'Player General scope contains unrelated text-style keys' >&2; exit 1; }
grep -Fq '{ prefixes: ["playerSilence"], keys: ["playerFont"] }' "$SCOPES" || { echo 'Player Silence scope does not own playerFont' >&2; exit 1; }
grep -Fq '{ prefixes: ["playerMeta", "playerMetadata"], keys: ["playerBoldArtist", "playerTextOutlineColor", "playerTextOutlineWidth", "playerTextOutlineEnabled"] }' "$SCOPES" || { echo 'Player Metadata scope is not limited to metadata settings' >&2; exit 1; }
grep -Fq 'Player text roles mark only their owning subtab' "$SUITE" || { echo 'QML suite is missing Player subtab dirty-state regression coverage' >&2; exit 1; }
grep -Fq '{ prefixes: ["timerFinished"], keys: ["timerRemainingNotificationEnabled"' "$SCOPES" || { echo 'Timer Finish subtab does not own timerFinished settings' >&2; exit 1; }
grep -Fq 'Timer completion settings mark only the Finish subtab' "$SUITE" || { echo 'QML suite is missing Timer Finish subtab regression coverage' >&2; exit 1; }
grep -Fq '{ keys: ["timerPresetDefaults", "timerRandomColorMode", "timerRandomColorMin", "timerRandomColorMax", "timerMouseLeftAction", "timerMouseMiddleAction", "timerMouseRightAction", "timerMouseAdjustStep"] }' "$SCOPES" || { echo 'Timer General scope is missing its preset, color, or mouse-action settings' >&2; exit 1; }
grep -Fq '"timerWheelStep", "timerCommentAlignFurthest"' "$SCOPES" || { echo 'Timer Layout scope does not own the mouse-wheel step setting' >&2; exit 1; }
grep -Fq 'Timer layout controls mark only the Layout subtab' "$SUITE" || { echo 'QML suite is missing Timer Layout ownership regression coverage' >&2; exit 1; }
grep -Fq 'Test.finish("settings-subtab-dirty-indicators", 7)' "$SUITE" || { echo 'QML dirty-indicator suite does not account for the Timer and Player regression cases' >&2; exit 1; }
qsw_assert_delimiter_balance "$SUITE" 'Settings subtab dirty-scope QML suite delimiters'
qsw_assert_delimiter_balance "$SCOPES" 'Settings subtab scope delimiters'

registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_subtab_dirty_scope_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Settings subtab dirty-scope guard must be registered exactly once in CHECK.sh' >&2; exit 1; }
bash -n "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit 1; }
    printf 'SKIP: Settings subtab dirty-state QML suite not executed: %s\n' "$binary"
fi
printf 'Settings subtab dirty-scope QML suite: seven cases, Player ownership, and Timer General/Finish/Layout ownership registered: OK\n'
