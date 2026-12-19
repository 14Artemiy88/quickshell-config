#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/Networks.qml"
SHELL="$ROOT/shell.qml"
WINDOW="$ROOT/components/WidgetWindow.qml"

qsw_assert_contains "$QML" 'ScrollView {' 'Networks keeps its scrollable content container'
qsw_assert_contains "$QML" 'background: null' 'Networks ScrollView does not paint a Pane background over the blur surface'
qsw_assert_contains "$QML" 'leftPadding: root.effectiveHorizontalPadding' 'Networks retains horizontal viewport padding'
qsw_assert_contains "$QML" 'topPadding: root.effectiveVerticalPadding' 'Networks retains vertical viewport padding'
qsw_assert_contains "$QML" 'ScrollBar.vertical.policy:' 'Networks retains automatic vertical scrolling'
qsw_assert_contains "$SHELL" 'WidgetWindow {' 'Networks uses a dedicated layer-shell window'
qsw_assert_contains "$SHELL" 'moduleName: "networks"' 'Networks keeps its per-module settings identity'
qsw_assert_contains "$SHELL" 'backgroundBlurItem: networksVisibility.blurRegionItem' 'Networks blur targets its actual animated content item'
qsw_assert_contains "$SHELL" 'backgroundBlurVisible: Config.networksAlwaysVisible || shell.networksVisible || networksVisibility.running || shell.layoutEditMode' 'Networks blur remains active while visible or transitioning'
qsw_assert_contains "$WINDOW" 'BackgroundEffect.blurRegion: Region {' 'WidgetWindow owns a native per-window blur region'
qsw_assert_contains "$WINDOW" 'item: root.moduleEnabled && root.backgroundBlurEnabled && root.backgroundBlurVisible ? root.backgroundBlurItem : null' 'per-module blur gates the dedicated region'
qsw_assert_contains "$WINDOW" 'Settings.moduleBlurEnabled[root.moduleName] === true' 'Networks uses its own per-module blur setting'
qsw_assert_contains "$SHELL" 'manageInputMask: true' 'Networks retains click-through behavior while hidden'
qsw_assert_not_contains "$SHELL" 'networksBlurRegion' 'Networks no longer uses the fragile aggregate blur geometry'

printf 'Networks blur background: dedicated WidgetWindow and native blur region: OK\n'
