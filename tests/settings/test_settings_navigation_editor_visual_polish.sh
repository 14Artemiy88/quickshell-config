#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"
BUTTON="$ROOT/components/settings/primitives/SettingsButton.qml"
GROUP="$ROOT/components/settings/primitives/SettingsGroup.qml"

source "$ROOT/tests/lib/assertions.sh"
qsw_assert_before "$WINDOW" 'heading: "Порядок рамок"' 'text: "Вкладки панели настроек"' 'Frame order precedes page editor section'
qsw_assert_section_contains "$WINDOW" 'heading: "Порядок рамок"' 'text: "Вкладки панели настроек"' 'DragReorderHandle {' 'Frame order uses shared drag handle'
qsw_assert_section_contains "$WINDOW" 'heading: "Порядок рамок"' 'text: "Вкладки панели настроек"' 'dropIndicatorHost:' 'Frame order hosts insertion indicator'
qsw_assert_section_contains "$WINDOW" 'heading: "Порядок рамок"' 'text: "Вкладки панели настроек"' 'listRepeater:' 'Frame order binds reorder list'
qsw_assert_section_contains "$WINDOW" 'heading: "Порядок рамок"' 'text: "Вкладки панели настроек"' 'property Item reorderTargetItem:' 'Frame order exposes row drop target'
qsw_assert_section_not_contains "$WINDOW" 'heading: "Порядок рамок"' 'text: "Вкладки панели настроек"' 'iconText: "[↑↓]"' 'Frame order no longer uses arrows'
qsw_assert_section_contains "$WINDOW" 'heading: "Порядок рамок"' 'text: "Вкладки панели настроек"' 'handleWidth: width < 220 ? 24 : 26' 'Frame order uses compact handle slot'
qsw_assert_section_contains "$WINDOW" 'heading: "Порядок рамок"' 'text: "Вкладки панели настроек"' 'Behavior on y' 'Frame order animates row reflow'
qsw_assert_section_contains "$WINDOW" 'text: "Вкладки панели настроек"' 'visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1' 'DragReorderHandle {' 'Page editor uses shared drag handle'
qsw_assert_section_contains "$WINDOW" 'text: "Вкладки панели настроек"' 'visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1' 'dropIndicatorHost:' 'Page editor hosts insertion indicator'
qsw_assert_section_contains "$WINDOW" 'text: "Вкладки панели настроек"' 'visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1' 'listRepeater:' 'Page editor binds reorder list'
qsw_assert_section_contains "$WINDOW" 'text: "Вкладки панели настроек"' 'visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1' 'property Item reorderTargetItem:' 'Page editor exposes row drop target'
qsw_assert_section_not_contains "$WINDOW" 'text: "Вкладки панели настроек"' 'visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1' 'iconText: "[↑↓]"' 'Page editor no longer uses arrows'
qsw_assert_section_contains "$WINDOW" 'text: "Вкладки панели настроек"' 'visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1' 'handleWidth: width < 220 ? 24 : 26' 'Page editor uses compact handle slot'
qsw_assert_section_contains "$WINDOW" 'text: "Вкладки панели настроек"' 'visible: host && host.currentPageId === "settingsWindow" && host.currentPageSubTabIndex === 1' 'Behavior on y' 'Page editor animates row reflow'
qsw_assert_contains "$BUTTON" 'property color outlineColor: Config.baseColor' 'SettingsButton uses standard frame color'
qsw_assert_contains "$BUTTON" 'root.activeFocus || root.emphasized || (root.borderOnHover && mouse.containsMouse)' 'Keyboard focus and hover emphasize outline'
qsw_assert_contains "$BUTTON" 'Math.max(2, root.borderWidth)' 'Focused action uses stronger border'
qsw_assert_contains "$BUTTON" 'border.width: !root.borderEnabled ? 0' 'Per-button border opt-out remains available'
qsw_assert_contains "$BUTTON" 'Config.buttonBordersEnabled ? root.borderWidth : 0' 'Global button border toggle controls idle border'
qsw_assert_contains "$BUTTON" 'root.forceActiveFocus(Qt.MouseFocusReason)' 'Mouse activation gives action focus'
qsw_assert_contains "$GROUP" 'property color backgroundColor: Config.transparent' 'Navigation frames remain transparent'
qsw_assert_contains "$GROUP" 'border.color: root.borderColor' 'Navigation frame outline remains intact'
qsw_assert_contains "$WINDOW" 'heading: "Порядок рамок"' 'Frame order remains a separate group'
qsw_assert_contains "$WINDOW" 'delegate: SettingsGroup {' 'Each page group uses framed SettingsGroup'
qsw_assert_contains "$WINDOW" 'heading: groupData.label' 'Page group frame uses group label'
qsw_assert_contains "$WINDOW" 'listRepeater: settingsNavigationGroupsOrderRepeater' 'Frame-order drag binds correct repeater'
qsw_assert_not_contains "$WINDOW" 'interactionEnabled: !settingsGroupOrderRow.modelData.standalone' 'Standalone top-level tabs must not disable the drag handle'
qsw_assert_contains "$WINDOW" 'settingsWindowColumn.host.moveSettingsNavigationGroupTo(' 'Standalone top-level rows commit through the mixed folder/tab order'
qsw_assert_contains "$WINDOW" 'dropIndicatorHost: settingsNavigationGroupOrderFrame' 'Frame-order indicator stays inside its frame'
qsw_assert_contains "$WINDOW" 'listRepeater: settingsNavigationPagesOrderRepeater' 'Page-order drag binds correct repeater'
qsw_assert_contains "$WINDOW" 'dropIndicatorHost: settingsNavigationPageGroup' 'Page-order indicator stays inside its page frame'
echo 'Settings navigation editor visual polish: shared drag handles, framed insertion indicators and animated row reflow: OK'

echo 'settings navigation editor visual polish: OK'
