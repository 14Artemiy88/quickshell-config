#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
BAR="$ROOT/components/settings/sections/SettingsBarSection.qml"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
SCOPES="$ROOT/js/settings/SettingsSubTabScopes.js"
SCOPE_REGISTRY="$ROOT/js/settings/SettingsScopeRegistry.js"
RESETS="$ROOT/js/settings/SettingsResets.js"
SETTINGS="$ROOT/Settings.qml"
for path in "$BAR" "$REGISTRY" "$SCOPES" "$SCOPE_REGISTRY" "$RESETS" "$SETTINGS"; do
    [[ -s "$path" ]] || { printf 'Missing Bar settings source: %s\n' "$path" >&2; exit 1; }
done

qsw_assert_contains "$REGISTRY" '{ id: "bar", saveScope: "bar", subTabs: ["Общие", "Приложения", "Раскладка", "Обновления", "Gmail", "Лоток"] }' 'Bar page exposes six focused subtabs while keeping page-level Save/Reset'
for pair in     '"Общие"|currentPageSubTabIndex === 0'     '"Приложения"|currentPageSubTabIndex === 1'     '"Раскладка"|currentPageSubTabIndex === 2'     '"Обновления"|currentPageSubTabIndex === 3'     '"Gmail"|currentPageSubTabIndex === 4' \
    '"Лоток"|currentPageSubTabIndex === 5'; do
    label="${pair%%|*}"; route="${pair#*|}"
    qsw_assert_contains "$BAR" "$route" "Bar exposes the $label subtab's visibility route"
done

for selector in     'barSettings: ["orientation", "widgetOrder"]'     'barSettings: ["showApplications", "showMinimized", "currentDesktopOnly", "groupApplications", "showWindowCount", "showActiveIndicator"]'     'barSettings: ["showKeyboardLayout", "keyboardIcons", "keyboardIconFonts", "keyboardIconSize", "keyboardIconColor", "keyboardIconX", "keyboardIconY"]'     'barSettings: ["showUpdates", "updatesIcon", "updatesIconEnabled", "updatesIconSize", "updatesIconColor", "updatesIconX", "updatesIconY"]'     'barSettings: ["showGmail", "gmailIcon", "gmailIconEnabled", "gmailIconSize", "gmailIconColor", "gmailIconX", "gmailIconY", "gmailCountFont", "gmailCountFontSize", "gmailCountTextColor", "gmailCountTextX", "gmailCountTextY"]' \
    'barSettings: ["showSystemTray", "systemTrayMenuFont", "systemTrayMenuFontSize", "systemTrayMenuHorizontalPadding", "systemTrayMenuVerticalPadding", "systemTrayMenuOffset"]'; do
    qsw_assert_contains "$SCOPES" "$selector" 'Bar subtab dirty selector owns exactly its settings category'
done
qsw_assert_contains "$SCOPES" 'textStyleOutlineSettings: ["gmailCountFont"]' 'Gmail subtab includes the count outline role'
qsw_assert_contains "$BAR" 'showOutlineSettings: true' 'Gmail unread count exposes outline controls in the text primitive editor'
qsw_assert_contains "$BAR" 'textStyleOutlineSettings: ["gmailCountFont"]' 'Gmail text frame tracks outline changes independently'
qsw_assert_contains "$SCOPE_REGISTRY" 'if (key === "bar") return role === "gmailCountFont"' 'Bar page profile scope owns only the Gmail count text outline'
qsw_assert_contains "$SCOPE_REGISTRY" 'if (scope === "bar") return root === "barSettings"' 'Bar page Save still owns its nested Bar settings'
qsw_assert_contains "$RESETS" 'applyScopedTextStyleOutlineMap(owner, config, profile.textStyleOutlineSettings || ({})' 'Bar Reset restores the Gmail count outline without clearing other text outline roles'
qsw_assert_contains "$SETTINGS" 'SettingsResets.resetBarSettings(root, Config); root.markTextStyleReset()' 'Bar Reset refreshes the shared text style editor after restoring its outline'
gmail_style_block="$(sed -n '/heading: "Оформление числа непрочитанных"/,/heading: "Системный лоток"/p' "$BAR")"
if grep -Fq 'showOutlineSettings: false' <<<"$gmail_style_block"; then
    printf 'FAIL: Gmail unread-count text style must keep outline settings enabled\n' >&2
    exit 1
fi
qsw_assert_delimiter_balance "$BAR" 'Bar settings section QML delimiters'
qsw_assert_delimiter_balance "$SCOPES" 'Bar subtab scope helper delimiters'
qsw_assert_delimiter_balance "$RESETS" 'Bar reset helper delimiters'

printf 'Bar settings subtabs, isolated dirty scopes and Gmail count outline persistence: OK\n'
