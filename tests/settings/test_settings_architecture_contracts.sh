#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
SEARCH="$ROOT/components/settings/SettingsSearchController.qml"
PROFILES="$ROOT/js/settings/SettingsProfiles.js"
GENERAL="$ROOT/components/settings/sections/SettingsGeneralSection.qml"
fail() { printf 'Settings architecture contracts: %s\n' "$1" >&2; exit 1; }
expect() { grep -Fq -- "$2" "$1" || fail "$3"; }

expect "$REGISTRY" 'var NAVIGATION_GROUPS' "stable settings navigation groups were moved"
expect "$REGISTRY" 'var TAB_DEFINITIONS' "stable settings page metadata was moved"
expect "$SEARCH" 'settingsSearchId' "explicit search IDs are no longer collected"
expect "$SEARCH" 'explicitId || targetKey || (activePageId + "/control-"' "search identity fallback changed unexpectedly"
expect "$PROFILES" 'var STORAGE_FORMAT = "profile-overrides-v1"' "profile storage format changed unexpectedly"
expect "$PROFILES" 'var SPARSE_FORMAT = "sparse-v1"' "sparse profile format changed unexpectedly"
expect "$GENERAL" 'currentPageId === "general" && host.currentPageSubTabIndex === 0' "General profile ownership changed"
expect "$GENERAL" 'currentPageId === "general" && host.currentPageSubTabIndex === 1' "General storage ownership changed"

printf 'Settings navigation, search identities and profile architecture contracts: OK\n'
