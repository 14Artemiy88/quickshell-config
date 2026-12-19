#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

HELPER="$ROOT/js/player/PlayerImage.js"
PLAYER="$ROOT/components/Player.qml"
DASHBOARD="$ROOT/components/Dashboard.qml"
OSD="$ROOT/components/osd/SystemOsd.qml"
SECTION="$ROOT/components/settings/sections/SettingsPlayerSection.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
APPLY="$ROOT/js/settings/SettingsApplyTimerPlayer.js"
PERSIST="$ROOT/js/settings/SettingsPersistence.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SUITE="$ROOT/tests/qml/player/cover_visibility.qml"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"

for file in "$HELPER" "$PLAYER" "$DASHBOARD" "$OSD" "$SECTION" "$DEFAULTS" "$APPLY" "$PERSIST" "$RESETS" "$SCOPES" "$SUITE" "$RUNNER"; do
    [[ -s "$file" ]] || { echo "Missing per-backend cover visibility source: $file" >&2; exit 1; }
done

qsw_assert_contains "$HELPER" 'function isCoverEnabled(backendValue, priorityValue)' 'shared per-backend cover visibility policy exists'
qsw_assert_contains "$HELPER" 'function normalizePriority(value)' 'priority normalization preserves legacy defaults and per-backend cover preferences'
qsw_assert_contains "$HELPER" 'item.showCover !== false' 'legacy/missing preference defaults to visible'
qsw_assert_contains "$PLAYER" 'PlayerImage.isCoverEnabled(root.player.player, Config.playerPriority)' 'main Player filters artwork by active backend'
qsw_assert_contains "$PLAYER" 'root.imagePath.endsWith("/album_cover.png")' 'hidden artwork activates the existing no-cover fallback'
qsw_assert_contains "$DASHBOARD" 'PlayerImage.isCoverEnabled(root.playerData.player, Config.playerPriority)' 'Dashboard media card shares the per-backend preference'
qsw_assert_contains "$OSD" 'PlayerImage.isCoverEnabled(root.mediaBackendId, Config.playerPriority)' 'media OSD reacts to per-backend cover preference changes'
qsw_assert_contains "$OSD" 'root.mediaBackendId = String(data.player || "")' 'media OSD tracks the backend owning the active artwork'
qsw_assert_contains "$OSD" 'source: root.presentationMode === "media" && root.mediaCoverEnabled ? root.mediaImagePath : ""' 'integrated media OSD hides disabled artwork'
qsw_assert_contains "$OSD" 'source: root.mediaCoverEnabled ? root.mediaImagePath : ""' 'standalone media OSD hides disabled artwork'
qsw_assert_contains "$SECTION" 'showCover: typeof item === "string" ? true : item.showCover !== false' 'legacy priority entries populate the cover checkbox as enabled'
qsw_assert_contains "$SECTION" 'function togglePlayerCover(index, enabled)' 'cover checkbox updates one backend independently'
qsw_assert_contains "$SECTION" 'settingsSearchLabel: "Плеер — " + String(model.label) + " — показывать обложку"' 'cover checkbox participates in Settings search'
qsw_assert_contains "$SECTION" 'checked: model.showCover' 'cover checkbox reflects persisted backend preference'
qsw_assert_contains "$SECTION" 'showCover: item.showCover !== false' 'priority save retains per-backend cover state'
qsw_assert_contains "$DEFAULTS" '{ id: "deadbeef", enabled: true, showCover: true }' 'new profiles show DeaDBeeF cover by default'
qsw_assert_contains "$DEFAULTS" '{ id: "mopidy", enabled: true, showCover: true }' 'new profiles show Mopidy cover by default'
qsw_assert_contains "$APPLY" 'PlayerImage.normalizePriority(o.playerPriority)' 'profile apply normalizes per-backend cover preferences'
qsw_assert_contains "$HELPER" 'showCover: typeof item === "string" || !item ? true : item.showCover !== false' 'legacy/missing cover preferences default to visible'
qsw_assert_contains "$SUITE" 'ApplyPlayer.apply(applied, { playerPriority:' 'QML suite exercises production profile apply normalization'
qsw_assert_contains "$PERSIST" 'playerPriority: JSON.parse(JSON.stringify(config.playerPriority || []))' 'profile snapshot deep-clones the priority and cover preferences'
qsw_assert_contains "$RESETS" '"playerPriority", "playerUpdateInterval"' 'Player reset restores priority and cover preferences together'
qsw_assert_contains "$RESETS" 'config[name] = PlayerImage.normalizePriority(profilePriority)' 'legacy profile reset restores missing cover preferences as visible'
qsw_assert_contains "$SCOPES" '{ keys: ["playerMouseLeftAction", "playerMouseMiddleAction", "playerMouseRightAction", "playerPriority", "playerUpdateInterval"] }' 'cover preferences remain in the Player General dirty/save scope'

[[ "$(grep -Fc 'Test.runCase(' "$SUITE" || true)" -eq 4 ]] || { echo 'Player cover visibility QML suite must contain exactly four cases' >&2; exit 1; }
qsw_assert_contains "$SUITE" 'Test.finish("player-cover-visibility", 4)' 'QML suite accounts for all registered cases'
qsw_assert_delimiter_balance "$SUITE" 'Player cover visibility QML suite delimiters'
qsw_assert_delimiter_balance "$SECTION" 'Player Settings section delimiters'
qsw_assert_delimiter_balance "$PLAYER" 'Player component delimiters'
qsw_assert_delimiter_balance "$DASHBOARD" 'Dashboard component delimiters'
qsw_assert_delimiter_balance "$OSD" 'System OSD component delimiters'

registered="$(grep -Fxc 'run_test "$ROOT/tests/player/test_player_per_backend_cover_visibility.sh"' "$ROOT/CHECK.sh" || true)"
[[ "$registered" -eq 1 ]] || { echo 'Per-backend cover visibility test must be registered exactly once in CHECK.sh' >&2; exit 1; }

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit 1; }
    printf 'SKIP: Player cover visibility QML runtime unavailable: %s\n' "$binary"
fi
printf 'Per-backend Player cover visibility: Settings, profile persistence, Player/Dashboard/OSD fallback, and QML cases: OK\n'
