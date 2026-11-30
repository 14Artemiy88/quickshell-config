#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PICKER="$ROOT/js/launcher/LauncherEmojiPicker.js"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
BUILTINS="$ROOT/js/launcher/LauncherBuiltinActions.js"

node - "$PICKER" <<'JS'
const fs = require('fs');
const vm = require('vm');
const assert = require('assert');
const unicodePath = require('path').join(require('path').dirname(process.argv[2]), 'LauncherUnicodeSymbols.js');
const unicodeSource = fs.readFileSync(unicodePath, 'utf8').replace(/^\.pragma library\s*/, '');
global.UnicodeSymbols = vm.runInThisContext(unicodeSource + '\n({ UNICODE_SYMBOL_ENTRIES, parseCodepointQuery, findByCodepoint })');
const source = fs.readFileSync(process.argv[2], 'utf8')
  .replace(/^\.pragma library\s*/, '')
  .replace(/^\.import .*\n/m, '');
const api = vm.runInThisContext(source + '\n({ parseQuery, parseUnicodeQuery, buildResults, buildUnicodeResults, emptyData, toggleFavorite, recordUsage })');
const score = (a, b) => a.toLowerCase().includes(b.toLowerCase()) ? 100 : -1;
const data = api.emptyData();
const emoji = api.buildResults('', score, 200, data, 'all');
const unicode = api.buildUnicodeResults('', score, 300, data, 'all');
assert(emoji.length === 153 && emoji.every(x => x.kind === 'emoji'), 'emoji view contains only legacy emoji');
assert(unicode.length === 193 && unicode.every(x => x.kind === 'unicodeSymbol'), 'Unicode view contains only curated symbols');
assert(api.parseQuery('emoji').active && !api.parseQuery('u').active);
assert(api.parseUnicodeQuery('u').active && !api.parseUnicodeQuery('emoji').active);
assert.strictEqual(api.buildUnicodeResults('U+2014', score, 300, data, 'all')[0].symbol, '—');
assert.strictEqual(api.buildResults('U+2014', score, 200, data, 'all').length, 0, 'emoji mode must not leak Unicode codepoint results');
const favoriteEmoji = api.toggleFavorite(data, '😀');
const favoriteUnicode = api.toggleFavorite(favoriteEmoji, '—');
assert(favoriteUnicode.favorites.includes('😀') && favoriteUnicode.favorites.includes('—'));
const emojiFavorites = api.buildResults('', score, 200, favoriteUnicode, 'favorites');
const unicodeFavorites = api.buildUnicodeResults('', score, 300, favoriteUnicode, 'favorites');
assert(emojiFavorites.length === 1 && emojiFavorites[0].emoji === '😀');
assert(unicodeFavorites.length === 1 && unicodeFavorites[0].symbol === '—');
let recent = api.recordUsage(data, '😀', 1234);
recent = api.recordUsage(recent, '—', 2345);
const emojiRecent = api.buildResults('', score, 200, recent, 'recent');
const unicodeRecent = api.buildUnicodeResults('', score, 300, recent, 'recent');
assert(emojiRecent.length === 1 && emojiRecent[0].emoji === '😀');
assert(unicodeRecent.length === 1 && unicodeRecent[0].symbol === '—');
console.log('Separate catalogs, search modes, and shared preference storage: OK');
JS

python3 - "$LAUNCHER" "$BUILTINS" <<'PY'
from pathlib import Path
import sys
launcher, builtins = [Path(x).read_text() for x in sys.argv[1:]]
assert 'property int appsSearchSelectionGeneration: 0' in launcher
start = launcher.index('function scheduleAppsSearchSelectionReset()')
end = launcher.index('\n    property var appsUnifiedResults:', start)
block = launcher[start:end]
assert 'root.appsSearchSelectionGeneration += 1' in block
assert 'generation !== root.appsSearchSelectionGeneration' in block
assert 'root.mode !== root.modeApps || root.layoutEditMode' in block
assert 'appList.currentIndex = appList.count > 0 ? 0 : -1' in block
assert 'appList.positionViewAtIndex(0, GridView.Beginning)' in block
changed = launcher.index('onTextChanged: {')
changed_end = launcher.index('\n                    }', changed)
changed_block = launcher[changed:changed_end]
assert 'root.scheduleAppsSearchSelectionReset()' in changed_block
assert 'searchField.forceActiveFocus()' in launcher[launcher.index('if (result.kind === "emojiPickerAction")'):launcher.index('if (result.kind === "schemePickerAction")')]
assert 'searchField.forceActiveFocus()' in launcher[launcher.index('if (result.kind === "unicodePickerAction")'):launcher.index('if (result.kind === "schemePickerAction")')]
# The same row layout must keep the symbol, label, category/codepoint and favorite action usable.
assert 'kind === "emoji" || appDelegate.itemData.kind === "unicodeSymbol"' in launcher
assert 'Unicode · " + String(itemData.category' in launcher
assert 'Layout.preferredWidth: 38' in launcher and 'Layout.preferredWidth: 28' in launcher
assert 'elide: Text.ElideRight' in launcher
assert 'kind === "emoji" || appDelegate.itemData.kind === "unicodeSymbol"' in launcher
for tool in ('tool.emoji', 'tool.unicode'):
    assert tool in builtins
print('Adaptive row layout, separate glyph subtitles, selection reset and focus handoff: OK')
PY
