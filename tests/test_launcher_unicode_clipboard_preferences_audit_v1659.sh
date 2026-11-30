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
const api = vm.runInThisContext(pickerSource + '\n({ EMOJI_ENTRIES, buildResults, buildUnicodeResults, emptyData, normalizeData, parseData, serializeData, toggleFavorite, recordUsage, parseQuery, parseUnicodeQuery, findCatalogEntry })');
const score = (text, query) => {
  text = String(text).toLowerCase(); query = String(query).toLowerCase();
  if (!query) return 0;
  if (text === query) return 10000;
  if (text.startsWith(query)) return 9000 - text.length;
  if (text.includes(query)) return 8000 - text.indexOf(query);
  let pos = 0, value = 0;
  for (const ch of query) { const at = text.indexOf(ch, pos); if (at < 0) return -1; value += 100 - at; pos = at + 1; }
  return value;
};

assert.strictEqual(api.EMOJI_ENTRIES.length, 153);
assert.strictEqual(UnicodeSymbols.UNICODE_SYMBOL_ENTRIES.length, 193);
assert(api.parseQuery('emoji smile').active && !api.parseUnicodeQuery('emoji smile').active);
assert(api.parseUnicodeQuery('u U+2014').active && !api.parseQuery('u U+2014').active);
const emoji = api.buildResults('', score, 300, api.emptyData(), 'all');
const unicode = api.buildUnicodeResults('', score, 300, api.emptyData(), 'all');
assert(emoji.length === 153 && emoji.every(x => x.kind === 'emoji'));
assert(unicode.length === 193 && unicode.every(x => x.kind === 'unicodeSymbol'));
assert.strictEqual(api.buildResults('U+2014', score, 300, api.emptyData(), 'all').length, 0);
assert.strictEqual(api.buildUnicodeResults('U+2014', score, 300, api.emptyData(), 'all')[0].character, '—');

let data = api.emptyData();
data = api.toggleFavorite(data, '😀');
data = api.toggleFavorite(data, '—');
data = api.recordUsage(data, '😃', 1000);
data = api.recordUsage(data, '→', 2000);
const roundTrip = api.parseData(api.serializeData(data));
assert.strictEqual(roundTrip.version, 1);
assert.deepStrictEqual(roundTrip.favorites, ['😀', '—']);
assert.deepStrictEqual(roundTrip.usage.map(x => x.emoji), ['→', '😃']);
assert.deepStrictEqual(api.buildResults('', score, 300, roundTrip, 'favorites').map(x => x.character), ['😀']);
assert.deepStrictEqual(api.buildUnicodeResults('', score, 300, roundTrip, 'favorites').map(x => x.character), ['—']);
assert.deepStrictEqual(api.buildResults('', score, 300, roundTrip, 'recent').map(x => x.character), ['😃']);
assert.deepStrictEqual(api.buildUnicodeResults('', score, 300, roundTrip, 'recent').map(x => x.character), ['→']);
const polluted = api.parseData(JSON.stringify({version:1, favorites:['😀','—','not-a-symbol'], usage:[
  {emoji:'😃',count:1,lastUsed:1},{emoji:'→',count:1,lastUsed:2},{emoji:'🛑not-catalog',count:9,lastUsed:99}
]}));
assert(!polluted.favorites.includes('not-a-symbol'));
assert(!polluted.usage.some(x => x.emoji === '🛑not-catalog'));
assert.strictEqual(api.toggleFavorite(roundTrip, 'not-a-symbol').favorites.length, 2);
assert.strictEqual(api.recordUsage(roundTrip, 'not-a-symbol', 3000).usage.length, 2);
console.log('v1659 data contract: separate catalogs, shared schema-v1 persistence, per-picker favorites/recents: OK');
JS

python3 - "$LAUNCHER" "$BUILTINS" "$SETTINGS" "$NAV" "$ROOT/README.md" "$ROOT/README.en.md" "$UNICODE" <<'PY'
from pathlib import Path
import re, sys
launcher, builtins, settings, nav, readme_ru, readme_en = [Path(x).read_text() for x in sys.argv[1:7]]
unicode_module = Path(sys.argv[7]).read_text()
assert 'root.copyLauncherEmoji(result.character || result.emoji)' in launcher
assert 'root.copyLauncherEmoji(result.character || result.symbol)' in launcher
assert launcher.count('id: emojiPickerReadProcess') == 1
assert launcher.count('id: emojiPickerWriteProcess') == 1
assert launcher.count('id: emojiCopyProcess') == 1
assert 'root.rememberLauncherEmojiUsage(root.emojiCopyPending)' in launcher
copy_process = launcher[launcher.index('id: emojiCopyProcess'):launcher.index('property string calculatorCopyPending')]
assert 'if (exitCode === 0)' in copy_process and 'rememberLauncherEmojiUsage' in copy_process
assert 'wl-copy' in copy_process and 'launcher-emoji-copy' in copy_process
assert 'root.emojiPickerFile: ' not in launcher
assert 'quickshell-launcher-emoji-data.json' in launcher
assert 'LauncherEmojiPicker.serializeData(root.emojiPickerData)' in launcher
for action in ('tool.emoji', 'tool.unicode'):
    assert action in builtins and action in launcher and action in settings and action in nav
assert 'launcherDisabledBuiltinActions' in settings and 'launcherDisabledBuiltinActions' in nav
assert '>emoji' in readme_ru and '>u' in readme_ru and '>emoji' in readme_en and '>u' in readme_en
assert 'Unicode' in readme_en and 'U+codepoint' in readme_en
processes = len(re.findall(r'\bProcess\s*\{', launcher))
timers = len(re.findall(r'\bTimer\s*\{', launcher))
assert (processes, timers) == (23, 7), (processes, timers)
assert not re.search(r'\b(?:Process|Timer)\s*\{', unicode_module)
print(f'v1659 integration contract: one read/write/copy process, wl-copy success-only usage, {processes} Process / {timers} Timer, independent toggles/docs: OK')
PY
