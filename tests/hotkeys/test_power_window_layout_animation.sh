#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
WINDOW="$ROOT/components/PowerWindow.qml"
HELPER="$ROOT/js/power/PowerWindowActions.js"
DASHBOARD_ANIMATION="$ROOT/js/dashboard/DashboardAnimation.js"

for file in "$WINDOW" "$HELPER" "$DASHBOARD_ANIMATION"; do
  [[ -s "$file" ]] || fail "Required Power Window file is missing: ${file#$ROOT/}"
done

qsw_assert_contains "$WINDOW" 'import "../js/dashboard/DashboardAnimation.js" as DashboardAnimation' 'Power Window reuses Dashboard animation helpers'
qsw_assert_contains "$WINDOW" 'Config.animationPowerWindowVisibilityStyle' 'Power Window uses its independent visibility style'
qsw_assert_not_contains "$WINDOW" 'Config.animationDashboardVisibilityStyle' 'Power Window does not share Dashboard visibility settings'
qsw_assert_contains "$WINDOW" 'Config.animationPowerWindowVisibilityDuration' 'Power Window uses its independent visibility duration'
qsw_assert_contains "$WINDOW" 'Config.animationPowerWindowVisibilityProfile' 'Power Window uses its independent easing profile'
qsw_assert_contains "$WINDOW" 'DashboardAnimation.geometryReady(' 'Animation waits for validated PanelWindow geometry'
qsw_assert_contains "$WINDOW" 'root.keepPanelDuringClose = true' 'Window remains rendered during the exit transition'
qsw_assert_contains "$WINDOW" 'if (root.open) return' 'A fast reopen cancels a pending close-timer release'
qsw_assert_contains "$WINDOW" 'if (!root.keepPanelDuringClose || !root.visibilityAnimationReady)' 'A panel reopening during its exit transition reverses from its current geometry'
qsw_assert_contains "$WINDOW" 'root.keepPanelDuringClose = false' 'Window is hidden after its exit transition'
qsw_assert_contains "$WINDOW" 'Behavior on x {' 'Panel animates horizontally'
qsw_assert_contains "$WINDOW" 'Behavior on y {' 'Panel animates vertically'
qsw_assert_contains "$WINDOW" 'Behavior on opacity {' 'Panel and backdrop support fade transitions'
qsw_assert_contains "$WINDOW" 'Math.min(root.visibilityAnimationDuration, 180)' 'The dim backdrop fades independently during slide transitions'
qsw_assert_contains "$WINDOW" 'mask: Region { item: root.layoutEditMode ? powerWindowEditInputRegion : (root.open ? inputSurface : null) }' 'Input capture is removed immediately when the window closes and scoped to the Smart Editing panel'
qsw_assert_contains "$WINDOW" 'focusable: root.open && !root.layoutEditMode' 'Keyboard focus is released as soon as closing begins or Smart Editing takes over'

qsw_assert_contains "$HELPER" 'return count <= 1 ? 1 : 2' 'One action uses one column; two-to-four actions use two columns'
qsw_assert_contains "$HELPER" 'return count === 1 || (count > 2 && count % 2 === 1 && itemIndex === count - 1)' 'A single action and the last odd action are centered'
qsw_assert_contains "$HELPER" 'return isCenteredGridItem(actionCount, index) && Number(actionCount) > 1 ? 2 : 1' 'Odd final action is centered by spanning both columns'
qsw_assert_contains "$HELPER" 'Math.min(280, width - 52)' 'A lone action has a bounded readable width'
qsw_assert_contains "$HELPER" 'return (count <= 2 ? 300 : (count <= 4 ? 410 : 480)) + (confirmationPending === true ? 60 : 0)' 'Panel height fits one through four actions and gives five actions a third row'
qsw_assert_contains "$WINDOW" 'id: panelScroll' 'Power Window content has a bounded scroll viewport for short screens'
qsw_assert_contains "$WINDOW" 'contentHeight: Math.max(panelScroll.height, panelContent.implicitHeight + 32)' 'Scrollable content height includes the full padded action and confirmation layout'
qsw_assert_contains "$WINDOW" 'interactive: contentHeight > height' 'Scrolling activates only when the complete content does not fit'
qsw_assert_contains "$WINDOW" 'ScrollBar.vertical: ScrollBar {' 'An accessible scrollbar is available when compact screens require scrolling'
qsw_assert_contains "$WINDOW" 'policy: panelScroll.contentHeight > panelScroll.height' 'Scrollbar visibility follows actual content overflow'
qsw_assert_contains "$WINDOW" 'width: Math.max(0, panelScroll.width - 32)' 'Scrollable content preserves the original inner horizontal padding'
qsw_assert_section_contains "$WINDOW" 'onOpenChanged:' 'Component.onCompleted:' 'panelScroll.contentY = 0' 'Every reopening resets the scroll position to the title and first action'
qsw_assert_contains "$WINDOW" 'function ensureContentItemVisible(item)' 'Keyboard-driven navigation can reveal content hidden by the compact viewport'
qsw_assert_contains "$WINDOW" 'item.mapToItem(panelScroll.contentItem, 0, 0)' 'Scroll targeting uses the content coordinate system rather than screen geometry'
qsw_assert_contains "$WINDOW" 'if (itemTop < viewportTop)' 'Selected items scroll upward when they leave the viewport'
qsw_assert_contains "$WINDOW" 'else if (itemBottom > viewportBottom)' 'Selected items scroll downward when they leave the viewport'
qsw_assert_contains "$WINDOW" 'panelScroll.contentY = Math.max(0, Math.min(maximumContentY, nextContentY))' 'Automatic scrolling remains clamped to Flickable bounds'
qsw_assert_contains "$WINDOW" 'function ensureActionVisible(index)' 'Power action selection has a dedicated reveal path'
qsw_assert_contains "$WINDOW" 'id: actionRepeater' 'Visible action delegates can be addressed by their current filtered index'
qsw_assert_contains "$WINDOW" 'root.ensureActionVisible(nextIndex)' 'Arrow-key navigation reveals the newly selected action'
qsw_assert_contains "$WINDOW" 'root.ensureActionVisible(root.selectedActionIndex)' 'An initially selected last-row action is revealed immediately'
qsw_assert_contains "$WINDOW" 'id: confirmationPanel' 'The destructive-action confirmation row has a stable scroll target'
qsw_assert_contains "$WINDOW" 'root.ensureContentItemVisible(confirmationPanel)' 'Opening confirmation automatically reveals its controls'

qsw_assert_contains "$WINDOW" 'if (root.pendingAction !== "") {' 'Confirmation state owns its keyboard behavior'
qsw_assert_contains "$WINDOW" 'root.executeAction(root.pendingAction)' 'Enter confirms from the keyboard'
qsw_assert_contains "$WINDOW" 'if (action.confirm && root.pendingAction !== action.id) return' 'Reboot and poweroff require explicit matching confirmation'
qsw_assert_contains "$WINDOW" 'enabled: root.pendingAction === ""' 'Action cards cannot start a second action while confirmation is pending'
qsw_assert_contains "$WINDOW" 'Accessible.name: modelData.title' 'Power actions expose accessible names'
qsw_assert_contains "$WINDOW" 'root.selectedActionIndex = -1' 'Window resets its selection when opening or the visible action list changes'
qsw_assert_section_not_contains "$WINDOW" 'id: panel' 'id: confirmationPanel' 'anchors.centerIn: parent' 'Panel position is animated from computed target geometry'

for file in "$WINDOW" "$HELPER"; do
  qsw_assert_delimiter_balance "$file" "Power Window delimiter balance: ${file#$ROOT/}"
done
printf 'Power Window count-aware responsive layout, independent whole-window transitions, focus and confirmation: PASS\n'
