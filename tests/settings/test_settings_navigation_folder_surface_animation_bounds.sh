#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FOLDER="$ROOT/components/settings/primitives/SettingsNavigationFolder.qml"
NAV="$ROOT/components/settings/SettingsNavigation.qml"
BASE="$ROOT/components/settings/primitives/SettingsTabBase.qml"
fail() { echo "Settings navigation folder surface/animation/bounds: FAIL: $*" >&2; exit 1; }

# Sidebar folder, header and page tabs are visually unfilled; selection uses text and outline.
transparent_count="$(grep -Fc 'color: Config.transparent' "$FOLDER" || true)"
(( transparent_count >= 2 )) || fail 'folder card and folder header must both be transparent'
qsw_assert_not_contains "$FOLDER" 'Qt.darker(Config.settingsBackground' 'folder must not paint another dark surface'
qsw_assert_contains "$NAV" 'normalBackground: Config.transparent' 'ordinary sidebar tabs do not paint a normal background'
qsw_assert_contains "$NAV" 'normalBorderColor: Config.transparent' 'ordinary sidebar tabs do not paint a normal border'
qsw_assert_contains "$BASE" ': (root.selected ? root.selectedBackground : root.normalBackground)' 'selected tabs use shared selection surface'

# Expansion animates content height and opacity; visibility persists until height reaches zero.
qsw_assert_contains "$FOLDER" 'height: root.collapsed ? 0 : implicitHeight + 4' 'folder content animates measured height'
qsw_assert_contains "$FOLDER" 'Behavior on height' 'folder expansion animates height'
qsw_assert_contains "$FOLDER" 'NumberAnimation' 'folder uses NumberAnimation'
qsw_assert_contains "$FOLDER" 'Behavior on opacity' 'folder expansion animates opacity'
qsw_assert_contains "$FOLDER" 'visible: !root.collapsed || height > 0.5' 'children remain visible until collapse completes'
qsw_assert_contains "$FOLDER" 'clip: true' 'animated content clips to its height'

# All child rows fit inside the expanded card inset content region.
qsw_assert_contains "$FOLDER" 'readonly property real expandedContentWidth: Math.max(0, width - expandedCardInset * 2)' 'folder exposes bounded inner content width'
qsw_assert_contains "$NAV" 'width: navigationGroupFolder.expandedContentWidth' 'nested row uses folder inner width'
qsw_assert_contains "$NAV" 'width: parent.width - navigationGroupFolder.childContentInset' 'nested page tab retains right inset'
qsw_assert_contains "$FOLDER" 'property int expandedCardInset: 4' 'expanded card inset remains explicit'
qsw_assert_contains "$FOLDER" 'property int childContentInset: 6' 'nested tab inset remains explicit'

echo 'Settings navigation folder surface/animation/bounds: transparent tabs, text/outline selection, smooth collapse and no right overflow: OK'
