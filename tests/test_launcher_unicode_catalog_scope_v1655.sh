#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
MODULE="$ROOT/js/launcher/LauncherUnicodeSymbols.js"
EMOJI_MODULE="$ROOT/js/launcher/LauncherEmojiPicker.js"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"

node - "$MODULE" "$EMOJI_MODULE" "$LAUNCHER" <<'JS'
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
function load(path, expression, context) {
  const source = fs.readFileSync(path, 'utf8')
    .replace(/^\.pragma library\s*/, '')
    .replace(/^\.import .*\n/m, '');
  const target = context || vm.createContext({});
  vm.runInContext(source, target);
  return vm.runInContext(`(${expression})`, target);
}
const catalog = load(process.argv[2], '{ UNICODE_SYMBOL_ENTRIES, parseCodepointQuery, findByCodepoint }');
const emojiContext = vm.createContext({ UnicodeSymbols: catalog });
const emoji = load(process.argv[3], '{ EMOJI_ENTRIES, findCatalogEntry }', emojiContext);
const entries = catalog.UNICODE_SYMBOL_ENTRIES;
const expectedCategories = ['Пунктуация', 'Стрелки', 'Математика', 'Греческие буквы', 'Рамки и линии'];
assert.strictEqual(entries.length, 193, 'curated scope contains the reviewed 193-symbol catalog');
assert.deepStrictEqual([...new Set(entries.map(x => x.category))], expectedCategories, 'catalog categories retain the reviewed navigation order');

const codePoints = new Set();
const symbols = new Set();
for (const entry of entries) {
  assert(entry && typeof entry === 'object', 'each catalog row is an object');
  assert.strictEqual(Array.from(entry.symbol).length, 1, `${entry.codePoint} is exactly one Unicode scalar`);
  assert(/^U\+[0-9A-F]{4,6}$/.test(entry.codePoint), `${entry.codePoint} uses canonical uppercase codepoint notation`);
  const actual = entry.symbol.codePointAt(0).toString(16).toUpperCase().padStart(4, '0');
  assert.strictEqual(entry.codePoint, `U+${actual}`, `${entry.codePoint} matches its actual symbol`);
  assert(entry.name.length > 0 && entry.keywords.length > 0 && entry.category.length > 0, `${entry.codePoint} has name, aliases and category`);
  assert(/[a-z]/i.test(entry.keywords), `${entry.codePoint} has English search aliases`);
  assert(/[а-яё]/i.test(entry.keywords), `${entry.codePoint} has Russian search aliases`);
  assert(!/[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFEFF]/u.test(entry.symbol), `${entry.codePoint} is not a control/format/bidi/zero-width character`);
  assert(!/\s/u.test(entry.symbol), `${entry.codePoint} is visibly printable, not whitespace`);
  assert(!codePoints.has(entry.codePoint), `${entry.codePoint} is unique`);
  assert(!symbols.has(entry.symbol), `${entry.symbol} is unique`);
  codePoints.add(entry.codePoint);
  symbols.add(entry.symbol);
}
const legacySymbols = new Set(emoji.EMOJI_ENTRIES.map(x => x.emoji));
for (const entry of entries)
  assert(!legacySymbols.has(entry.symbol), `${entry.codePoint} does not duplicate an existing emoji entry`);

const emDash = catalog.findByCodepoint('U+2014');
assert(emDash && emDash.symbol === '—' && emDash.name.includes('em dash'), 'exact U+2014 lookup returns em dash');
assert.strictEqual(catalog.findByCodepoint('u+2014').symbol, '—', 'codepoint lookup is case-insensitive');
assert.strictEqual(catalog.findByCodepoint('U+02014').symbol, '—', 'leading zeroes normalize to canonical codepoint');
assert.strictEqual(catalog.findByCodepoint('U+03B1').symbol, 'α', 'Greek alpha is available by codepoint');
assert.strictEqual(catalog.findByCodepoint('U+2500').symbol, '─', 'Box Drawing horizontal line is available by codepoint');
assert.strictEqual(catalog.findByCodepoint('U+2192').symbol, '→', 'right arrow is available by codepoint');
assert.strictEqual(catalog.findByCodepoint('U+221E').symbol, '∞', 'infinity is available by codepoint');

for (const query of ['U+', 'U+XYZ', 'U+201', 'U+2014x', 'U+110000', 'U+D800', 'U+FDD0', 'U+000A']) {
  const parsed = catalog.parseCodepointQuery(query);
  assert(parsed.isCodepointQuery && !parsed.valid, `${query} is recognized as malformed or unsafe`);
  assert.strictEqual(catalog.findByCodepoint(query), null, `${query} cannot resolve to a symbol`);
}
for (const query of ['U+200B', 'U+202E', 'U+E000', 'U+1F600', 'U+0041'])
  assert.strictEqual(catalog.findByCodepoint(query), null, `${query} is valid or parseable but outside the curated catalog`);
assert.strictEqual(catalog.parseCodepointQuery('em dash').isCodepointQuery, false, 'ordinary search terms remain ordinary search terms');

// v1655 catalog is now integrated into the existing v1656 picker contract.
const launcherSource = fs.readFileSync(process.argv[4], 'utf8');
const emojiModuleSource = fs.readFileSync(process.argv[3], 'utf8');
assert(launcherSource.includes('LauncherEmojiPicker.buildResults('), 'existing picker remains the active result provider');
assert(emojiModuleSource.includes('.import \"LauncherUnicodeSymbols.js\" as UnicodeSymbols'), 'picker imports the curated Unicode catalog');
assert(!emojiModuleSource.includes('ALL_EMOJI_ENTRIES'), 'emoji and Unicode results are no longer merged');
assert(emojiModuleSource.includes('function buildUnicodeResults('), 'Unicode has its own result builder');
assert(launcherSource.includes('LauncherEmojiPicker.parseUnicodeQuery(normalizedQuery)'), 'Launcher routes the >u command separately');
assert(launcherSource.includes('LauncherEmojiPicker.buildUnicodeResults('), 'Launcher uses a Unicode-only result builder');
assert(emoji.findCatalogEntry('—').isUnicodeSymbol, 'shared storage recognizes Unicode entries without merging search catalogs');
assert.strictEqual(emoji.EMOJI_ENTRIES.length, 153, 'emoji catalog remains emoji-only');
console.log(`Unicode catalog scope: ${entries.length} curated printable symbols, 5 categories, bilingual aliases, exact codepoints and unsafe/unsupported rejection: OK`);
JS
