import QtQuick
import QtQuick.Controls
import "../.."
import "primitives"
import "../../js/settings/SettingsPageRegistry.js" as SettingsPageRegistry
import "../../js/settings/SettingsSchema.js" as SettingsSchema

Item {
    id: root
    objectName: "quickshellSettingsWidget"

    function wheelDelta(wheel, step) {
        var direction = wheel.angleDelta.y > 0 ? 1 : -1
        var multiplier = (wheel.modifiers & Qt.ShiftModifier) ? 10 : 1
        return direction * step * multiplier
    }
    property var settings: Settings
    property bool settingsMoveMode: false
    property bool settingsActive: false
    property bool settingsSearchTemporarilyVisible: false
    readonly property bool settingsSearchVisible: Config.settingsSearchVisible || root.settingsSearchTemporarilyVisible
    // The settings surface is cached by AnimatedVisibility and stays alive
    // while hidden. Poll the canonical profile diff only while the window is
    // actually open, so edits from every page can refresh shared actions even
    // when QML does not propagate a dependency through the imported snapshot JS.
    property bool profileDirtyMonitoringEnabled: false
    property bool settingsNavigationReady: false
    property alias profileController: settingsProfileController
    readonly property bool quickSaveProfileAvailable: profileController.canSaveScope("all")
    readonly property bool hotkeyCaptureActive: settingsPageContent && settingsPageContent.hotkeyCaptureActive
    property string hotkeyBackendStatus: ""
    property string hotkeyBackendStatusState: ""
    property var hotkeyActionBackendStates: ({})
    readonly property string currentPageSaveScope: SettingsPageRegistry.saveScopeForPageId(
        root.currentPageId, root.currentPageSubTabIndex)
    readonly property bool quickSavePageAvailable: profileController.canSaveScope(root.currentPageSaveScope)
    readonly property bool currentPageResetAvailable: root.currentPageId !== "general" && profileController.canResetScope(root.currentPageSaveScope)
    // Search state is owned by a dedicated controller; aliases keep the
    // existing SettingsWidget-facing API used by the search UI.
    property alias settingsSearchIndex: settingsSearchController.settingsSearchIndex
    property alias settingsSearchResults: settingsSearchController.settingsSearchResults
    property alias settingsSearchQuery: settingsSearchController.settingsSearchQuery
    signal layoutEditRequested()
    signal settingsMoveRequested()
    signal closeRequested()
    clip: true

    Timer {
        id: profileDirtyStateRefresh
        interval: 350
        repeat: true
        running: root.profileDirtyMonitoringEnabled && root.settings && root.settings.loaded
        onTriggered: {
            if (root.settings && typeof root.settings.refreshResetOverridesNow === "function")
                root.settings.refreshResetOverridesNow()
        }
    }

    onSettingsActiveChanged: {
        if (!root.settingsActive)
            root.endSettingsSearchSession()
    }

    onProfileDirtyMonitoringEnabledChanged: {
        if (root.profileDirtyMonitoringEnabled) {
            Qt.callLater(function() {
                if (root.settings && typeof root.settings.refreshResetOverridesNow === "function")
                    root.settings.refreshResetOverridesNow()
            })
        }
    }

    SettingsProfileController {
        id: settingsProfileController
        settings: root.settings
    }

    SettingsSearchController {
        id: settingsSearchController
        host: root
        searchRoot: root
    }

    function clearSettingsFocus() {
        root.forceActiveFocus()
    }

    // Ctrl+F may temporarily reveal the search field without changing the
    // user's persistent Settings Window preference. Repeated activation only
    // restores focus; it never replaces or clears an existing query.
    function openSettingsSearch() {
        if (!root.settingsActive || root.hotkeyCaptureActive)
            return false
        if (!Config.settingsSearchVisible)
            root.settingsSearchTemporarilyVisible = true
        Qt.callLater(function() {
            if (!root.settingsActive || !root.settingsSearchVisible || !settingsNavigation)
                return
            var input = settingsNavigation.searchInput
            if (input)
                input.forceActiveFocus(Qt.ShortcutFocusReason)
        })
        return true
    }

    // A temporarily revealed field stays available while it contains a query,
    // or while it still owns focus after the query has been cleared.
    function finishTemporarySettingsSearchIfIdle() {
        if (!root.settingsSearchTemporarilyVisible)
            return false
        if (String(root.settingsSearchQuery || "").trim().length > 0)
            return false
        var input = settingsNavigation ? settingsNavigation.searchInput : null
        if (input && input.activeFocus)
            return false
        root.settingsSearchTemporarilyVisible = false
        return true
    }

    // Search is scoped to one Settings window session. Closing Settings clears
    // query/highlights even when the search row is persistently enabled.
    function endSettingsSearchSession() {
        var input = settingsNavigation ? settingsNavigation.searchInput : null
        if (input) {
            input.text = ""
            input.focus = false
        }
        settingsSearchController.updateSettingsSearchResults("")
        settingsSearchController.settingsSearchActiveMatchId = ""
        root.settingsSearchTemporarilyVisible = false
    }

    function resetSettingsPageScroll() {
        if (settingsPageContent) settingsPageContent.resetScroll()
    }

    function requestTotalResetConfirmation() {
        if (!root.profileController || !root.profileController.hasActiveProfile
                || !root.profileController.canResetScope("all"))
            return false
        totalResetConfirmation.open()
        return true
    }

    function performTotalReset() {
        if (!root.settings || !root.profileController || !root.profileController.hasActiveProfile)
            return false
        var reset = root.settings.resetAllSettings()
        if (!reset) return false
        return true
    }

    function openWeatherSettings() {
        root.expandSettingsNavigationGroupForPage("weather")
        root.currentPageId = "weather"
        // Provider and coordinate controls live in the General weather subtab.
        // Select that exact subtab even when Settings was already open elsewhere.
        root.currentPageSubTabIndex = 0
        Qt.callLater(function() {
            if (root.currentPageId !== "weather" || root.currentPageSubTabIndex !== 0)
                return
            root.resetSettingsPageScroll()
            root.focusSettingsNavigationPage("weather")
        })
    }

    // Background click catcher. It stays behind the settings content,
    // so controls and tabs keep receiving their own mouse events.
    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.LeftButton
        onClicked: root.clearSettingsFocus()
    }

    SettingsNavigationController {
        id: settingsNavigationController
        host: root
        settings: root.settings
    }

    property alias currentPageId: settingsNavigationController.currentPageId
    property alias currentPageSubTabIndex: settingsNavigationController.currentPageSubTabIndex
    readonly property var settingsTabDefinitions: settingsNavigationController.settingsTabDefinitions
    readonly property var settingsNavigationItems: settingsNavigationController.settingsNavigationItems
    readonly property var settingsNavigationGroups: SettingsPageRegistry.navigationGroupsForOrder(
        settingsNavigationController.settingsNavigationOrderNormalized(), Config.settingsTabLabels || ({}))
    // A combined standalone list is used only by the order editor. The visible
    // sidebar still receives independent top-level tabs from settingsNavigationGroups.
    readonly property var settingsNavigationEditorGroups: SettingsPageRegistry.navigationEditorGroupsForOrder(
        settingsNavigationController.settingsNavigationOrderNormalized(), Config.settingsTabLabels || ({}))
    readonly property var collapsedSettingsNavigationGroups: Config.settingsNavigationCollapsedGroups || ({ appearance: false, modules: false, dashboard: false, launcher: false, bar: false, notifications: false, general: false })
    readonly property var currentPageSubTabs: settingsNavigationController.currentPageSubTabs
    readonly property string currentPageTitle: settingsNavigationController.currentPageTitle

    function defaultSettingsTabLabel(id) { return settingsNavigationController.defaultSettingsTabLabel(id) }
    function settingsTabLabelForId(id) { return settingsNavigationController.settingsTabLabelForId(id) }
    function settingsNavigationOrderNormalized() { return settingsNavigationController.settingsNavigationOrderNormalized() }
    function settingsNavigationGroupOrderNormalized() { return settingsNavigationController.settingsNavigationGroupOrderNormalized() }
    function isSettingsTabSelected(id) { return settingsNavigationController.isSettingsTabSelected(id) }
    function settingsSubTabChangeSpec(pageId, sub) { return settingsNavigationController.settingsSubTabChangeSpec(pageId, sub) }
    function settingsSubTabHasChanges(pageId, sub) { return settingsNavigationController.settingsSubTabHasChanges(pageId, sub) }
    function settingsTabHasChanges(id) { return settingsNavigationController.settingsTabHasChanges(id) }
    function selectSettingsTab(id) {
        root.expandSettingsNavigationGroupForPage(id)
        return settingsNavigationController.selectSettingsTab(id)
    }
    function resetCurrentSettingsPage() { return settingsNavigationController.resetCurrentSettingsPage() }
    function setSettingsTabLabel(id, value) { return settingsNavigationController.setSettingsTabLabel(id, value) }
    function moveSettingsTab(id, delta) { return settingsNavigationController.moveSettingsTab(id, delta) }
    function settingsTabCanMove(id, delta) { return settingsNavigationController.settingsTabCanMove(id, delta) }
    function moveSettingsTabWithinGroup(groupId, id, delta) { return settingsNavigationController.moveSettingsTabWithinGroup(groupId, id, delta) }
    function moveSettingsTabWithinGroupTo(groupId, id, toIndex) { return settingsNavigationController.moveSettingsTabWithinGroupTo(groupId, id, toIndex) }
    function moveSettingsTabToGroup(id, targetGroupId, toIndex) { return settingsNavigationController.moveSettingsTabToGroup(id, targetGroupId, toIndex) }
    function moveSettingsTabToStandalone(id) { return settingsNavigationController.moveSettingsTabToStandalone(id) }
    function moveSettingsTabToStandaloneAt(id, targetPageId, afterTarget) { return settingsNavigationController.moveSettingsTabToStandaloneAt(id, targetPageId, afterTarget) }
    function moveSettingsTabWithinStandaloneTo(id, toIndex) { return settingsNavigationController.moveSettingsTabWithinStandaloneTo(id, toIndex) }
    function settingsTabCanMoveWithinGroup(groupId, id, delta) { return settingsNavigationController.settingsTabCanMoveWithinGroup(groupId, id, delta) }
    function settingsNavigationGroupCanMove(id, delta) { return settingsNavigationController.settingsNavigationGroupCanMove(id, delta) }
    function moveSettingsNavigationGroup(id, delta) { return settingsNavigationController.moveSettingsNavigationGroup(id, delta) }
    function moveSettingsNavigationGroupTo(id, toIndex) { return settingsNavigationController.moveSettingsNavigationGroupTo(id, toIndex) }

    function settingsNavigationGroupCollapsed(id) {
        return collapsedSettingsNavigationGroups[String(id)] === true
    }

    function settingsNavigationGroupHasCurrentPage(id) {
        var groups = root.settingsNavigationGroups
        for (var i = 0; i < groups.length; ++i) {
            if (groups[i].id !== String(id)) continue
            for (var j = 0; j < groups[i].items.length; ++j) {
                if (groups[i].items[j].id === root.currentPageId)
                    return true
            }
        }
        return false
    }

    function focusAdjacentSettingsNavigationItem(currentItem, forward) {
        if (!currentItem || typeof currentItem.nextItemInFocusChain !== "function")
            return false
        var candidate = currentItem.nextItemInFocusChain(forward === true)
        var visited = 0
        while (candidate && candidate !== currentItem && visited < 256) {
            if (candidate.settingsNavigationFocusTarget === true
                    && candidate.visible !== false && candidate.enabled !== false
                    && typeof candidate.forceActiveFocus === "function") {
                candidate.forceActiveFocus(Qt.TabFocusReason)
                if (root.settingsNavigation && root.settingsNavigation.ensureNavigationItemVisible)
                    root.settingsNavigation.ensureNavigationItemVisible(candidate)
                return true
            }
            candidate = candidate.nextItemInFocusChain(forward === true)
            visited += 1
        }
        return false
    }

    function focusSettingsNavigationPage(pageId) {
        var targetId = String(pageId || "")
        if (!targetId || !root.settingsNavigation || !root.settingsNavigation.searchInput)
            return false
        var start = root.settingsNavigation.searchInput
        if (typeof start.nextItemInFocusChain !== "function")
            return false
        var candidate = start.nextItemInFocusChain(true)
        var visited = 0
        while (candidate && candidate !== start && visited < 256) {
            if (candidate.settingsNavigationFocusTarget === true
                    && candidate.settingsNavigationPageId === targetId
                    && candidate.visible !== false && candidate.enabled !== false
                    && typeof candidate.forceActiveFocus === "function") {
                candidate.forceActiveFocus(Qt.OtherFocusReason)
                if (root.settingsNavigation && root.settingsNavigation.ensureNavigationItemVisible)
                    root.settingsNavigation.ensureNavigationItemVisible(candidate)
                return true
            }
            candidate = candidate.nextItemInFocusChain(true)
            visited += 1
        }
        return false
    }

    function settingsNavigationGroupCurrentPageLabel(id) {
        var groups = root.settingsNavigationGroups
        for (var i = 0; i < groups.length; ++i) {
            if (groups[i].id !== String(id)) continue
            for (var j = 0; j < groups[i].items.length; ++j) {
                if (groups[i].items[j].id === root.currentPageId)
                    return String(groups[i].items[j].label || root.settingsTabLabelForId(root.currentPageId))
            }
        }
        return ""
    }

    function setSettingsNavigationCollapsedGroups(value) {
        Config.settingsNavigationCollapsedGroups = SettingsSchema.normalizeSettingsNavigationCollapsedGroups(
            value, Config.settingsNavigationCollapsedGroups)
        root.settings.save()
    }

    function restoreSettingsLastActivePage() {
        if (!root.settings || !root.settings.loaded)
            return false

        // Restore the selected page before enabling navigation side effects.
        // A selected page inside a collapsed group is valid and must stay there.
        root.settingsNavigationReady = false
        var savedPageId = String(Config.settingsLastActivePageId || "interface").trim()
        if (!SettingsPageRegistry.pageMetadataForId(savedPageId))
            savedPageId = "interface"
        root.currentPageId = savedPageId
        root.currentPageSubTabIndex = 0
        if (String(Config.settingsLastActivePageId || "") !== savedPageId) {
            Config.settingsLastActivePageId = savedPageId
            root.settings.save()
        }
        root.settingsNavigationReady = true
        return true
    }

    function persistCurrentSettingsPage() {
        if (!root.settingsNavigationReady)
            return
        var pageId = String(root.currentPageId || "")
        if (!SettingsPageRegistry.pageMetadataForId(pageId))
            return
        // An explicit page selection can reveal its destination group. This
        // handler is not used during restore, so collapsed state stays intact.
        root.expandSettingsNavigationGroupForPage(pageId)
        if (String(Config.settingsLastActivePageId || "") !== pageId) {
            Config.settingsLastActivePageId = pageId
            root.settings.save()
        }
    }

    function toggleSettingsNavigationGroup(id) {
        var key = String(id || "")
        // The folder primitive is shared by every multi-page navigation group.
        // Validate against the canonical registry instead of maintaining a
        // second, incomplete allowlist here.
        if (!SettingsPageRegistry.navigationGroupForId(key)) return
        var next = Object.assign({}, root.collapsedSettingsNavigationGroups || ({}))
        next[key] = !root.settingsNavigationGroupCollapsed(key)
        root.setSettingsNavigationCollapsedGroups(next)
    }

    function expandSettingsNavigationGroupForPage(pageId) {
        var groupId = SettingsPageRegistry.navigationGroupIdForTabIdInOrder(
            root.settingsNavigationOrderNormalized(), pageId)
        if (root.settingsNavigationGroupCollapsed(groupId)) {
            var next = Object.assign({}, root.collapsedSettingsNavigationGroups || ({}))
            next[groupId] = false
            root.setSettingsNavigationCollapsedGroups(next)
        }
    }

    function rebuildSettingsSearchIndex() {
        settingsSearchController.rebuildSettingsSearchIndex()
    }

    function clearSettingsSearchQuery() {
        settingsNavigation.searchInput.text = ""
        root.updateSettingsSearchResults("")
    }

    function updateSettingsSearchResults(query) {
        settingsSearchController.updateSettingsSearchResults(query)
    }

    function openSettingsSearchResult(entry) {
        settingsSearchController.openSettingsSearchResult(entry)
    }

    function settingsSearchPageHasMatches(pageId) {
        return settingsSearchController.settingsSearchPageHasMatches(pageId)
    }

    function settingsSearchPageMatchCount(pageId) {
        return settingsSearchController.settingsSearchPageMatchCount(pageId)
    }

    function settingsSearchNavigationGroupHasMatches(groupId) {
        return settingsSearchController.settingsSearchNavigationGroupHasMatches(groupId)
    }

    function settingsSearchNavigationGroupMatchCount(groupId) {
        return settingsSearchController.settingsSearchNavigationGroupMatchCount(groupId)
    }

    function settingsSearchSubTabHasMatches(pageId, subTabIndex) {
        return settingsSearchController.settingsSearchSubTabHasMatches(pageId, subTabIndex)
    }

    function settingsSearchSubTabMatchCount(pageId, subTabIndex) {
        return settingsSearchController.settingsSearchSubTabMatchCount(pageId, subTabIndex)
    }

    function settingsSearchPageMatchHint(pageId) {
        return settingsSearchController.settingsSearchPageMatchHint(pageId)
    }

    function settingsSearchNavigationGroupMatchHint(groupId) {
        return settingsSearchController.settingsSearchNavigationGroupMatchHint(groupId)
    }

    function settingsSearchSubTabMatchHint(pageId, subTabIndex) {
        return settingsSearchController.settingsSearchSubTabMatchHint(pageId, subTabIndex)
    }

    function handleSettingsSearchKey(event) {
        settingsSearchController.handleSettingsSearchKey(event)
    }

    function cycleSettingsSearchMatch(direction) {
        return settingsSearchController.cycleSettingsSearchMatch(direction)
    }

    Connections {
        target: root.settings
        function onLoadedChanged() {
            if (root.settings.loaded && !root.settingsNavigationReady)
                root.restoreSettingsLastActivePage()
        }
    }

    Component.onCompleted: {
        settingsSearchController.searchInput = settingsNavigation.searchInput
        root.restoreSettingsLastActivePage()
        Qt.callLater(root.rebuildSettingsSearchIndex)
    }

    onCurrentPageIdChanged: root.persistCurrentSettingsPage()

    Rectangle {
        anchors.fill: parent
        color: Config.settingsBackground
        border.color: Config.settingsBorder
        border.width: Config.cardBordersEnabled ? Config.frameBorderWidth : 0
        radius: Config.scaledCornerRadius(Config.frameRadius)
        antialiasing: true
    }

    Column {
        anchors.fill: parent
        anchors.margins: Config.settingsPadding
        spacing: Config.settingsSpacing

        Row {
            width: parent.width
            height: 28
            Text {
                width: Math.max(70, parent.width - 286)
                text: "НАСТРОЙКИ"
                color: Config.accent
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(20)
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                id: resetIndicator
                width: 140
                text: "Сначала сохраните профиль"
                color: Config.accent
                opacity: 0
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                horizontalAlignment: Text.AlignRight
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                id: saveIndicator
                width: 120
                text: "✓ сохранено"
                color: Config.accent
                opacity: 0
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(9)
                horizontalAlignment: Text.AlignRight
                verticalAlignment: Text.AlignVCenter
            }
            SettingsButton {
                width: 26
                height: 26
                iconText: "×"
                fontSize: 16
                tooltip: "Закрыть настройки (Esc)"
                borderOnHover: true
                onClicked: root.closeRequested()
            }
        }
        SequentialAnimation {
            id: savePulse
            PropertyAnimation { target: saveIndicator; property: "opacity"; to: 0.9; duration: Config.animationDuration(100, "appearance"); easing.type: Config.easingType() }
            PauseAnimation { duration: Config.animationDuration(500, "appearance") }
            PropertyAnimation { target: saveIndicator; property: "opacity"; to: 0; duration: Config.animationDuration(350, "appearance"); easing.type: Config.easingType() }
        }
        Connections { target: settings; function onSaved() { savePulse.restart() } }
        SequentialAnimation {
            id: resetPulse
            PropertyAnimation { target: resetIndicator; property: "opacity"; to: 1; duration: Config.animationDuration(100, "appearance"); easing.type: Config.easingType() }
            PauseAnimation { duration: Config.animationDuration(1300, "appearance") }
            PropertyAnimation { target: resetIndicator; property: "opacity"; to: 0; duration: Config.animationDuration(250, "appearance"); easing.type: Config.easingType() }
        }
        Connections { target: settings; function onResetUnavailable(message) { resetIndicator.text = message; resetPulse.restart() } }

        Row {
            id: settingsBody
            width: parent.width
            height: parent.height - y
            // Preserve the normal desktop proportions while returning space to
            // page content on narrow settings windows.
            spacing: width < 440 ? 10 : 16

            SettingsNavigation {
                id: settingsNavigation
                width: Math.min(176, Math.max(112, Math.round(settingsBody.width * 0.33)))
                height: parent.height
                host: root
                navigationGroups: root.settingsNavigationGroups
                searchQuery: root.settingsSearchQuery
                searchResults: root.settingsSearchResults
                onSearchQueryEdited: query => {
                    root.updateSettingsSearchResults(query)
                    if (String(query || "").trim().length === 0) {
                        Qt.callLater(function() { root.finishTemporarySettingsSearchIfIdle() })
                    }
                }
            }

            SettingsPageContent {
                id: settingsPageContent
                width: Math.max(0, parent.width - settingsNavigation.width - settingsBody.spacing)
                height: parent.height
                host: root
                settings: root.settings
            }
        }
    }

    Dialog {
        id: totalResetConfirmation
        modal: true
        title: "Тотальный сброс"
        width: Math.max(0, Math.min(390, root.width - 32))
        anchors.centerIn: Overlay.overlay
        padding: 12

        contentItem: Column {
            width: totalResetConfirmation.width - 24
            spacing: 14

            Text {
                width: parent.width
                text: "Все несохранённые изменения во всех разделах будут отменены в рамках активного профиля. Будет повторно загружен активный профиль. Сам профиль не изменится; токен погоды и другие общие настройки установки останутся без изменений."
                color: Config.text
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(11)
                wrapMode: Text.WordWrap
            }

            Row {
                width: parent.width
                spacing: 8
                layoutDirection: Qt.RightToLeft

                SettingsButton {
                    id: totalResetCancelButton
                    width: 104
                    height: 30
                    text: "Отмена"
                    tooltip: "Не сбрасывать изменения"
                    onClicked: totalResetConfirmation.reject()
                }

                SettingsButton {
                    width: 104
                    height: 30
                    text: "Сбросить"
                    emphasized: true
                    tooltip: "Загрузить активный профиль"
                    onClicked: totalResetConfirmation.accept()
                }
            }
        }

        onOpened: totalResetCancelButton.forceActiveFocus()
        onAccepted: root.performTotalReset()
    }

    // Search results stay in-place: matching navigation groups, pages,
    // sub-tabs, section frames and setting controls receive the configured outline.

}
