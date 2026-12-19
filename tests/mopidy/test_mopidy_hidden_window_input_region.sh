#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"

# Keep the transparent layer surface alive while Mopidy is enabled so the
# compositor cannot override module `none` with its own fade.
for token in \
  'moduleEnabled: Settings.mopidy' \
  'manageInputMask: true' \
  'inputMaskEnabled: !Config.mopidyToggleWithPlayerRightClick || shell.mopidyVisible || mopidyVisibility.running || shell.layoutEditMode' \
  'backgroundBlurVisible: !Config.mopidyToggleWithPlayerRightClick || shell.mopidyVisible || mopidyVisibility.running' \
  'backgroundBlurItem: mopidyVisibility.blurRegionItem' \
  'shown: !Config.mopidyToggleWithPlayerRightClick || shell.mopidyVisible' \
  'id: mopidyVisibility'; do
  qsw_assert_ancestor_object_contains "$SHELL_QML" 'WidgetWindow {' 'id: mopidyWindow' "$token" "Mopidy layer window: $token"
done

# Hidden hover strip must disappear when Mopidy is disabled, but keep the
# hover reveal feature while the module itself remains available.
for token in \
  'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(mopidyWindow.screen) && Settings.mopidy && (!Config.mopidyToggleWithPlayerRightClick || shell.mopidyVisible) && Config.mopidyHideTopPanel && !shell.mopidyTopReveal' \
  'onEntered: shell.mopidyTopReveal = true'; do
  qsw_assert_ancestor_object_contains "$SHELL_QML" 'PanelWindow {' 'id: mopidyTopHoverWindow' "$token" "Mopidy hover window: $token"
done
reveal_resets="$(grep -Fo 'shell.mopidyTopReveal = false' "$SHELL_QML" | wc -l)"
(( reveal_resets >= 4 )) || { printf 'Expected at least four Mopidy top-panel reveal resets, got %s\n' "$reveal_resets" >&2; exit 1; }
printf 'Mopidy hidden-window input region: OK\n'
