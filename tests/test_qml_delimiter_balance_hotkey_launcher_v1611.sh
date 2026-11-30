#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
python3 - "$ROOT" <<'PY'
from pathlib import Path
import sys
root = Path(sys.argv[1])
files = [
    'components/hotkeys/HotkeyManager.qml',
    'components/settings/sections/SettingsHotkeysSection.qml',
    'components/settings/sections/HotkeyActionRows.qml',
]
pairs = {')': '(', ']': '[', '}': '{'}
for relative in files:
    source = (root / relative).read_text(encoding='utf-8')
    stack = []
    quote = None
    escaped = False
    line_comment = False
    block_comment = False
    i = 0
    while i < len(source):
        c = source[i]
        n = source[i + 1] if i + 1 < len(source) else ''
        if line_comment:
            if c == '\n': line_comment = False
            i += 1; continue
        if block_comment:
            if c == '*' and n == '/': block_comment = False; i += 2; continue
            i += 1; continue
        if quote:
            if escaped: escaped = False
            elif c == '\\': escaped = True
            elif c == quote: quote = None
            i += 1; continue
        if c == '/' and n == '/': line_comment = True; i += 2; continue
        if c == '/' and n == '*': block_comment = True; i += 2; continue
        if c in ('"', "'", '`'): quote = c; i += 1; continue
        if c in '([{': stack.append((c, i))
        elif c in ')]}':
            if not stack or stack[-1][0] != pairs[c]:
                raise SystemExit(f'{relative}: unmatched {c} at offset {i}')
            stack.pop()
        i += 1
    if quote: raise SystemExit(f'{relative}: unterminated string')
    if block_comment: raise SystemExit(f'{relative}: unterminated block comment')
    if stack: raise SystemExit(f'{relative}: unclosed delimiters {stack[-3:]}')
print('QML delimiter balance for HotkeyManager and hotkey Settings components: OK')
PY
