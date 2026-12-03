#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
component="$ROOT/components/primitives/DragReorderHandle.qml"
for token in \
    'property Item dropIndicatorHost: null' 'root.dropIndicatorHost !== null' \
    'var pointer = host.mapFromItem(null, sceneX, sceneY)' 'candidate.mapToItem(root.dropIndicatorHost, 0, 0)' \
    'parent: root.dropIndicatorHost' 'x: root.dropIndicatorX' 'y: root.dropIndicatorY' \
    'width: root.dropIndicatorWidth' 'visible: dragHandler.active && root.dragSourceIndex >= 0' \
    'Behavior on y' 'NumberAnimation { duration: 160; easing.type: Easing.OutCubic }' \
    'root.setDropTarget(root.itemIndex, false)' \
    'root.updateDropTargetAfterMovement(centroid.scenePosition.x, centroid.scenePosition.y)' \
    'pointerInsideSourceRow(sceneX, sceneY)' 'root.dragPointerLeftSourceRow = true' \
    'function insertionSlotGeometry(destination)' 'var spacing = root.listLayoutSpacing()' \
    'root.insertionSlotGeometry(destination)' 'y: centerY - 1' 'var layout = list ? list.parent : null'; do
    qsw_assert_contains "$component" "$token" 'drop indicator uses shared slot coordinates'
done
for obsolete in root.dropTargetItem root.dropAfter bestAfter; do qsw_assert_not_contains "$component" "$obsolete" 'obsolete row-half indicator state is removed'; done
while IFS='|' read -r relative targets hosts; do
    IFS=',' read -r -a target_ids <<< "$targets"
    IFS=',' read -r -a host_ids <<< "$hosts"
    file="$ROOT/$relative"
    for target_id in "${target_ids[@]}"; do qsw_assert_contains "$file" "property Item reorderTargetItem: $target_id" "$relative declares explicit target $target_id"; done
    for host_id in "${host_ids[@]}"; do
        qsw_assert_contains "$file" "id: $host_id" "$relative declares overlay host $host_id"
        qsw_assert_contains "$file" "dropIndicatorHost: $host_id" "$relative routes handle to $host_id"
    done
done <<'MAP'
components/settings/sections/SettingsLauncherSection.qml|launcherTabRow,projectSettingsCard,customActionCard|launcherTabsSettingsGroup,launcherProjectsSettingsGroup,launcherActionsSettingsGroup
components/settings/sections/SettingsPlayerSection.qml|playerPriorityRow|playerPrioritySettingsGroup
components/settings/sections/SettingsTimersSection.qml|timerIconOrderRow,timerOptionsActionIconRow|timerIconOrderSettingsGroup,timerOptionsActionIconSettingsGroup
components/settings/sections/SettingsDashboardSection.qml|cardSettings|dashboardCardsSettingsGroup
components/settings/sections/mopidy/SettingsMopidyIconsSection.qml|mopidyTopIconOrderRow|mopidyTopIconOrderSettingsGroup
MAP
qsw_assert_not_contains "$component" 'readonly property Item dropIndicatorHost:' 'derived readonly host is not used as the public host'
qsw_assert_contains "$component" 'parent: root.dropIndicatorHost ? root.dropIndicatorHost : root'
qsw_assert_not_contains "$component" 'id: sourceDropHighlight'
qsw_assert_contains "$component" 'id: dropIndicator'
for token in 'height: root.dropIndicatorHeight' 'radius: root.dropIndicatorRadius' 'color: root.dropIndicatorFill' 'border.width: root.dropIndicatorBorderWidth' 'Behavior on height' 'Behavior on radius' 'Behavior on color' 'Behavior on border.width' 'ColorAnimation { duration: 160; easing.type: Easing.OutCubic }' 'root.dropTargetKind = "source"' 'root.dropTargetKind = "slot"'; do
    qsw_assert_contains "$component" "$token"
done
settings_group="$ROOT/components/settings/primitives/SettingsGroup.qml"
qsw_assert_contains "$settings_group" $'\nItem {\n    id: root' 'SettingsGroup overlay host remains a plain Item'
qsw_assert_contains "$settings_group" 'default property alias contentData: contentColumn.data'
qsw_assert_not_contains "$component" 'root.dropSlotHysteresis' 'pointer target is independent of approach history'
printf 'Drag reorder gap-centered indicator geometry and overlay-host alignment: OK\n'
