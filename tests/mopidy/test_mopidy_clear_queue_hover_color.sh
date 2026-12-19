#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

qsw_assert_contains "$ROOT/components/mopidy/MopidyTopPanel.qml" 'hoveredIconColor: "#ff5555"' 'queue clear icon uses the red hover color'
qsw_assert_contains "$ROOT/components/mopidy/MopidyHoverIcon.qml" 'hoveredIconColor: root.hoveredIconColor' 'Mopidy hover icon forwards the icon-only hover override'
qsw_assert_contains "$ROOT/components/primitives/HoverIconButton.qml" 'root.hovered && root.hoveredIconColor.a > 0.001 ? root.hoveredIconColor' 'shared hover icon applies icon-only override before hover-mode color'
qsw_assert_delimiter_balance "$ROOT/components/mopidy/MopidyTopPanel.qml" 'clear icon top panel delimiter balance'
qsw_assert_delimiter_balance "$ROOT/components/mopidy/MopidyHoverIcon.qml" 'Mopidy hover icon delimiter balance'
qsw_assert_delimiter_balance "$ROOT/components/primitives/HoverIconButton.qml" 'shared hover icon delimiter balance'
printf 'test_mopidy_clear_queue_hover_color: OK\n'
