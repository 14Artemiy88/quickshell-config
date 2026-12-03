#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
fail() { printf 'Settings architecture baseline: %s\n' "$1" >&2; exit 1; }

section_count="$(find "$ROOT/components/settings/sections" -maxdepth 1 -type f -name '*.qml' | wc -l | tr -d ' ')"
primitive_count="$(find "$ROOT/components/settings/primitives" -maxdepth 1 -type f -name '*.qml' | wc -l | tr -d ' ')"
qml_count="$(find "$ROOT/components/settings" -type f -name '*.qml' | wc -l | tr -d ' ')"
[[ "$section_count" == 24 ]] || fail "expected 24 Settings sections, found $section_count"
[[ "$primitive_count" == 22 ]] || fail "expected 22 Settings primitives, found $primitive_count"
[[ "$qml_count" == 60 ]] || fail "expected 60 Settings QML files, found $qml_count"
REGISTRY="$ROOT/js/settings/SettingsPageRegistry.js"
qsw_assert_section_count "$REGISTRY" 'var NAVIGATION_GROUPS = [' $'\n]' '{ id:' 6 'navigation group count'
qsw_assert_section_count "$REGISTRY" 'var TAB_DEFINITIONS = [' $'\n]' '{ id:' 27 'settings page ID count'
[[ ! -e "$ROOT/docs" ]] || fail 'development-only docs directory must not be shipped'
printf 'Settings baseline: %s QML files, %s sections, %s primitives, 6 groups and 27 page IDs: OK\n' \
  "$qml_count" "$section_count" "$primitive_count"
