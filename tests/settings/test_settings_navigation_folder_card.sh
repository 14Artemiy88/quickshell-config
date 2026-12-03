#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
FOLDER="$ROOT/components/settings/primitives/SettingsNavigationFolder.qml"
NAV="$ROOT/components/settings/SettingsNavigation.qml"
fail() { echo "Settings navigation folder card: FAIL: $*" >&2; exit 1; }
[[ -f "$FOLDER" ]] || fail 'folder primitive is missing'
for fragment in \
  'visible: !root.collapsed || navigationItems.height > 0.5' \
  'anchors.fill: parent' \
  'border.width: Config.cardBordersEnabled ? 1 : 0' \
  'radius: Config.scaledCornerRadius(Config.frameRadius)' \
  'spacing: 2' \
  'root.collapsed ? root.width : root.expandedContentWidth' \
  'x: root.expandedCardInset' \
  'width: root.expandedContentWidth' \
  'color: root.collapsed ? Config.textMuted : Config.accent' \
  'default property alias contentData: navigationItems.data' \
  'color: Config.transparent' \
  'Behavior on height' \
  'Behavior on opacity' \
  'visible: !root.collapsed || height > 0.5'; do
  qsw_assert_contains "$FOLDER" "$fragment" "$fragment"
done
qsw_assert_contains "$NAV" 'SettingsNavigationFolder {' 'navigation uses shared folder card'
qsw_assert_contains "$FOLDER" $'import QtQuick\n' 'folder starts with QtQuick import'
qsw_assert_contains "$FOLDER" $'Item {\n    id: root' 'folder uses neutral Item root'
qsw_assert_contains "$FOLDER" $'Column {\n        id: folderLayout\n        width: root.width\n        height: implicitHeight' 'header and children use internal layout column'
qsw_assert_not_contains "$FOLDER" $'anchors.fill: parent\n        spacing: root.collapsed' 'folder avoids circular height binding'
qsw_assert_contains "$FOLDER" $'x: root.expandedCardInset\n        width: root.expandedContentWidth' 'child list applies inset/width while collapsed'
qsw_assert_before "$FOLDER" $'Rectangle {\n        anchors.fill: parent' $'Column {\n        id: folderLayout' 'card outline is behind, not a layout child of Column'
qsw_assert_not_contains "$FOLDER" 'Qt.darker(Config.settingsBackground' 'expanded folder frame has no dark filled surface'
for fragment in 'normalBackground: Config.transparent' 'normalBorderColor: Config.transparent' 'width: navigationGroupFolder.expandedContentWidth' 'width: parent.width - navigationGroupFolder.childContentInset'; do
  qsw_assert_contains "$NAV" "$fragment" "$fragment"
done
echo 'Settings navigation folder card: transparent surfaces, active fill retained, animated collapse and bounded child width: OK'
