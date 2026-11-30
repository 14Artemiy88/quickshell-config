#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PICKER="$ROOT/js/launcher/LauncherEmojiPicker.js"
UNICODE="$ROOT/js/launcher/LauncherUnicodeSymbols.js"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
BUILTINS="$ROOT/js/launcher/LauncherBuiltinActions.js"
SETTINGS="$ROOT/components/settings/sections/SettingsLauncherSection.qml"
NAV="$ROOT/components/settings/SettingsNavigationController.qml"

node - "$PICKER" "$UNICODE" <<'JS'
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
const unicodeSource = fs.readFileSync(process.argv[3], 'utf8').replace(/^\.pragma library\s*/, '');
global.UnicodeSymbols = vm.runInThisContext(unicodeSource + '\n({ UNICODE_SYMBOL_ENTRIES, parseCodepointQuery, findByCodepoint })');
const pickerSource = fs.readFileSync(process.argv[2], 'utf8')
  .replace(/^\.pragma library\s*/, '')
  .replace(/^\.import .*\n/m, '');
const api = vm.runInThisContext(pickerSource + '\n({ EMOJI_ENTRIES, parseQuery, parseUnicodeQuery, buildResults, buildUnicodeResults, emptyData, toggleFavorite, recordUsage, serializeData, parseData })');
const score = (text, query) => String(text).toLowerCase().includes(String(query).toLowerCase()) ? 100 : -1;
const data = api.emptyData();
const emoji = api.buildResults('', score, 400, data, 'all');
const symbols = api.buildUnicodeResults('', score, 400, data, 'all');
assert.strictEqual(api.EMOJI_ENTRIES.length, 153);
assert.strictEqual(UnicodeSymbols.UNICODE_SYMBOL_ENTRIES.length, 193);
assert(emoji.length === 153 && emoji.every(x => x.kind === 'emoji' && !x.isUnicodeSymbol));
assert(symbols.length === 193 && symbols.every(x => x.kind === 'unicodeSymbol' && x.isUnicodeSymbol));
assert(api.parseQuery('emoji').active && !api.parseQuery('u').active);
assert(api.parseUnicodeQuery('u').active && !api.parseUnicodeQuery('emoji').active);
assert.strictEqual(api.buildResults('U+2014', score, 400, data, 'all').length, 0);
assert.strictEqual(api.buildUnicodeResults('U+2014', score, 400, data, 'all')[0].character, '—');
assert.strictEqual(api.buildResults('em dash', score, 400, data, 'all').length, 0);
assert(api.buildUnicodeResults('em dash', score, 400, data, 'all').some(x => x.character === '—'));
let saved = api.toggleFavorite(data, '😀');
saved = api.toggleFavorite(saved, '—');
saved = api.recordUsage(saved, '😃', 1000);
saved = api.recordUsage(saved, '→', 2000);
const loaded = api.parseData(api.serializeData(saved));
assert.strictEqual(loaded.version, 1);
assert.deepStrictEqual(loaded.favorites, ['😀', '—']);
assert.deepStrictEqual(api.buildResults('', score, 400, loaded, 'favorites').map(x => x.character), ['😀']);
assert.deepStrictEqual(api.buildUnicodeResults('', score, 400, loaded, 'favorites').map(x => x.character), ['—']);
assert.deepStrictEqual(api.buildResults('', score, 400, loaded, 'recent').map(x => x.character), ['😃']);
assert.deepStrictEqual(api.buildUnicodeResults('', score, 400, loaded, 'recent').map(x => x.character), ['→']);
console.log('v1660 closure: separate catalogs/prefixes/results; shared schema-v1 preferences remain isolated by picker: OK');
JS

python3 - "$LAUNCHER" "$UNICODE" "$BUILTINS" "$SETTINGS" "$NAV" "$ROOT/README.md" "$ROOT/README.en.md" <<'PY'
from pathlib import Path
import re, sys
launcher, unicode_module, builtins, settings, nav, readme_ru, readme_en = [Path(x).read_text() for x in sys.argv[1:]]
assert 'LauncherEmojiPicker.parseQuery(normalizedQuery)' in launcher
assert 'LauncherEmojiPicker.parseUnicodeQuery(normalizedQuery)' in launcher
assert 'LauncherEmojiPicker.buildResults(' in launcher
assert 'LauncherEmojiPicker.buildUnicodeResults(' in launcher
assert 'kind: isUnicodeCatalog ? "unicodeSymbol" : "emoji"' in Path(sys.argv[1]).parents[2].joinpath('js/launcher/LauncherEmojiPicker.js').read_text()
assert 'ALL_EMOJI_ENTRIES' not in Path(sys.argv[1]).parents[2].joinpath('js/launcher/LauncherEmojiPicker.js').read_text()
assert 'root.copyLauncherEmoji(result.character || result.emoji)' in launcher
assert 'root.copyLauncherEmoji(result.character || result.symbol)' in launcher
assert launcher.count('id: emojiPickerReadProcess') == 1
assert launcher.count('id: emojiPickerWriteProcess') == 1
assert launcher.count('id: emojiCopyProcess') == 1
assert 'quickshell-launcher-emoji-data.json' in launcher
assert 'unicodeFavorites' not in launcher and 'unicodeUsage' not in launcher
assert 'tool.emoji' in builtins and 'tool.unicode' in builtins
for source in (launcher, settings, nav):
    assert 'tool.emoji' in source and 'tool.unicode' in source
assert 'launcherDisabledBuiltinActions' in settings and 'launcherDisabledBuiltinActions' in nav
assert not re.search(r'\b(?:Process|Timer)\s*\{', unicode_module)
assert not re.search(r'\b(?:fetch|XMLHttpRequest|WebSocket)\s*\(', unicode_module)
processes = len(re.findall(r'\bProcess\s*\{', launcher))
timers = len(re.findall(r'\bTimer\s*\{', launcher))
assert (processes, timers) == (23, 7), (processes, timers)
assert '>emoji' in readme_ru and '>u' in readme_ru
assert '>emoji' in readme_en and '>u' in readme_en and 'U+codepoint' in readme_en
print(f'v1660 closure: common clipboard/preferences, independent Settings actions, offline catalog, {processes} Process / {timers} Timer: OK')
PY
