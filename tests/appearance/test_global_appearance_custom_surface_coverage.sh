#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

COLORS="$ROOT/components/settings/sections/SettingsColorsSection.qml"
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
MOPIDY="$ROOT/components/mopidy/MopidyPlaylistDialog.qml"

# Custom backgrounds override shared primitives, so they must preserve the
# global radius multiplier on all theme-editing and profile controls.
[[ "$(grep -Fc 'radius: Config.scaledCornerRadius(Config.frameRadius)' "$COLORS")" -eq 3 ]]
grep -Fq 'radius: Config.scaledCornerRadius(Config.frameRadius)' "$GENERAL"
! grep -Fq 'radius: Config.frameRadius' "$COLORS" "$GENERAL"

# Mopidy playlist dialog is a modal popup surface. Its border is governed by
# the popup category and configured frame width, just like other popup panels.
grep -Fq 'radius: Config.scaledCornerRadius(Config.frameRadius)' "$MOPIDY"
grep -Fq 'border.width: Config.popupBordersEnabled ? Config.frameBorderWidth : 0' "$MOPIDY"
! grep -Fq 'border.width: 1' "$MOPIDY"

printf 'Global appearance custom surfaces: theme/profile inputs and Mopidy dialog follow shared radius and popup-border controls: OK\n'
