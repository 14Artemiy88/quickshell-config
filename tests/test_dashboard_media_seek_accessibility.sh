#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
node - "$ROOT" <<'NODE'
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const root = process.argv[2];
const qml = fs.readFileSync(path.join(root, 'components/Dashboard.qml'), 'utf8');

for (const id of ['compactMediaSeekTrack', 'wideMediaSeekTrack']) {
  const start = qml.indexOf(`id: ${id}`);
  assert(start >= 0, `missing accessible seek track ${id}`);
  const end = qml.indexOf('MouseArea {', start);
  assert(end > start, `${id} contains its pointer area`);
  const block = qml.slice(start, end);
  for (const required of [
    'readonly property bool handlesSeekKeys: true',
    'activeFocusOnTab: visible && enabled',
    'Accessible.role: Accessible.Slider',
    'Accessible.name: "Позиция воспроизведения"',
    'Accessible.focusable: enabled',
    'readonly property int value: infoCard.mediaProgressPercent',
    'readonly property int minimumValue: 0',
    'readonly property int maximumValue: 100',
    'readonly property int stepSize: 5',
    'Accessible.onIncreaseAction: root.seekDashboardMediaByStep(5)',
    'Accessible.onDecreaseAction: root.seekDashboardMediaByStep(-5)',
    'Component.onCompleted: root.registerNavigationTarget(',
    'Component.onDestruction: root.unregisterNavigationTarget(',
    'root.setNavigationTargetFocused(',
    'root.releaseNavigationTargetFocus(',
    'Qt.Key_Left', 'Qt.Key_Right', 'Qt.Key_Home', 'Qt.Key_End',
    'border.width: ', 'activeFocus ? 2 : 0'
  ]) {
    assert(block.includes(required), `${id} exposes ${required}`);
  }
}

const stepStart = qml.indexOf('function seekDashboardMediaByStep(');
const stepEnd = qml.indexOf('// The shared Player payload stores', stepStart);
assert(stepStart >= 0 && stepEnd > stepStart, 'Dashboard provides one bounded keyboard seek helper');
const step = qml.slice(stepStart, stepEnd);
assert(step.includes('root.mediaSeekSupported') && step.includes('isFinite(current)')
  && step.includes('isFinite(delta)') && step.includes('root.seekDashboardMediaToPercent(current + delta)'),
  'keyboard adjustments validate the current percentage and reuse the shared bounded seek route');

const drawerStart = qml.indexOf('Keys.onPressed: function(event)', qml.indexOf('// The drawer is the invisible keyboard entry point'));
const drawerEnd = qml.indexOf('Behavior on x', drawerStart);
const drawerHandler = qml.slice(drawerStart, drawerEnd);
assert(drawerHandler.includes('focusedTarget.handlesSeekKeys === true')
  && drawerHandler.includes('event.key === Qt.Key_Left')
  && drawerHandler.includes('event.key === Qt.Key_Home')
  && drawerHandler.includes('if (seekTargetOwnsKey || reorderTargetOwnsKey)')
  && drawerHandler.includes('return'),
  'Dashboard yields seek value keys to the focused slider instead of moving card focus');
console.log('Dashboard Media keyboard/accessibility seek controls: PASS');
NODE
echo 'Dashboard Media keyboard/accessibility seek controls: OK'
