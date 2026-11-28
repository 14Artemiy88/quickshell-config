#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PRIMITIVE="$ROOT/components/primitives/HoverIconButton.qml"
SURFACE="$ROOT/components/primitives/HoverButtonSurface.qml"
CHECK="$ROOT/CHECK.sh"

for file in "$PRIMITIVE" "$SURFACE" "$CHECK"; do test -f "$file"; done

grep -Fq 'activeFocusOnTab: root.interactionEnabled && root.visible' "$PRIMITIVE"
grep -Fq 'Accessible.role: Accessible.Button' "$PRIMITIVE"
grep -Fq 'Accessible.name: root.accessibleName.trim() !== "" ? root.accessibleName : root.toolTipText' "$PRIMITIVE"
grep -Fq 'event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space' "$PRIMITIVE"
grep -Fq 'event.accepted = true' "$PRIMITIVE"
grep -Fq 'root.clicked()' "$PRIMITIVE"
grep -Fq 'property bool keyboardFocused: false' "$SURFACE"
grep -Fq 'keyboardFocused: root.activeFocus' "$PRIMITIVE"
grep -Fq 'border.width: root.keyboardFocused ? 2' "$SURFACE"
grep -Fq 'root.hovered || root.keyboardFocused' "$SURFACE"

python3 - "$ROOT" "$CHECK" <<'PYCODE'
from pathlib import Path
import sys
root = Path(sys.argv[1])
check = Path(sys.argv[2]).read_text(encoding='utf-8')

# Extract balanced QML object blocks, ignoring braces in comments and strings.
def blocks(source: str, marker: str):
    results = []
    cursor = 0
    while True:
        start = source.find(marker, cursor)
        if start < 0:
            break
        brace = source.find('{', start)
        if brace < 0:
            raise SystemExit(f'No body after {marker!r}')
        depth = 0
        quote = None
        escaped = False
        line_comment = False
        block_comment = False
        i = brace
        while i < len(source):
            ch = source[i]
            nxt = source[i + 1] if i + 1 < len(source) else ''
            if line_comment:
                if ch == '\n': line_comment = False
                i += 1; continue
            if block_comment:
                if ch == '*' and nxt == '/': block_comment = False; i += 2; continue
                i += 1; continue
            if quote:
                if escaped: escaped = False
                elif ch == '\\': escaped = True
                elif ch == quote: quote = None
                i += 1; continue
            if ch == '/' and nxt == '/': line_comment = True; i += 2; continue
            if ch == '/' and nxt == '*': block_comment = True; i += 2; continue
            if ch in ('"', "'", '`'): quote = ch; i += 1; continue
            if ch == '{': depth += 1
            elif ch == '}':
                depth -= 1
                if depth == 0:
                    results.append(source[start:i + 1])
                    cursor = i + 1
                    break
            i += 1
        else:
            raise SystemExit(f'Unclosed QML object after {marker!r}')
    return results

# Every direct shared icon button has a semantic label.
direct_files = [
    root / 'components/CalendarWidget.qml',
    root / 'components/Player.qml',
    root / 'components/TimerOptions.qml',
]
for path in direct_files:
    text = path.read_text(encoding='utf-8')
    found = blocks(text, 'Primitives.HoverIconButton {')
    if not found:
        raise SystemExit(f'{path.name}: expected direct HoverIconButton consumers')
    for index, block in enumerate(found, 1):
        if 'accessibleName:' not in block:
            raise SystemExit(f'{path.name}: HoverIconButton #{index} has no accessibleName')

# The Mopidy adapter forwards labels, and all adapter consumers provide one.
adapter = (root / 'components/mopidy/MopidyHoverIcon.qml').read_text(encoding='utf-8')
if 'property string accessibleName: ""' not in adapter or 'accessibleName: root.accessibleName' not in adapter:
    raise SystemExit('MopidyHoverIcon does not forward accessibleName to the shared primitive')

mopidy_files = sorted((root / 'components/mopidy').glob('*.qml'))
consumer_count = 0
for path in mopidy_files:
    source = path.read_text(encoding='utf-8')
    for index, block in enumerate(blocks(source, 'MopidyHoverIcon {'), 1):
        consumer_count += 1
        if 'accessibleName:' not in block:
            raise SystemExit(f'{path.name}: MopidyHoverIcon #{index} has no accessibleName')
if consumer_count < 10:
    raise SystemExit(f'Expected the current Mopidy icon controls to be covered, found {consumer_count}')

# Preserve the real action routes while exposing keyboard activation.
calendar = (root / 'components/CalendarWidget.qml').read_text(encoding='utf-8')
player = (root / 'components/Player.qml').read_text(encoding='utf-8')
timer = (root / 'components/TimerOptions.qml').read_text(encoding='utf-8')
assert 'onClicked: root.shiftMonth(-1)' in calendar
assert 'onClicked: root.shiftMonth(1)' in calendar
assert 'root.closeNoteOverlay()' in calendar
assert '"next", root.player.player || ""' in player
assert 'root.saveDuration()' in timer and 'root.closeDurationEditor()' in timer
assert 'root.saveColor()' in timer and 'root.closeColorEditor()' in timer
assert '"Приостановить или продолжить таймер"' in timer
assert '"Перезапустить таймер"' in timer
if 'test_icon_button_keyboard_accessibility.sh' not in check:
    raise SystemExit('Icon button keyboard accessibility test is not registered in CHECK.sh')
print(f'Icon button accessibility labels: {consumer_count} Mopidy adapter instances + all direct consumers: OK')
PYCODE

echo 'Shared icon buttons support keyboard focus, activation and accessible names: OK'
