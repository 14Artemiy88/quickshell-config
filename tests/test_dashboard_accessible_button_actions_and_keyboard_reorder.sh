#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const rootDir = process.argv[2];
const qml = fs.readFileSync(path.join(rootDir, 'components/Dashboard.qml'), 'utf8');

// Every custom control advertised as a Button must expose the equivalent
// screen-reader activation, not just a keyboard handler or MouseArea.
const lines = qml.split(/\r?\n/);
let buttonCount = 0;
for (let index = 0; index < lines.length; index++) {
  if (!lines[index].includes('Accessible.role: Accessible.Button')) continue;
  buttonCount++;
  const roleIndent = lines[index].length - lines[index].trimStart().length;
  let start = index - 1;
  while (start >= 0) {
    const candidate = lines[start];
    const indent = candidate.length - candidate.trimStart().length;
    if (candidate.trim().endsWith('{') && indent < roleIndent) break;
    start--;
  }
  assert(start >= 0, `button role at line ${index + 1} belongs to a QML item`);
  let depth = 0;
  const block = [];
  for (let cursor = start; cursor < lines.length; cursor++) {
    const line = lines[cursor];
    depth += (line.match(/\{/g) || []).length - (line.match(/\}/g) || []).length;
    block.push(line);
    if (depth === 0 && cursor > start) break;
  }
  assert(block.join('\n').includes('Accessible.onPressAction'),
    `button role at line ${index + 1} supports screen-reader activation`);
}
assert(buttonCount >= 17, 'Dashboard button controls remain represented in the accessibility audit');

for (const required of [
  'property string keyboardReorderCardId: ""',
  'function toggleDashboardCardKeyboardReorder(cardId, focusTarget)',
  'function moveDashboardCardByKeyboard(cardId, delta)',
  'cards.orderedCards.length',
  'var visibleOrder = []',
  'disabled cards must not become invisible movement targets',
  'root.moveDashboardCardByDrop(wanted, visibleOrder[targetIndex])',
  'readonly property bool keyboardReorderHandle: true',
  'Accessible.onPressAction: root.toggleDashboardCardKeyboardReorder(dragHandle.cardId, dragHandle)',
  'root.moveDashboardCardByKeyboard(dragHandle.cardId,',
  'Qt.Key_Escape',
  'root.keyboardReorderCardId === String(focusedTarget.cardId || "")'
]) {
  assert(qml.includes(required), `Dashboard keyboard card reorder includes ${required}`);
}

function extractFunction(source, name) {
  const start = source.indexOf(`function ${name}(`);
  assert(start >= 0, `missing ${name}`);
  const brace = source.indexOf('{', start);
  let depth = 0;
  let state = 'code';
  let escaped = false;
  for (let i = brace; i < source.length; i++) {
    const ch = source[i];
    const next = source[i + 1];
    if (state === 'line') { if (ch === '\n') state = 'code'; continue; }
    if (state === 'block') { if (ch === '*' && next === '/') { state = 'code'; i++; } continue; }
    if (state === 'single' || state === 'double' || state === 'template') {
      if (escaped) { escaped = false; continue; }
      if (ch === '\\') { escaped = true; continue; }
      if ((state === 'single' && ch === "'") || (state === 'double' && ch === '"')
          || (state === 'template' && ch === '`')) state = 'code';
      continue;
    }
    if (ch === '/' && next === '/') { state = 'line'; i++; continue; }
    if (ch === '/' && next === '*') { state = 'block'; i++; continue; }
    if (ch === "'") { state = 'single'; continue; }
    if (ch === '"') { state = 'double'; continue; }
    if (ch === '`') { state = 'template'; continue; }
    if (ch === '{') depth++;
    if (ch === '}' && --depth === 0) return source.slice(start, i + 1);
  }
  throw new Error(`unclosed function ${name}`);
}

const moveSource = extractFunction(qml, 'moveDashboardCardByKeyboard');
let order = ['cpu', 'memory', 'network'];
let movedTo = null;
let focused = null;
const target = { keyboardReorderHandle: true, cardId: 'cpu', enabled: true, visible: true, width: 28, height: 24 };
const visibleCards = { orderedCards: [{ id: 'cpu' }, { id: 'memory' }, { id: 'network' }] };
const config = { get dashboardCardOrder() { return order; }, set dashboardCardOrder(value) { order = value; } };
const root = {
  cardEditMode: true,
  keyboardReorderCardId: 'cpu',
  keyboardNavigationActive: false,
  navigationTargets: [target],
  navigationTargetUsable: item => !!item && item.enabled && item.visible && item.width > 0 && item.height > 0,
  moveDashboardCardByDrop: (source, destination) => {
    movedTo = destination;
    const from = order.indexOf(source);
    const to = order.indexOf(destination);
    if (from < 0 || to < 0 || from === to) return false;
    const next = order.slice();
    next.splice(from, 1);
    next.splice(next.indexOf(destination) + (from < to ? 1 : 0), 0, source);
    order = next;
    visibleCards.orderedCards = order.map(id => ({ id }));
    return true;
  },
  focusNavigationTarget: item => { focused = item; }
};
const dashboardCards = {};
const qt = { callLater: callback => callback() };
const move = new Function('root', 'DashboardCards', 'Config', 'Qt', 'cards',
  `${moveSource}\nreturn moveDashboardCardByKeyboard;`)(root, dashboardCards, config, qt, visibleCards);
assert.strictEqual(move('cpu', 1), true, 'keyboard reorder moves a card later');
assert.strictEqual(movedTo, 'memory', 'keyboard reorder targets the adjacent card');
assert.deepStrictEqual(order, ['memory', 'cpu', 'network'], 'one step moves the card by one position');
assert.strictEqual(focused, target, 'the reorder handle regains focus after the model update');
assert.strictEqual(move('cpu', 1), true, 'the focused card can move one more position');
assert.deepStrictEqual(order, ['memory', 'network', 'cpu'], 'repeated movement preserves stable ordering');
assert.strictEqual(move('cpu', 1), false, 'reorder stops at the final position');
assert.strictEqual(move('cpu', 0), false, 'zero movement is ignored');
root.keyboardReorderCardId = '';
assert.strictEqual(move('cpu', -1), false, 'movement is disabled after leaving reorder mode');
console.log('Dashboard accessible Button actions and keyboard card reorder: PASS');
NODE
echo 'Dashboard accessible Button actions and keyboard card reorder: OK'
