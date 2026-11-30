#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PICKER="$ROOT/js/launcher/LauncherEmojiPicker.js"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
BUILTINS="$ROOT/js/launcher/LauncherBuiltinActions.js"
SETTINGS="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
NAV="$ROOT/components/settings/SettingsNavigationController.qml"

node - "$BUILTINS" <<'JS'
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
const source = fs.readFileSync(process.argv[2], 'utf8').replace(/^\.pragma library\s*/, '');
const api = vm.runInThisContext(source + '\n({ toolActions, knownIds, normalizeDisabledIds, isEnabled })');
assert(api.toolActions.some(x => x.id === 'tool.emoji'), 'emoji remains an independently configurable tool');
assert(api.toolActions.some(x => x.id === 'tool.unicode'), 'Unicode gets its own configurable tool');
assert.strictEqual(api.isEnabled(['tool.unicode'], 'tool.emoji'), true);
assert.strictEqual(api.isEnabled(['tool.emoji'], 'tool.unicode'), true);
assert(api.normalizeDisabledIds(['tool.emoji', 'tool.unicode']).includes('tool.unicode'));
console.log('Independent >emoji and >u built-in action toggles: OK');
JS

python3 - "$PICKER" "$LAUNCHER" "$SETTINGS" "$NAV" <<'PY'
from pathlib import Path
import sys
picker, launcher, settings, nav = [Path(x).read_text() for x in sys.argv[1:]]
assert 'function parseQuery(value)' in picker and 'function parseUnicodeQuery(value)' in picker
assert 'function buildResults(query' in picker and 'function buildUnicodeResults(query' in picker
assert 'kind: isUnicodeCatalog ? "unicodeSymbol" : "emoji"' in picker
assert 'function findCatalogEntry(value)' in picker and 'var ALL_EMOJI_ENTRIES' not in picker
assert 'LauncherEmojiPicker.parseQuery(normalizedQuery)' in launcher
assert 'LauncherEmojiPicker.parseUnicodeQuery(normalizedQuery)' in launcher
assert 'LauncherEmojiPicker.buildResults(' in launcher and 'LauncherEmojiPicker.buildUnicodeResults(' in launcher
assert 'searchField.text = ">emoji"' in launcher and 'searchField.text = ">u"' in launcher
assert 'root.builtinActionEnabled("tool.emoji")' in launcher and 'root.builtinActionEnabled("tool.unicode")' in launcher
assert 'kind === "emoji" || appDelegate.itemData.kind === "unicodeSymbol"' in launcher
assert 'result.kind === "unicodeSymbol"' in launcher
assert 'tool.unicode' in settings and 'tool.unicode' in nav
assert 'launcherDisabledBuiltinActions' in settings and 'launcherDisabledBuiltinActions' in nav
print('Launcher prefix routing, distinct result kinds, shared storage hooks and Settings visibility: OK')
PY
