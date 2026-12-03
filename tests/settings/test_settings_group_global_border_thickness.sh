#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GROUP="$ROOT/components/settings/primitives/SettingsGroup.qml"
INTERFACE="$ROOT/components/settings/sections/SettingsInterfaceSection.qml"

# Shared Settings fieldset frames inherit the global thickness, including zero.
grep -Fq 'property real borderWidth: Config.frameBorderWidth' "$GROUP"
grep -Fq '(Config.cardBordersEnabled || root.forceFrameBorder) ? root.borderWidth : 0' "$GROUP"

# The user-facing control explicitly supports zero through twenty pixels.
grep -Fq 'label: "Толщина рамки карточек (0 = выкл.)"' "$INTERFACE"
grep -Fq 'minimum: 0' "$INTERFACE"
grep -Fq 'maximum: 20' "$INTERFACE"
grep -Fq 'targetProperty: "frameBorderWidth"' "$INTERFACE"

# Explicit per-instance borderWidth remains available for deliberate exceptions.
grep -Fq 'property real borderWidth: Config.frameBorderWidth' "$GROUP"
printf 'Settings group global border thickness and zero-width contract: OK\\n'
