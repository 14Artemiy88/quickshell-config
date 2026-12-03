#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
DASHBOARD="$ROOT/components/Dashboard.qml"
for token in \
 'property bool visibilityAnimationReady: false' \
 'property var visibilityReadyScreen: null' \
 'property real visibilityReadyWidth: 0' \
 'property real visibilityReadyHeight: 0' \
 'property real visibilityReadyScreenWidth: 0' \
 'property real visibilityReadyScreenHeight: 0' \
 'property real visibilityReadyDrawerWidth: 0' \
 'property real visibilityReadyDrawerHeight: 0' \
 'root.invalidateVisibilityGeometryCache()'; do qsw_assert_contains "$DASHBOARD" "$token"; done
CACHE_START='function visibilityGeometryCacheIsCurrent()'
CACHE_END='property var clock: null'
for token in \
 'root.visibilityReadyScreen === root.screen' \
 'root.width' 'root.visibilityReadyWidth' 'root.height' 'root.visibilityReadyHeight' \
 'root.screen.width' 'root.screen.height' 'drawer.width' 'drawer.height' \
 'onScreenChanged: root.invalidateVisibilityGeometryCache()' \
 'onWidthChanged: root.invalidateVisibilityGeometryCache()' \
 'onHeightChanged: root.invalidateVisibilityGeometryCache()'; do
    qsw_assert_section_contains "$DASHBOARD" "$CACHE_START" "$CACHE_END" "$token"
done
for token in 'if (!root.visibilityGeometryCacheIsCurrent())' 'visibilityAnimationReadyTimer.restart()'; do
    qsw_assert_section_contains "$DASHBOARD" 'onOpenChanged: {' 'color: Config.transparent' "$token"
done
READY_START='id: visibilityAnimationReadyTimer'
READY_END=$'Timer {\n        id: closeWindowTimer'
for token in 'DashboardAnimation.geometryReady(' 'root.visibilityReadyScreen = root.screen' \
 'root.visibilityReadyWidth = root.width' 'root.visibilityReadyHeight = root.height' \
 'root.visibilityReadyScreenWidth = root.screen.width' 'root.visibilityReadyScreenHeight = root.screen.height' \
 'root.visibilityReadyDrawerWidth = drawer.width' 'root.visibilityReadyDrawerHeight = drawer.height'; do
    qsw_assert_section_contains "$DASHBOARD" "$READY_START" "$READY_END" "$token"
done
qsw_assert_section_before "$DASHBOARD" "$READY_START" "$READY_END" 'root.visibilityReadyHeight = root.height' 'root.visibilityAnimationReady = true'
qsw_assert_section_contains "$DASHBOARD" 'id: closeWindowTimer' $'Item {\n        id: fullInputRegion' 'root.keepWindowDuringClose = false'
qsw_assert_section_not_contains "$DASHBOARD" 'id: closeWindowTimer' $'Item {\n        id: fullInputRegion' 'root.visibilityAnimationReady = false' 'closing retains validated geometry'
qsw_assert_delimiter_balance "$DASHBOARD"
echo 'dashboard visibility geometry cache: OK'
