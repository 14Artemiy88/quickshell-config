#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
BAR="$ROOT/components/Bar.qml"
EDITOR="$ROOT/components/settings/sections/SettingsBarSection.qml"
TEXT_EDITOR="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SCOPE_REGISTRY="$ROOT/js/settings/SettingsScopeRegistry.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SETTINGS="$ROOT/Settings.qml"
for path in "$BAR" "$EDITOR" "$TEXT_EDITOR" "$SCOPES" "$SCOPE_REGISTRY" "$RESETS" "$SETTINGS"; do
    [[ -s "$path" ]] || { printf 'Missing Gmail text outline source: %s\n' "$path" >&2; exit 1; }
done
qsw_assert_contains "$EDITOR" 'fontFamilyProperty: "gmailCountFont"' 'Gmail count outline role is keyed to its existing font property'
qsw_assert_contains "$EDITOR" 'showOutlineSettings: true' 'Gmail text editor displays the outline checkbox and controls'
qsw_assert_contains "$TEXT_EDITOR" 'property bool showOutlineSettings: true' 'shared text-style editor retains outline controls by default'
qsw_assert_contains "$BAR" 'Primitives.StyledText {' 'Gmail count uses the shared outline-aware text renderer'
qsw_assert_contains "$BAR" 'styleId: "gmailCountFont"' 'Gmail count renderer uses the exact settings role'
qsw_assert_contains "$SCOPES" 'textStyleOutlineSettings: ["gmailCountFont"]' 'Gmail subtab dirty selector includes outline metadata'
qsw_assert_contains "$SCOPE_REGISTRY" 'if (key === "bar" || key === "barGmail") return role === "gmailCountFont"' 'Gmail page Save/Reset recognizes the outline role'
qsw_assert_contains "$RESETS" 'applyScopedTextStyleOutlineMap(owner, config, profile.textStyleOutlineSettings || ({})' 'Gmail page reset restores outline profile data'
qsw_assert_contains "$SETTINGS" 'SettingsResets.resetBarSettings(root, Config); root.markTextStyleReset()' 'Gmail page reset invalidates the outline renderer binding'
qsw_assert_delimiter_balance "$BAR" 'Bar QML delimiters with StyledText'
qsw_assert_delimiter_balance "$EDITOR" 'Bar settings QML delimiters with outline controls'
printf 'Gmail unread count shares the outline-aware text primitive and Bar profile Save/Reset: OK\n'
