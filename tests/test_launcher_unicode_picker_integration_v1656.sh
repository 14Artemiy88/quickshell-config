#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
UNICODE_MODULE="$ROOT/js/launcher/LauncherUnicodeSymbols.js"
EMOJI_MODULE="$ROOT/js/launcher/LauncherEmojiPicker.js"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
BUILTINS="$ROOT/js/launcher/LauncherBuiltinActions.js"

node - "$UNICODE_MODULE" "$EMOJI_MODULE" <<'JS'
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
const unicodeSource = fs.readFileSync(process.argv[2], 'utf8').replace(/^\.pragma library\s*/, '');
global.UnicodeSymbols = vm.runInThisContext(unicodeSource + '\n({ UNICODE_SYMBOL_ENTRIES, parseCodepointQuery, findByCodepoint })');
const emojiSource = fs.readFileSync(process.argv[3], 'utf8')
  .replace(/^\.pragma library\s*/, '')
  .replace(/^\.import .*\n/m, '');
const api = vm.runInThisContext(emojiSource + '\n({ EMOJI_ENTRIES, buildResults, buildUnicodeResults, emptyData, normalizeData, parseData, serializeData, toggleFavorite, recordUsage, parseQuery, parseUnicodeQuery, emptyStateMessage, MAX_RECENT_EMOJIS })');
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

assert.strictEqual(api.EMOJI_ENTRIES.length, 153, 'the original emoji catalog is unchanged');
assert.strictEqual(UnicodeSymbols.UNICODE_SYMBOL_ENTRIES.length, 193, 'the curated Unicode catalog is unchanged');
assert.strictEqual(api.parseQuery('emoji').active, true, '>emoji opens the emoji picker');
assert.strictEqual(api.parseQuery('u U+2014').active, false, '>emoji never intercepts >u');
assert.strictEqual(api.parseUnicodeQuery('u').active, true, 'bare >u opens the Unicode picker');
assert.deepStrictEqual(api.parseUnicodeQuery('u U+2014'), { active: true, query: 'U+2014', scope: 'all' });
assert.strictEqual(api.parseUnicodeQuery('emoji smile').active, false, '>u never intercepts >emoji');
assert.strictEqual(api.parseQuery('emojiCustom').active, false, 'emoji prefix requires a token boundary');
assert.strictEqual(api.parseUnicodeQuery('unicode right arrow').query, 'right arrow', 'Unicode alias is accepted');

const emojis = api.buildResults('', score, 400);
const symbols = api.buildUnicodeResults('', score, 400);
assert.strictEqual(emojis.length, 153, 'bare >emoji lists only emoji');
assert.strictEqual(symbols.length, 193, 'bare >u lists only Unicode symbols');
assert(emojis.every(x => x.kind === 'emoji' && x.emoji && !x.symbol && !x.isUnicodeSymbol), 'emoji results have an emoji-only result kind');
assert(symbols.every(x => x.kind === 'unicodeSymbol' && x.symbol && !x.emoji && x.isUnicodeSymbol), 'Unicode results have a separate result kind');
assert(!emojis.some(x => x.character === '—' || x.character === 'α'), 'Unicode symbols never leak into >emoji');
assert(!symbols.some(x => x.character === '😀' || x.character === '❤️'), 'emoji never leak into >u');
assert(emojis.some(x => x.character === '😀'), 'emoji search keeps the original catalog');
assert(symbols.some(x => x.character === '—' && x.codePoint === 'U+2014'), 'Unicode catalog contains em dash');

assert(api.buildResults('smile', score, 200).some(x => x.character === '😀'), 'English emoji search still works');
assert(api.buildResults('кошка', score, 200).some(x => x.character === '🐱'), 'Russian emoji search still works');
assert.strictEqual(api.buildResults('em dash', score, 200).length, 0, 'emoji search does not return Unicode names');
assert(api.buildUnicodeResults('em dash', score, 200).some(x => x.character === '—'), 'Unicode names are searchable');
assert(api.buildUnicodeResults('тире длинное', score, 200).some(x => x.character === '—'), 'Unicode Russian aliases are searchable');
assert(api.buildUnicodeResults('right arrow', score, 200).some(x => x.character === '→'), 'Unicode arrows are searchable');
assert(api.buildUnicodeResults('альфа', score, 200).some(x => x.character === 'α'), 'Unicode Greek aliases are searchable');
for (const query of ['U+2014', 'u+2014', 'U+02014']) {
  const matches = api.buildUnicodeResults(query, score, 400);
  assert.strictEqual(matches.length, 1, `${query} resolves to one Unicode symbol`);
  assert.strictEqual(matches[0].character, '—');
}
for (const query of ['U+', 'U+XYZ', 'U+110000', 'U+D800', 'U+FDD0', 'U+200B', 'U+0041', 'U+1F600'])
  assert.strictEqual(api.buildUnicodeResults(query, score, 400).length, 0, `${query} is invalid or outside the curated Unicode catalog`);

let data = api.emptyData();
data = api.toggleFavorite(data, '—');
data = api.toggleFavorite(data, '😀');
data = api.recordUsage(data, '→', 100);
data = api.recordUsage(data, '🚀', 150);
data = api.recordUsage(data, 'α', 200);
data = api.recordUsage(data, '🐱', 250);
assert.strictEqual(data.version, 1, 'shared storage stays on schema version 1');
const roundTrip = api.parseData(api.serializeData(data));
assert.deepStrictEqual(roundTrip, data, 'emoji and Unicode favorites/usage survive the existing storage format');
const emojiFavorites = api.buildResults('', score, 400, roundTrip, 'favorites');
const unicodeFavorites = api.buildUnicodeResults('', score, 400, roundTrip, 'favorites');
assert.deepStrictEqual(emojiFavorites.map(x => x.character), ['😀'], 'emoji favorites show only emoji');
assert.deepStrictEqual(unicodeFavorites.map(x => x.character), ['—'], 'Unicode favorites show only Unicode');
const emojiRecents = api.buildResults('', score, 400, roundTrip, 'recent');
const unicodeRecents = api.buildUnicodeResults('', score, 400, roundTrip, 'recent');
assert.deepStrictEqual(emojiRecents.map(x => x.character), ['🐱', '🚀'], 'emoji recents are isolated and newest-first');
assert.deepStrictEqual(unicodeRecents.map(x => x.character), ['α', '→'], 'Unicode recents are isolated and newest-first');
assert(api.emptyStateMessage('all', 'emoji').includes('Эмодзи не найдены'), 'emoji empty state is distinct');
assert(api.emptyStateMessage('all', 'unicode').includes('U+codepoint'), 'Unicode empty state explains codepoint lookup');
console.log('Split picker model: 153 emoji / 193 Unicode, independent prefixes/results/favorites/recents and shared schema v1: OK');
JS

python3 - "$LAUNCHER" "$BUILTINS" <<'PY'
from pathlib import Path
import sys
launcher = Path(sys.argv[1]).read_text()
builtins = Path(sys.argv[2]).read_text()
assert 'LauncherEmojiPicker.parseQuery(normalizedQuery)' in launcher
assert 'LauncherEmojiPicker.parseUnicodeQuery(normalizedQuery)' in launcher
assert 'LauncherEmojiPicker.buildResults(' in launcher and 'LauncherEmojiPicker.buildUnicodeResults(' in launcher
assert 'builtinActionEnabled("tool.emoji")' in launcher and 'builtinActionEnabled("tool.unicode")' in launcher
assert 'kind: "emojiPickerAction"' in launcher and 'searchField.text = ">emoji"' in launcher
assert 'kind: "unicodePickerAction"' in launcher and 'searchField.text = ">u"' in launcher
assert 'case "unicodeSymbol":' in launcher and 'case "unicodePickerAction":' in launcher
assert 'result.kind === "unicodeSymbol"' in launcher and 'root.copyLauncherEmoji(result.character || result.symbol)' in launcher
assert 'kind === "emoji" || appDelegate.itemData.kind === "unicodeSymbol"' in launcher
assert 'itemData.character || appDelegate.itemData.emoji || appDelegate.itemData.symbol' in launcher
assert 'tool.unicode' in builtins
assert 'var ALL_EMOJI_ENTRIES' not in Path(sys.argv[2]).with_name('LauncherEmojiPicker.js').read_text()
print('Launcher routes >emoji and >u independently, with distinct built-in toggles and shared copy/favorite controls: OK')
PY
