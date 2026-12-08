#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
EDITOR="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
SECTIONS="$ROOT/components/settings/sections"
roles=$(grep -RhoE 'fontFamilyProperty: "[A-Za-z][A-Za-z0-9_]*"' "$SECTIONS" --include='*.qml' | sed -E 's/.*"([^"]+)"/\1/' | sort -u)
count=$(printf '%s\n' "$roles" | awk 'NF { n++ } END { print n+0 }')
(( count >= 40 )) || { echo "expected broad text-style primitive coverage, found $count roles" >&2; exit 1; }
qsw_assert_contains "$EDITOR" 'outlineStyleId: root.fontFamilyProperty.trim()' 'role identity is inferred from the existing font property'
qsw_assert_contains "$EDITOR" 'height: root.headerHeight + root.rowHeight + (root.hasOutlineSettings ? 30 : 0) + outlineMorph.geometryHeight' 'outline controls contribute to the same primitive geometry'
qsw_assert_contains "$EDITOR" 'height: root.hasOutlineSettings ? 30 : 0' 'outline toggle is adjacent to the main five-field row'
qsw_assert_contains "$EDITOR" 'toGeometry: Qt.rect(0, 0, parent.width, root.outlineRowsTargetHeight)' 'outline details expand directly below the toggle'
if grep -RInE 'outline(Color|Width)Property:|outlineSettingsEnabled:' "$SECTIONS" --include='*.qml'; then
    echo 'consumer-specific outline wiring must not be needed' >&2
    exit 1
fi
qsw_assert_contains "$ROOT/js/settings/SettingsScopeRegistry.js" 'if (root === "textStyleOutlineSettings")' 'role map participates in module scope ownership'
qsw_assert_contains "$ROOT/js/settings/SettingsProfiles.js" 'if (root === "textStyleOutlineSettings")' 'role map participates in scoped profile Save'
echo "Text-style outline shared defaults: PASS ($count roles)"
