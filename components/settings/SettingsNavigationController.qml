import QtQuick
import "../.." // Import Config/Settings singletons in this component's own QML scope.
import "../../js/settings/SettingsPageRegistry.js" as SettingsPageRegistry
import "../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../../js/settings/SettingsDirtyState.js" as SettingsDirtyState
import "../../js/utils/DragReorder.js" as DragReorder

// Owns stable page routing, sidebar order/labels, subtab metadata, dirty markers and reset dispatch.
// SettingsWidget remains the composition root and exposes this API to page/search/profile UI.
Item {
    id: root
    visible: false

    property var host: null
    property var settings: Settings
    property string currentPageId: "interface"
    property int currentPageSubTabIndex: 0

    // Stable page IDs, labels and non-core routes are owned by a dedicated
    // registry. User-customized labels/order remain in Config and profiles.
    readonly property var settingsTabDefinitions: SettingsPageRegistry.tabDefinitions()
    readonly property var settingsNavigationGroupDefinitions: SettingsPageRegistry.navigationGroupDefinitions()

    function defaultSettingsTabLabel(id) {
        var metadata = SettingsPageRegistry.pageMetadataForId(id)
        return metadata ? metadata.defaultLabel : "Настройки"
    }

    function settingsTabLabelForId(id) {
        var labels = Config.settingsTabLabels || ({})
        var label = labels[id] === undefined || labels[id] === null ? "" : String(labels[id]).trim()
        if (String(id) === "bar" && label === "Bar") label = ""
        return label || root.defaultSettingsTabLabel(id)
    }

    function settingsNavigationOrderNormalized() {
        // The hierarchical object is the only runtime representation. Legacy
        // flat arrays are accepted once by the settings-file migration layer.
        return SettingsPageRegistry.normalizeNavigationOrder(Config.settingsNavigationOrder)
    }

    function settingsNavigationGroupOrderNormalized() {
        return settingsNavigationOrderNormalized().groupOrder.slice()
    }

    function settingsNavigationPageIdsNormalized() {
        return SettingsPageRegistry.flattenNavigationOrder(settingsNavigationOrderNormalized())
    }

    readonly property var settingsNavigationItems: SettingsPageRegistry.navigationItemsForOrder(
        root.settingsNavigationPageIdsNormalized(), Config.settingsTabLabels || ({}))

    function isSettingsTabSelected(id) {
        return root.currentPageId === String(id)
    }

    // Subtabs use narrow selectors against the same cached sparse overrides
    // as sidebar indicators. Keep selectors explicit so unrelated sibling
    // categories do not light up together.
    function settingsSubTabChangeSpec(pageId, sub) {
        return SettingsSubTabScopes.changeSpec(pageId, sub)
    }

    function settingsSubTabHasChanges(pageId, sub) {
        var spec = root.settingsSubTabChangeSpec(pageId, sub)
        return spec !== null && settings.hasResetChanges("keys", spec)
    }

    // Launcher shares one save/reset profile scope, but sidebar dirty markers
    // must stay local to each child page instead of lighting every Launcher page.
    // Pages with horizontal subtabs aggregate only those exact subtab selectors.
    function launcherPageHasChanges(pageId) {
        var pageSubTabCounts = { launcher: 4, launcherSearch: 4, launcherActions: 3 }
        var subTabCount = pageSubTabCounts[String(pageId)]
        if (subTabCount !== undefined) {
            for (var sub = 0; sub < subTabCount; ++sub) {
                var subSpec = root.settingsSubTabChangeSpec(pageId, sub)
                if (subSpec !== null && settings.hasResetChanges("keys", subSpec))
                    return true
            }
            return false
        }

        var pageSpecs = {
            launcherTabs: { keys: ["launcherTabOrder", "launcherTabVisible", "launcherTabLabels", "launcherTabIcons"] },
            launcherProjects: { keys: ["launcherProjects"] },
            launcherAnimation: { keys: ["animationLauncherMorphDuration", "animationLauncherMorphProfile", "launcherEntranceStyle", "animationLauncherEntranceDuration", "animationLauncherEntranceProfile"] },
            launcherApplications: { keys: ["launcherFavoriteApps", "launcherHiddenApps"] }
        }
        var pageSpec = pageSpecs[String(pageId)]
        return pageSpec !== undefined && settings.hasResetChanges("keys", pageSpec)
    }

    // Use the cached sparse profile overrides to mark sections with changes.
    // This deliberately reuses hasResetChanges() so indicators do not trigger
    // their own full settings snapshot/diff calculations.
    function settingsTabHasChanges(id) {
        return SettingsDirtyState.settingsTabHasChanges(root, settings, id)
    }

    function selectSettingsTab(id) {
        var pageId = String(id || "")
        if (pageId !== "modules" && pageId !== "themes" && !SettingsPageRegistry.hasOtherPageId(pageId))
            return
        // The invoking navigation control already owns active focus (mouse,
        // keyboard or accessibility activation). Keep it there across the page
        // switch instead of sending focus to the invisible SettingsWidget root.
        root.currentPageId = pageId
    }

    function resetCurrentSettingsPage() {
        switch (root.currentPageId) {
        case "themes": settings.resetThemesSettings(); break
        case "time": settings.resetClockSettings(); break
        case "dashboard": settings.resetDashboardSettings(); break
        case "bar": settings.resetBarSettingsPage("barGeneral"); break
        case "barApplications": settings.resetBarSettingsPage("barApplications"); break
        case "barKeyboard": settings.resetBarSettingsPage("barKeyboard"); break
        case "barUpdates": settings.resetBarSettingsPage("barUpdates"); break
        case "barGmail": settings.resetBarSettingsPage("barGmail"); break
        case "barTray": settings.resetBarSettingsPage("barTray"); break
        case "barWidgets": settings.resetBarSettingsPage("barWidgets"); break
        case "interface": settings.resetGeneralSettings(); break
        case "hotkeys": settings.resetHotkeysSettings(); break
        case "powerWindow": settings.resetPowerWindowSettings(); break
        case "timers": settings.resetTimerSettings(); break
        case "player": settings.resetPlayerSettings(); break
        case "weather": settings.resetWeatherSettings(); break
        case "cava": settings.resetCavaSettings(); break
        case "cpuRam": settings.resetCpuSettings(); break
        case "network": settings.resetNetworkSettings(); break
        case "volume": settings.resetVolumeSettings(); break
        case "osd": settings.resetOsdSettings(); break
        case "calendar": settings.resetCalendarSettings(); break
        case "settingsWindow": settings.resetSettingsWindow(); break
        case "mopidy": settings.resetMopidySettings(); break
        case "launcher":
        case "launcherSearch":
        case "launcherTabs":
        case "launcherProjects":
        case "launcherActions":
        case "launcherAnimation":
        case "launcherApplications": settings.resetLauncherSettings(); break
        case "notificationsDnd":
        case "notifications": settings.resetNotificationsSettings(); break
        }
    }

    function setSettingsTabLabel(id, value) {
        if (root.defaultSettingsTabLabel(id) === "Настройки" && id !== "settingsWindow") return
        var labels = Object.assign({}, Config.settingsTabLabels || ({}))
        var label = String(value === undefined || value === null ? "" : value).trim().slice(0, 32)
        labels[id] = label || root.defaultSettingsTabLabel(id)
        Config.settingsTabLabels = labels
        root.settings.save()
    }

    // Page ordering and folder membership are scoped to the user's hierarchical
    // navigation order. Stable page IDs/routes remain canonical in the registry.
    function settingsTabCanMoveWithinGroup(groupId, id, delta) {
        var pageId = String(id)
        var targetGroupId = String(groupId)
        var step = Number(delta)
        if (step !== -1 && step !== 1)
            return false
        var order = root.settingsNavigationOrderNormalized()
        if (SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, pageId) !== targetGroupId)
            return false
        var pageOrder = order.pagesByGroup[targetGroupId] || []
        var from = pageOrder.indexOf(pageId)
        var to = from + step
        return from >= 0 && to >= 0 && to < pageOrder.length && to !== from
    }

    function settingsTabCanMove(id, delta) {
        var pageId = String(id)
        var order = root.settingsNavigationOrderNormalized()
        return root.settingsTabCanMoveWithinGroup(
            SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, pageId), pageId, delta)
    }

    function moveSettingsTabWithinGroupTo(groupId, id, toIndex) {
        var pageId = String(id)
        var targetGroupId = String(groupId)
        var order = root.settingsNavigationOrderNormalized()
        if (SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, pageId) !== targetGroupId)
            return false
        var pageOrder = (order.pagesByGroup[targetGroupId] || []).slice()
        var fromIndex = pageOrder.indexOf(pageId)
        var destination = Number(toIndex)
        if (fromIndex < 0 || !isFinite(destination) || Math.floor(destination) !== destination
                || destination < 0 || destination >= pageOrder.length || fromIndex === destination)
            return false
        order.pagesByGroup[targetGroupId] = DragReorder.move(pageOrder, fromIndex, destination)
        Config.settingsNavigationOrder = SettingsPageRegistry.normalizeNavigationOrder(order)
        root.settings.save()
        return true
    }

    function moveSettingsTabWithinGroup(groupId, id, delta) {
        var pageId = String(id)
        var targetGroupId = String(groupId)
        if (!root.settingsTabCanMoveWithinGroup(targetGroupId, pageId, delta)) return false
        var order = root.settingsNavigationOrderNormalized()
        if (SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, pageId) !== targetGroupId)
            return false
        var pageOrder = (order.pagesByGroup[targetGroupId] || []).slice()
        var from = pageOrder.indexOf(pageId)
        var destination = from + Number(delta)
        if (from < 0 || destination < 0 || destination >= pageOrder.length || destination === from)
            return false
        order.pagesByGroup[targetGroupId] = DragReorder.move(pageOrder, from, destination)
        Config.settingsNavigationOrder = SettingsPageRegistry.normalizeNavigationOrder(order)
        root.settings.save()
        return true
    }

    function moveSettingsTab(id, delta) {
        var pageId = String(id)
        var order = root.settingsNavigationOrderNormalized()
        root.moveSettingsTabWithinGroup(
            SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, pageId), pageId, delta)
    }

    function moveSettingsTabToGroup(id, targetGroupId, toIndex) {
        var pageId = String(id)
        var destinationGroupId = String(targetGroupId)
        var order = root.settingsNavigationOrderNormalized()
        if (!SettingsPageRegistry.pageMetadataForId(pageId)
                || !order.pagesByGroup.hasOwnProperty(destinationGroupId))
            return false

        var sourceGroupId = SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, pageId)
        if (sourceGroupId === destinationGroupId)
            return root.moveSettingsTabWithinGroupTo(sourceGroupId, pageId, toIndex)

        var targetPages = (order.pagesByGroup[destinationGroupId] || []).slice()
        var sourceIsStandalone = sourceGroupId === "standalone:" + pageId
        if (sourceIsStandalone) {
            var standaloneIndex = order.standalonePages.indexOf(pageId)
            if (standaloneIndex < 0) return false
            order.standalonePages.splice(standaloneIndex, 1)
        } else {
            var sourcePages = (order.pagesByGroup[sourceGroupId] || []).slice()
            var sourceIndex = sourcePages.indexOf(pageId)
            if (sourceIndex < 0) return false
            sourcePages.splice(sourceIndex, 1)
            order.pagesByGroup[sourceGroupId] = sourcePages
        }

        var destination = Number(toIndex)
        if (!isFinite(destination) || Math.floor(destination) !== destination)
            return false
        destination = Math.max(0, Math.min(targetPages.length, destination))
        targetPages.splice(destination, 0, pageId)
        order.pagesByGroup[destinationGroupId] = targetPages
        Config.settingsNavigationOrder = SettingsPageRegistry.normalizeNavigationOrder(order)
        root.settings.save()
        return true
    }

    // A page can leave its folder and become a top-level standalone tab. The
    // stable page ID, custom label and all page-specific settings are retained.
    function moveSettingsTabToStandalone(id) {
        var pageId = String(id)
        if (!SettingsPageRegistry.pageMetadataForId(pageId)) return false
        var order = root.settingsNavigationOrderNormalized()
        var sourceGroupId = SettingsPageRegistry.navigationGroupIdForTabIdInOrder(order, pageId)
        if (sourceGroupId === "standalone:" + pageId) return false
        var sourcePages = (order.pagesByGroup[sourceGroupId] || []).slice()
        var sourceIndex = sourcePages.indexOf(pageId)
        if (sourceIndex < 0) return false
        sourcePages.splice(sourceIndex, 1)
        order.pagesByGroup[sourceGroupId] = sourcePages
        if (order.standalonePages.indexOf(pageId) < 0)
            order.standalonePages.push(pageId)
        Config.settingsNavigationOrder = SettingsPageRegistry.normalizeNavigationOrder(order)
        root.settings.save()
        return true
    }

    function moveSettingsTabToStandaloneAt(id, targetPageId, afterTarget) {
        var movedOrder = SettingsPageRegistry.movePageToStandaloneRelativeTo(
            root.settingsNavigationOrderNormalized(), id, targetPageId, afterTarget === true)
        if (!movedOrder)
            return false
        Config.settingsNavigationOrder = movedOrder
        root.settings.save()
        return true
    }

    // Reorder the unified top-level standalone list using the same final-index
    // semantics as ordinary folder lists and the shared DragReorder helper.
    function moveSettingsTabWithinStandaloneTo(id, toIndex) {
        var movedOrder = SettingsPageRegistry.moveStandalonePageToIndex(
            root.settingsNavigationOrderNormalized(), id, toIndex)
        if (!movedOrder)
            return false
        Config.settingsNavigationOrder = movedOrder
        root.settings.save()
        return true
    }

    function settingsNavigationGroupCanMove(id, delta) {
        var step = Number(delta)
        if (step !== -1 && step !== 1)
            return false
        var groupOrder = root.settingsNavigationGroupOrderNormalized()
        var from = groupOrder.indexOf(String(id))
        var to = from + step
        return from >= 0 && to >= 0 && to < groupOrder.length && to !== from
    }

    function moveSettingsNavigationGroupTo(id, toIndex) {
        var groupId = String(id)
        var order = root.settingsNavigationOrderNormalized()
        var groupOrder = order.groupOrder.slice()
        var fromIndex = groupOrder.indexOf(groupId)
        var destination = Number(toIndex)
        if (fromIndex < 0 || !isFinite(destination) || Math.floor(destination) !== destination
                || destination < 0 || destination >= groupOrder.length || fromIndex === destination)
            return false
        order.groupOrder = DragReorder.move(groupOrder, fromIndex, destination)
        Config.settingsNavigationOrder = SettingsPageRegistry.normalizeNavigationOrder(order)
        root.settings.save()
        return true
    }

    function moveSettingsNavigationGroup(id, delta) {
        if (!root.settingsNavigationGroupCanMove(id, delta)) return false
        var order = root.settingsNavigationOrderNormalized()
        var groupOrder = order.groupOrder.slice()
        var from = groupOrder.indexOf(String(id))
        var destination = from + Number(delta)
        if (from < 0 || destination < 0 || destination >= groupOrder.length || destination === from)
            return false
        order.groupOrder = DragReorder.move(groupOrder, from, destination)
        Config.settingsNavigationOrder = SettingsPageRegistry.normalizeNavigationOrder(order)
        root.settings.save()
        return true
    }

    readonly property string currentPageTitle: {
        var main = root.settingsTabLabelForId(root.currentPageId) || "Настройки"
        var subtabs = root.currentPageSubTabs
        var sub = subtabs[root.currentPageSubTabIndex] || ""
        return (main + (sub ? " · " + sub : "")).toLocaleUpperCase()
    }

    readonly property var currentPageSubTabs: SettingsPageRegistry.subtabsForPageId(
        root.currentPageId)

    Connections {
        target: Config
        function onSettingsTabLabelsChanged() { if (root.host) Qt.callLater(root.host.rebuildSettingsSearchIndex) }
    }

    onCurrentPageIdChanged: {
        if (root.host) root.host.resetSettingsPageScroll()
        root.currentPageSubTabIndex = 0
    }

}
