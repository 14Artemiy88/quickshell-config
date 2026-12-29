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
APPLY_CORE="$ROOT/js/settings/SettingsApplyCore.js"
DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
NAV="$ROOT/components/settings/SettingsNavigationController.qml"
PAGE_CONTENT="$ROOT/components/settings/SettingsPageContent.qml"
for path in "$BAR" "$REGISTRY" "$SCOPES" "$SCOPE_REGISTRY" "$RESETS" "$SETTINGS" "$APPLY_CORE" "$DEFAULTS" "$PROFILES" "$NAV" "$PAGE_CONTENT"; do
    [[ -s "$path" ]] || { printf 'Missing Bar settings source: %s\n' "$path" >&2; exit 1; }
done

for route in \
    'bar: 0' 'barApplications: 1' 'barKeyboard: 2' 'barUpdates: 3' \
    'barGmail: 4' 'barTray: 5' 'barWidgets: 6'; do
    qsw_assert_contains "$BAR" "$route" "Bar child page has a dedicated section route: $route"
done
for page in bar barApplications barKeyboard barUpdates barGmail barTray barWidgets; do
    qsw_assert_contains "$REGISTRY" "id: \"$page\"" "Bar navigation registers the $page page"
done
qsw_assert_contains "$REGISTRY" '{ id: "bar", saveScope: "barGeneral", subTabs: [] }' 'Bar general page has its own profile save scope'
qsw_assert_contains "$REGISTRY" '{ id: "bar", label: "Bar", symbol: "▤"' 'Bar is a dedicated navigation folder'
for page in barApplications barKeyboard barUpdates barGmail barTray barWidgets; do
    qsw_assert_contains "$REGISTRY" "{ id: \"$page\", defaultLabel:" "Bar folder registers the $page child page"
    qsw_assert_contains "$REGISTRY" "{ id: \"$page\", saveScope: \"$page\", subTabs: [] }" "$page has its own Save/Reset scope without nested subtabs"
done
qsw_assert_contains "$APPLY_CORE" 'bar: ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"]' 'defensive navigation fallback includes all Bar pages'
qsw_assert_contains "$DEFAULTS" 'bar: ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"]' 'fresh profiles include all Bar pages in the Bar folder'
qsw_assert_contains "$PROFILES" 'bar: ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"]' 'profile migration fallback retains all Bar pages'
qsw_assert_contains "$NAV" 'case "barWidgets": settings.resetBarSettingsPage("barWidgets"); break' 'Custom Widgets Reset affects only its own profile scope'
qsw_assert_contains "$PAGE_CONTENT" 'barWidgets"].indexOf(root.host.currentPageId)' 'the shared Bar renderer exposes a search root for each active child page'

for selector in     'barSettings: ["orientation", "widgetOrder"]'     'barSettings: ["showApplications", "showMinimized", "currentDesktopOnly", "groupApplications", "applicationIconSize", "showWindowCount", "showActiveIndicator"]'     'barSettings: ["showKeyboardLayout", "keyboardIcons", "keyboardIconFonts", "keyboardIconSize", "keyboardIconColor", "keyboardIconX", "keyboardIconY"]'     'barSettings: ["showUpdates", "updatesIcon", "updatesIconEnabled", "updatesIconSize", "updatesIconColor", "updatesIconX", "updatesIconY"]'     'barSettings: ["showGmail", "gmailIcon", "gmailIconEnabled", "gmailIconSize", "gmailIconColor", "gmailIconX", "gmailIconY", "gmailCountFont", "gmailCountFontSize", "gmailCountTextColor", "gmailCountTextX", "gmailCountTextY"]' \
    'barSettings: ["showSystemTray", "systemTrayMenuFont", "systemTrayMenuFontSize", "systemTrayMenuHorizontalPadding", "systemTrayMenuVerticalPadding", "systemTrayMenuOffset"]'; do
    qsw_assert_contains "$SCOPES" "$selector" 'Bar page dirty selector owns exactly its settings category'
done
qsw_assert_contains "$SCOPES" 'textStyleOutlineSettings: ["gmailCountFont"]' 'Gmail subtab includes the count outline role'
qsw_assert_contains "$BAR" 'showOutlineSettings: true' 'Gmail unread count exposes outline controls in the text primitive editor'
qsw_assert_contains "$BAR" 'textStyleOutlineSettings: ["gmailCountFont"]' 'Gmail text frame tracks outline changes independently'
qsw_assert_contains "$SCOPE_REGISTRY" 'if (key === "bar" || key === "barGmail") return role === "gmailCountFont"' 'Gmail page profile scope owns only the Gmail count text outline'
qsw_assert_contains "$SCOPE_REGISTRY" 'barGeneral: ["orientation", "widgetOrder"]' 'General Save/Reset owns only orientation and widget order'
qsw_assert_contains "$SCOPE_REGISTRY" 'barWidgets: ["showCustomWidgets", "customWidgets"]' 'Custom Widgets Save/Reset owns only script definitions'
qsw_assert_contains "$SCOPE_REGISTRY" 'return root === "barSettings" && (path.length === 1 || barPageKeys[scope].indexOf(child) >= 0)' 'Bar child pages use exact nested setting ownership'
qsw_assert_contains "$SCOPE_REGISTRY" 'if (scope === "bar") return root === "barSettings"' 'legacy whole-Bar scope remains compatible'
qsw_assert_contains "$RESETS" 'function resetBarSettingsPage(owner, config, pageScope)' 'Bar exposes page-scoped reset entry point'
qsw_assert_contains "$RESETS" 'resetScopeAllows(owner, ["barSettings", key])' 'Bar page Reset restores only owned nested settings'
qsw_assert_contains "$SETTINGS" 'function resetBarSettingsPage(pageScope)' 'Settings facade exposes page-scoped Bar Reset'

qsw_assert_contains "$RESETS" 'applyScopedTextStyleOutlineMap(owner, config, profile.textStyleOutlineSettings || ({})' 'Bar Reset restores the Gmail count outline without clearing other text outline roles'
qsw_assert_contains "$SETTINGS" 'SettingsResets.resetBarSettings(root, Config); root.markTextStyleReset()' 'Bar Reset refreshes the shared text style editor after restoring its outline'
gmail_style_block="$(sed -n '/heading: "Оформление числа непрочитанных"/,/heading: "Системный лоток"/p' "$BAR")"
if grep -Fq 'showOutlineSettings: false' <<<"$gmail_style_block"; then
    printf 'FAIL: Gmail unread-count text style must keep outline settings enabled\n' >&2
    exit 1
fi
qsw_assert_delimiter_balance "$BAR" 'Bar settings section QML delimiters'
qsw_assert_delimiter_balance "$SCOPES" 'Bar page scope helper delimiters'
qsw_assert_delimiter_balance "$SCOPE_REGISTRY" 'Bar page profile ownership delimiters'
qsw_assert_delimiter_balance "$RESETS" 'Bar reset helper delimiters'
qsw_assert_delimiter_balance "$NAV" 'Bar page reset routing delimiters'
qsw_assert_delimiter_balance "$PAGE_CONTENT" 'Bar search root routing delimiters'
qsw_assert_delimiter_balance "$REGISTRY" 'Bar folder page registry delimiters'

printf 'Bar navigation pages, isolated dirty scopes and Gmail count outline persistence: OK\n'
