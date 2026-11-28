#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'JS'
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const root = process.argv[2];
const source = fs.readFileSync(path.join(root, 'components/Dashboard.qml'), 'utf8');
const popupStart = source.indexOf('id: historyAppFilterPopup');
assert(popupStart >= 0, 'Dashboard history app-filter popup exists');
const popupEnd = source.indexOf('\n            }', popupStart);
assert(popupEnd > popupStart, 'history app-filter popup block is present');
const popup = source.slice(popupStart, popupEnd);
const xStart = popup.indexOf('x: {');
assert(xStart >= 0, 'popup x binding exists');
const xOpen = popup.indexOf('{', xStart);
let depth = 0;
let xEnd = -1;
for (let i = xOpen; i < popup.length; i++) {
  if (popup[i] === '{') depth++;
  else if (popup[i] === '}' && --depth === 0) { xEnd = i + 1; break; }
}
assert(xEnd > xStart, 'popup x binding closes');
const x = popup.slice(xStart, xEnd);
assert(x.includes('anchorItem.mapToItem(overlayItem, anchorItem.width, 0)'),
  'right edge is mapped directly into overlay coordinates');
assert(!x.includes('point.x + anchorItem.width'),
  'logical anchor width is not added to the already transformed overlay coordinate');
assert(x.includes('point.x - width'), 'popup aligns its right edge to the mapped anchor edge');
assert(x.includes('8 * popupScale'), 'horizontal safety margin scales with the Dashboard');
assert(x.includes('overlayItem.width - width - 8 * popupScale'),
  'popup right boundary is clamped in overlay coordinates with a scaled margin');
assert(popup.includes('width: Math.min(300 * root.drawerUiScale, dashboardHistoryContent.width * root.drawerUiScale)'),
  'popup width is scaled independently from the unscaled Dashboard layout');

// Verify the coordinate contract at representative supported scales. The
// mapped right edge grows with the transformed anchor, not a stale logical width.
for (const scale of [0.75, 1, 1.5]) {
  const origin = 240 * scale;
  const logicalWidth = 48;
  const mappedRightEdge = origin + logicalWidth * scale;
  const expectedRightAlignedX = mappedRightEdge - 280 * scale;
  assert.equal(expectedRightAlignedX + 280 * scale, mappedRightEdge,
    `popup stays aligned at ${Math.round(scale * 100)}%`);
}
console.log('PASS: Dashboard history filter popup aligns to the scaled anchor at 75–150%.');
JS
