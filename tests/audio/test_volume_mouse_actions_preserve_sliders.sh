#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
VOLUMES="$ROOT/components/Volumes.qml"
CHECK="$ROOT/CHECK.sh"
# The configurable catcher must be behind the content column, never above it.
qsw_assert_before "$VOLUMES" 'Keep configurable background clicks underneath the actual controls.' '    Column {' 'background volume click catcher is behind controls'
qsw_assert_not_contains "$VOLUMES" 'z: 1000' 'volume click catcher must not cover sliders'
# Both volume tracks must retain the full pointer-drag sequence.
qsw_assert_contains "$VOLUMES" 'root.setMainFromX(mouse.x)' 'main volume slider still updates from pointer position'
qsw_assert_contains "$VOLUMES" 'root.applyMainVolume(root.mainDragValue, true)' 'main volume slider still commits on release'
qsw_assert_contains "$VOLUMES" 'streamColumn.dragValue = root.clampVolume((mouse.x / streamTrack.width) * 100)' 'stream volume slider still updates from pointer position'
qsw_assert_contains "$VOLUMES" 'root.applyStreamVolume(modelData.num, streamColumn.dragValue)' 'stream volume slider still commits on release'
qsw_assert_contains "$VOLUMES" 'MouseActions.actionForButton(button,' 'background click actions remain configurable'
qsw_assert_contains "$VOLUMES" 'Config.volumeMouseLeftAction, Config.volumeMouseMiddleAction, Config.volumeMouseRightAction)' 'all configured mouse buttons remain mapped'
qsw_assert_contains "$CHECK" 'run_test "$ROOT/tests/audio/test_volume_mouse_actions_preserve_sliders.sh"' 'volume slider regression test is registered'
printf 'Volume mouse actions preserve sliders: OK\n'
