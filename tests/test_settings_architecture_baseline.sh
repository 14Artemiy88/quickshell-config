#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fail() { printf 'Settings architecture baseline: %s\n' "$1" >&2; exit 1; }

section_count="$(find "$ROOT/components/settings/sections" -maxdepth 1 -type f -name '*.qml' | wc -l | tr -d ' ')"
primitive_count="$(find "$ROOT/components/settings/primitives" -maxdepth 1 -type f -name '*.qml' | wc -l | tr -d ' ')"
qml_count="$(find "$ROOT/components/settings" -type f -name '*.qml' | wc -l | tr -d ' ')"
[[ "$section_count" == 22 ]] || fail "expected 22 Settings sections, found $section_count"
[[ "$primitive_count" == 22 ]] || fail "expected 22 Settings primitives, found $primitive_count"
[[ "$qml_count" == 58 ]] || fail "expected 58 Settings QML files, found $qml_count"

node - "$ROOT/js/settings/SettingsPageRegistry.js" <<'NODE'
const fs = require('fs');
const source = fs.readFileSync(process.argv[2], 'utf8');
for (const [name, expected] of [['NAVIGATION_GROUPS', 6], ['TAB_DEFINITIONS', 26]]) {
  const start = source.indexOf(`var ${name} = [`);
  const end = start < 0 ? -1 : source.indexOf('\n]', start);
  if (start < 0 || end < 0) throw new Error(`${name} declaration not found`);
  const count = (source.slice(start, end).match(/\{ id: "[^"]+"/g) || []).length;
  if (count !== expected) throw new Error(`${name}: expected ${expected}, found ${count}`);
}
NODE

[[ ! -e "$ROOT/docs" ]] || fail "development-only docs directory must not be shipped"
printf 'Settings baseline: %s QML files, %s sections, %s primitives, 6 groups and 26 page IDs: OK\n' \
  "$qml_count" "$section_count" "$primitive_count"
