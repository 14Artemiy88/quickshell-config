#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"
APPLY="$ROOT/js/settings/SettingsApplyCore.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SCHEMA="$ROOT/js/settings/SettingsSchema.js"
PLAYER="$ROOT/components/Player.qml"
for pair in \
    "$CONFIG|property int playerTextOutlineWidth: SettingsDefaults.value(\"playerTextOutlineWidth\")|Config outline width" \
    "$DEFAULTS|playerTextOutlineWidth: 1|profile default" \
    "$PERSISTENCE|playerTextOutlineWidth: config.playerTextOutlineWidth|profile persistence" \
    "$APPLY|Math.max(0, Math.min(4, Math.round(playerTextOutlineWidth)))|bounded profile apply" \
    "$RESETS|playerTextOutlineWidth|player reset coverage" \
    "$SCHEMA|p.playerTextOutlineWidth = 1|legacy full-profile fallback" \
    "$SCHEMA|if (isSparse)|sparse profile inheritance"; do
    IFS='|' read -r file token label <<< "$pair"
    qsw_assert_contains "$file" "$token" "$label"
done
qsw_assert_count "$PLAYER" 'Primitives.OutlinedText {' 4 'all metadata lines and remaining-time text use the shared outline renderer'
qsw_assert_count "$PLAYER" 'outlineWidth: Config.playerTextOutlineWidth' 4 'outline thickness applies to every Player text line'
qsw_assert_not_contains "$PLAYER" 'style: Config.playerTextOutlineEnabled ? Text.Outline : Text.Normal' 'fixed-width Qt outline removed from metadata'
qsw_assert_contains "$ROOT/components/primitives/OutlinedText.qml" 'var sampleCount = 16' 'outline rendering uses a bounded number of lightweight glyph copies'
qsw_assert_contains "$ROOT/components/primitives/OutlinedText.qml" 'var radius = thickness - 1' 'outline thickness expands beyond the native one-pixel contour'
qsw_assert_contains "$ROOT/components/primitives/OutlinedText.qml" 'height: implicitHeight' 'outlined text without an explicit height retains its natural metrics'
echo 'Player metadata outline width: PASS'
