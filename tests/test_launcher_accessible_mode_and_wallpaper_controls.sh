#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
python3 - "$ROOT/components/launcher/Launcher.qml" "$ROOT/CHECK.sh" <<'PY'
from pathlib import Path
import sys
source = Path(sys.argv[1]).read_text(encoding='utf-8')
check = Path(sys.argv[2]).read_text(encoding='utf-8')

# Launcher mode tabs expose semantic controls to assistive technology while
# preserving the existing pointer action and global keyboard shortcuts.
mode_start = source.index('delegate: Item {', source.index('model: root.displayedModeTabs'))
mode_end = source.index('\n                        }\n                    }', mode_start)
mode = source[mode_start:mode_end]
for token in (
    'Accessible.role: Accessible.Button',
    'Accessible.name: String(modelData.label || "Режим Launcher")',
    'Accessible.description: "Переключает режим Launcher"',
    'Accessible.onPressAction: root.setMode(modeButton.modelData.mode)',
    'onClicked: root.setMode(modeButton.modelData.mode)',
):
    assert token in mode, f'mode tab missing {token}'

# Monitor selector and all wallpaper scopes expose meaningful names and
# invoke exactly the same operations as their existing MouseAreas.
screen_start = source.index('delegate: Rectangle {', source.index('model: Quickshell.screens'))
screen_end = source.index('\n                        }\n                    }', screen_start)
screen = source[screen_start:screen_end]
assert 'Accessible.role: Accessible.Button' in screen
assert 'Accessible.name: "Выбрать монитор " + outputName' in screen
assert 'Accessible.onPressAction: root.wallpaperSelectScreen(modelData, index)' in screen
assert 'onClicked: root.wallpaperSelectScreen(parent.modelData, parent.index)' in screen
for label, scope in (("Все", "all"), ("Избранное", "favorites"), ("Недавние", "recent")):
    marker = f'Accessible.name: "Область обоев: {label}"'
    assert marker in source, f'{label} wallpaper scope has no accessible name'
    assert f'Accessible.onPressAction: root.setWallpaperScope("{scope}")' in source
    assert f'onClicked: root.setWallpaperScope("{scope}")' in source
assert 'test_launcher_accessible_mode_and_wallpaper_controls.sh' in check
print('Launcher mode, monitor and wallpaper-scope accessible actions: OK')
PY
