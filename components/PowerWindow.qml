import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import ".."
import "../js/power/PowerWindowActions.js" as PowerWindowActions
import "../js/dashboard/DashboardAnimation.js" as DashboardAnimation

PanelWindow {
    id: root

    property bool open: false
    property string closeSequence: "Esc"
    property string pendingAction: ""
    // No action is selected on open. Keyboard navigation chooses one explicitly.
    property int selectedActionIndex: -1
    // Keep the selected action by stable ID when profiles reorder the visible
    // list while the window is open. The index alone is not a stable identity.
    property string selectedActionId: ""
    property bool visibilityAnimationReady: false
    property bool keepPanelDuringClose: false
    property bool layoutEditMode: false
    property var layoutEditor: null
    property bool layoutDragging: false
    property bool layoutDragHidden: false
    property real layoutDragPressX: 0
    property real layoutDragPressY: 0
    property real layoutDragBaseGlobalX: 0
    property real layoutDragBaseGlobalY: 0
    readonly property var panelGeometry: Settings.geometry.powerWindow || [-999999, -999999, 560, 0]
    readonly property string configuredMonitorName: String((Settings.moduleMonitors || {}).powerWindow || Config.monitorName || "")
    readonly property var targetScreen: ScreenTopology.resolveScreen(root.configuredMonitorName, Config.monitorName)
    readonly property bool moduleEnabled: Settings.powerWindow !== false
    readonly property string visibilityAnimationStyle: DashboardAnimation.resolveVisibilityStyle(
        Config.animationPowerWindowVisibilityStyle, panel.targetX, panel.width, root.width)
    readonly property int visibilityAnimationDuration: DashboardAnimation.transitionDuration(
        root.visibilityAnimationStyle, Config.animationPowerWindowVisibilityDuration)
    readonly property string visibilityAnimationProfile: Config.animationPowerWindowVisibilityProfile
    signal closeRequested()

    function resolvedPanelWidth(availableWidth) {
        var configured = Number(root.panelGeometry[2])
        if (!isFinite(configured) || configured <= 0) configured = 560
        return Math.max(1, Math.min(Math.max(1, Number(availableWidth) - 32), Math.max(320, Math.min(1000, configured))))
    }

    function resolvedPanelHeight(availableHeight) {
        var configured = Number(root.panelGeometry[3])
        var desired = isFinite(configured) && configured > 0
            ? Math.max(240, Math.min(1200, configured))
            : PowerWindowActions.panelHeight(root.actions.length, root.pendingAction !== "")
        return Math.max(1, Math.min(Math.max(1, Number(availableHeight) - 32), desired))
    }

    function resolvedPanelX() {
        var value = Number(root.panelGeometry[0])
        if (!isFinite(value) || value < -10000)
            return Math.max(0, (root.width - panel.width) / 2)
        return Math.max(0, Math.min(Math.max(0, root.width - panel.width), value))
    }

    function resolvedPanelY() {
        var value = Number(root.panelGeometry[1])
        if (!isFinite(value) || value < -10000)
            return Math.max(0, (root.height - panel.height) / 2)
        return Math.max(0, Math.min(Math.max(0, root.height - panel.height), value))
    }

    function findScreenForGlobalPoint(globalX, globalY) {
        if (!ScreenTopology.surfacesReady) return null
        var nearest = null
        var nearestDistance = Number.POSITIVE_INFINITY
        for (var i = 0; i < Quickshell.screens.length; ++i) {
            var candidate = Quickshell.screens[i]
            if (!candidate) continue
            var sx = Number(candidate.x || 0)
            var sy = Number(candidate.y || 0)
            var sw = Number(candidate.width || 0)
            var sh = Number(candidate.height || 0)
            if (globalX >= sx && globalX < sx + sw && globalY >= sy && globalY < sy + sh)
                return candidate
            var cx = Math.max(sx, Math.min(globalX, sx + sw))
            var cy = Math.max(sy, Math.min(globalY, sy + sh))
            var dx = globalX - cx
            var dy = globalY - cy
            var distance = dx * dx + dy * dy
            if (distance < nearestDistance) {
                nearestDistance = distance
                nearest = candidate
            }
        }
        return nearest || ScreenTopology.firstScreen()
    }

    function beginLayoutDrag(mouse) {
        if (!root.layoutEditMode || root.layoutDragging || !root.layoutEditor || !root.screen)
            return
        root.layoutDragPressX = Number(mouse.x)
        root.layoutDragPressY = Number(mouse.y)
        root.layoutDragBaseGlobalX = Number(root.screen.x || 0) + Number(panel.x || 0)
        root.layoutDragBaseGlobalY = Number(root.screen.y || 0) + Number(panel.y || 0)
        root.layoutDragging = true
        root.layoutDragHidden = false
        Settings.beginGeometryDrag("powerWindow")
        root.layoutEditor.beginProxyDrag(
            "Окно питания", root.layoutDragBaseGlobalX, root.layoutDragBaseGlobalY,
            panel.width, panel.height
        )
        panel.grabToImage(function(result) {
            if (!root.layoutDragging) return
            root.layoutDragHidden = true
            if (root.layoutEditor) root.layoutEditor.setProxySource(result.url)
        }, Qt.size(Math.max(1, Math.round(panel.width)), Math.max(1, Math.round(panel.height))))
    }

    function updateLayoutDrag(mouse) {
        if (!root.layoutEditMode || !root.layoutDragging || !root.layoutEditor) return
        var globalX = root.layoutDragBaseGlobalX + Number(mouse.x) - root.layoutDragPressX
        var globalY = root.layoutDragBaseGlobalY + Number(mouse.y) - root.layoutDragPressY
        Settings.updateGeometryDrag(
            "powerWindow",
            globalX - Number(root.screen && root.screen.x || 0),
            globalY - Number(root.screen && root.screen.y || 0)
        )
        root.layoutEditor.updateProxyDrag(globalX, globalY, panel.width, panel.height)
    }

    function finishLayoutDrag(mouseX, mouseY) {
        if (!root.layoutDragging) return
        var globalX = root.layoutDragBaseGlobalX + Number(mouseX) - root.layoutDragPressX
        var globalY = root.layoutDragBaseGlobalY + Number(mouseY) - root.layoutDragPressY
        var targetScreen = root.findScreenForGlobalPoint(
            globalX + panel.width / 2, globalY + panel.height / 2
        )
        var monitorName = ScreenTopology.screenStorageName(targetScreen)
        if (!targetScreen || !ScreenTopology.isCurrentScreen(targetScreen) || !monitorName) {
            root.cancelLayoutDrag()
            return
        }
        if (root.layoutEditor) root.layoutEditor.endProxyDrag()
        Settings.endGeometryDrag(
            "powerWindow", monitorName,
            globalX - Number(targetScreen.x || 0),
            globalY - Number(targetScreen.y || 0)
        )
        root.layoutDragging = false
        root.layoutDragHidden = false
    }

    function cancelLayoutDrag() {
        if (!root.layoutDragging) return
        if (root.layoutEditor) root.layoutEditor.endProxyDrag()
        Settings.cancelGeometryDrag("powerWindow")
        root.layoutDragging = false
        root.layoutDragHidden = false
    }

    onLayoutEditModeChanged: {
        if (!root.layoutEditMode) root.cancelLayoutDrag()
    }

    Connections {
        target: ScreenTopology
        function onSurfacesReadyChanged() {
            if (!ScreenTopology.surfacesReady) root.cancelLayoutDrag()
        }
    }

    // Keep Escape inside this PanelWindow. The ShellRoot-level ApplicationShortcut
    // cannot reliably receive keys while this layer owns exclusive keyboard focus.
    Shortcut {
        sequence: root.closeSequence
        context: Qt.WindowShortcut
        enabled: root.open && root.closeSequence.length > 0
        onActivated: root.closeRequested()
    }

    readonly property var allActions: [
        { id: "lock", title: "Заблокировать", subtitle: "Заблокировать экран", icon: Config.powerWindowLockIcon, iconSize: Config.powerWindowLockIconSize, iconColor: Config.powerWindowLockIconColor, iconX: Config.powerWindowLockIconX, iconY: Config.powerWindowLockIconY, iconEnabled: Config.powerWindowLockIconEnabled, command: ["loginctl", "lock-session"], confirm: false },
        { id: "suspend", title: "Спящий режим", subtitle: "Приостановить работу", icon: Config.powerWindowSuspendIcon, iconSize: Config.powerWindowSuspendIconSize, iconColor: Config.powerWindowSuspendIconColor, iconX: Config.powerWindowSuspendIconX, iconY: Config.powerWindowSuspendIconY, iconEnabled: Config.powerWindowSuspendIconEnabled, command: ["systemctl", "suspend"], confirm: false },
        { id: "hibernate", title: "Гибернация", subtitle: "Сохранить состояние и выключить компьютер", icon: Config.powerWindowHibernateIcon, iconSize: Config.powerWindowHibernateIconSize, iconColor: Config.powerWindowHibernateIconColor, iconX: Config.powerWindowHibernateIconX, iconY: Config.powerWindowHibernateIconY, iconEnabled: Config.powerWindowHibernateIconEnabled, command: ["systemctl", "hibernate"], confirm: false },
        { id: "reboot", title: "Перезагрузка", subtitle: "Перезапустить компьютер", icon: Config.powerWindowRebootIcon, iconSize: Config.powerWindowRebootIconSize, iconColor: Config.powerWindowRebootIconColor, iconX: Config.powerWindowRebootIconX, iconY: Config.powerWindowRebootIconY, iconEnabled: Config.powerWindowRebootIconEnabled, command: ["systemctl", "reboot"], confirm: true },
        { id: "poweroff", title: "Выключение", subtitle: "Выключить компьютер", icon: Config.powerWindowPoweroffIcon, iconSize: Config.powerWindowPoweroffIconSize, iconColor: Config.powerWindowPoweroffIconColor, iconX: Config.powerWindowPoweroffIconX, iconY: Config.powerWindowPoweroffIconY, iconEnabled: Config.powerWindowPoweroffIconEnabled, command: ["systemctl", "poweroff"], confirm: true }
    ]
    readonly property var actions: PowerWindowActions.visibleActions(
        root.allActions, Config.powerWindowEnabledActions, Config.powerWindowActionOrder)

    function actionById(actionId) {
        var wanted = String(actionId || "")
        for (var i = 0; i < root.actions.length; ++i)
            if (root.actions[i].id === wanted) return root.actions[i]
        return null
    }

    function requestAction(actionId) {
        var action = root.actionById(actionId)
        if (!action || root.pendingAction !== "") return
        if (action.confirm) {
            root.pendingAction = action.id
            // The confirmation row can extend beyond the viewport on short
            // displays. Reveal it after the layout has incorporated the row.
            Qt.callLater(function() {
                if (root.open && root.pendingAction === action.id)
                    root.ensureContentItemVisible(confirmationPanel)
            })
            return
        }
        root.executeAction(action.id)
    }

    function ensureContentItemVisible(item) {
        if (!item || !panelScroll.interactive || panelScroll.height <= 0) return
        var itemPosition = item.mapToItem(panelScroll.contentItem, 0, 0)
        var itemTop = Number(itemPosition.y)
        var itemBottom = itemTop + Math.max(0, Number(item.height))
        if (!isFinite(itemTop) || !isFinite(itemBottom)) return

        var viewportTop = panelScroll.contentY
        var viewportBottom = viewportTop + panelScroll.height
        var nextContentY = viewportTop
        if (itemTop < viewportTop)
            nextContentY = itemTop
        else if (itemBottom > viewportBottom)
            nextContentY = itemBottom - panelScroll.height

        var maximumContentY = Math.max(0, panelScroll.contentHeight - panelScroll.height)
        panelScroll.contentY = Math.max(0, Math.min(maximumContentY, nextContentY))
    }

    function ensureActionVisible(index) {
        var actionIndex = Number(index)
        if (!isFinite(actionIndex) || Math.floor(actionIndex) !== actionIndex
                || actionIndex < 0 || actionIndex >= root.actions.length)
            return
        var button = actionRepeater.itemAt(actionIndex)
        if (button) root.ensureContentItemVisible(button)
    }

    function executeAction(actionId) {
        var action = root.actionById(actionId)
        if (!action) return
        if (action.confirm && root.pendingAction !== action.id) return
        root.pendingAction = ""
        Quickshell.execDetached(action.command)
        root.closeRequested()
    }

    function cancelConfirmation() {
        root.pendingAction = ""
    }

    function actionIndexById(actionId) {
        var wanted = String(actionId || "")
        if (wanted.length === 0) return -1
        for (var i = 0; i < root.actions.length; ++i)
            if (String(root.actions[i].id) === wanted) return i
        return -1
    }

    function setSelectedActionIndex(index) {
        var nextIndex = Number(index)
        if (!isFinite(nextIndex) || nextIndex < 0 || nextIndex >= root.actions.length) {
            root.selectedActionIndex = -1
            root.selectedActionId = ""
            return
        }
        nextIndex = Math.floor(nextIndex)
        root.selectedActionIndex = nextIndex
        root.selectedActionId = String(root.actions[nextIndex].id || "")
    }

    function reconcileSelectedAction() {
        var nextIndex = root.actionIndexById(root.selectedActionId)
        if (nextIndex < 0) {
            root.setSelectedActionIndex(-1)
            return
        }
        // A pure reorder keeps the same action selected at its new position.
        root.selectedActionIndex = nextIndex
        var selectedId = root.selectedActionId
        Qt.callLater(function() {
            if (root.open && root.selectedActionId === selectedId)
                root.ensureActionVisible(root.selectedActionIndex)
        })
    }

    function moveActionSelection(direction) {
        var count = root.actions.length
        if (count <= 0) return

        if (root.selectedActionIndex < 0 || root.selectedActionIndex >= count) {
            root.setSelectedActionIndex((direction === "left" || direction === "up") ? count - 1 : 0)
            root.ensureActionVisible(root.selectedActionIndex)
            return
        }

        var columns = PowerWindowActions.gridColumns(count)
        var rows = Math.ceil(count / columns)
        var row = Math.floor(root.selectedActionIndex / columns)
        var column = root.selectedActionIndex % columns
        var nextIndex = root.selectedActionIndex

        if (direction === "left" || direction === "right") {
            var itemsInRow = Math.min(columns, count - row * columns)
            var nextColumn = direction === "left"
                ? (column + itemsInRow - 1) % itemsInRow
                : (column + 1) % itemsInRow
            nextIndex = row * columns + nextColumn
        } else {
            var nextRow = direction === "up"
                ? (row + rows - 1) % rows
                : (row + 1) % rows
            var itemsInNextRow = Math.min(columns, count - nextRow * columns)
            nextIndex = nextRow * columns + Math.min(column, itemsInNextRow - 1)
        }
        root.setSelectedActionIndex(nextIndex)
        root.ensureActionVisible(nextIndex)
    }

    function handleNavigationKey(event) {
        if (root.pendingAction !== "") {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                root.executeAction(root.pendingAction)
                event.accepted = true
                return true
            }
            return false
        }

        if (event.key === Qt.Key_Left) root.moveActionSelection("left")
        else if (event.key === Qt.Key_Right) root.moveActionSelection("right")
        else if (event.key === Qt.Key_Up) root.moveActionSelection("up")
        else if (event.key === Qt.Key_Down) root.moveActionSelection("down")
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            if (root.selectedActionIndex >= 0 && root.selectedActionIndex < root.actions.length)
                root.requestAction(root.actions[root.selectedActionIndex].id)
            else
                return false
        } else {
            return false
        }

        event.accepted = true
        return true
    }

    visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.targetScreen)
        && Settings.loaded && root.moduleEnabled && (root.open || root.keepPanelDuringClose || root.layoutEditMode)
    screen: root.targetScreen
    color: Config.transparent
    focusable: root.open && !root.layoutEditMode
    WlrLayershell.keyboardFocus: root.open && !root.layoutEditMode ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.layer: root.layoutEditMode ? WlrLayer.Top : WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    anchors.left: true
    anchors.right: true
    anchors.top: true
    anchors.bottom: true
    mask: Region { item: root.layoutEditMode ? powerWindowEditInputRegion : (root.open ? inputSurface : null) }

    BackgroundEffect.blurRegion: Region {
        item: root.moduleEnabled && Settings.moduleBlurEnabled.powerWindow === true
            && (root.open || root.keepPanelDuringClose || root.layoutEditMode) ? panel : null
        radius: Math.max(0, Config.backgroundBlurRadius)
    }

    Timer {
        id: visibilityAnimationReadyTimer
        interval: 16
        repeat: true
        onTriggered: {
            if (!root.open) {
                stop()
                return
            }
            if (!root.visible || !root.screen || !DashboardAnimation.geometryReady(
                        root.width, root.height, panel.width, panel.height,
                        root.screen.width, root.screen.height))
                return
            stop()
            root.visibilityAnimationReady = true
        }
    }

    Timer {
        id: closeWindowTimer
        interval: root.visibilityAnimationDuration + 24
        repeat: false
        onTriggered: {
            if (root.open) return
            root.keepPanelDuringClose = false
            root.visibilityAnimationReady = false
        }
    }

    Item {
        id: inputSurface
        anchors.fill: parent
        focus: root.open
        activeFocusOnTab: false

        Keys.onPressed: function(event) {
            root.handleNavigationKey(event)
        }

        Rectangle {
            anchors.fill: parent
            visible: Config.powerWindowBackdropEnabled !== false
            color: "#66000000"
            opacity: root.open ? 1 : 0
            Behavior on opacity {
                enabled: root.open || root.keepPanelDuringClose
                NumberAnimation {
                    duration: root.visibilityAnimationStyle === "none"
                        ? 0 : Math.min(root.visibilityAnimationDuration, 180)
                    easing.type: Config.animationEasingType(root.visibilityAnimationProfile, "enter")
                    easing.bezierCurve: Config.animationBezierCurve(root.visibilityAnimationProfile, "enter")
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.open && !root.layoutEditMode
            onClicked: root.closeRequested()
        }

        Rectangle {
            id: panel
            readonly property real targetX: root.resolvedPanelX()
            readonly property real targetY: root.resolvedPanelY()
            readonly property real hiddenX: DashboardAnimation.hiddenX(
                root.visibilityAnimationStyle, targetX, width, parent.width, 16)
            readonly property real hiddenY: DashboardAnimation.hiddenY(
                root.visibilityAnimationStyle, targetY, height, parent.height, 16)
            readonly property int visibilityDuration: root.visibilityAnimationDuration
            visible: root.open || root.keepPanelDuringClose || root.layoutEditMode
            width: root.resolvedPanelWidth(parent.width)
            height: root.resolvedPanelHeight(parent.height)
            x: root.layoutEditMode ? targetX : (root.open && root.visibilityAnimationReady ? targetX : hiddenX)
            y: root.layoutEditMode ? targetY : (root.open && root.visibilityAnimationReady ? targetY : hiddenY)
            opacity: root.layoutDragHidden ? 0 : (root.layoutEditMode ? 1 : (root.open
                ? (root.visibilityAnimationReady ? 1 : (DashboardAnimation.usesFade(root.visibilityAnimationStyle) ? 0 : 1))
                : (DashboardAnimation.usesFade(root.visibilityAnimationStyle) ? 0 : 1)))
            Behavior on x {
                enabled: root.visibilityAnimationReady && (root.open || root.keepPanelDuringClose)
                NumberAnimation {
                    duration: panel.visibilityDuration
                    easing.type: Config.animationEasingType(root.visibilityAnimationProfile, "enter")
                    easing.bezierCurve: Config.animationBezierCurve(root.visibilityAnimationProfile, "enter")
                }
            }
            Behavior on y {
                enabled: root.visibilityAnimationReady && (root.open || root.keepPanelDuringClose)
                NumberAnimation {
                    duration: panel.visibilityDuration
                    easing.type: Config.animationEasingType(root.visibilityAnimationProfile, "enter")
                    easing.bezierCurve: Config.animationBezierCurve(root.visibilityAnimationProfile, "enter")
                }
            }
            Behavior on opacity {
                enabled: root.visibilityAnimationReady && (root.open || root.keepPanelDuringClose)
                NumberAnimation {
                    duration: DashboardAnimation.usesFade(root.visibilityAnimationStyle)
                        ? panel.visibilityDuration : 0
                    easing.type: Config.animationEasingType(root.visibilityAnimationProfile, "enter")
                    easing.bezierCurve: Config.animationBezierCurve(root.visibilityAnimationProfile, "enter")
                }
            }
            radius: Config.scaledCornerRadius(Config.frameRadius + 10)
            color: Settings.moduleBackgrounds.powerWindow !== false ? Config.settingsBackground : Config.transparent
            border.color: Config.settingsBorder
            border.width: Settings.moduleFrames.powerWindow !== false && Config.cardBordersEnabled ? Config.frameBorderWidth : 0

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onClicked: function(mouse) { mouse.accepted = true }
            }

            Button {
                id: closeButton
                anchors.top: panel.top
                anchors.right: panel.right
                anchors.topMargin: 12
                anchors.rightMargin: 12
                z: 2
                focusPolicy: Qt.NoFocus
                text: "×"
                width: 36
                height: 36
                onClicked: root.closeRequested()
                background: Rectangle {
                    radius: Config.scaledCornerRadius(9)
                    color: closeButton.hovered ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.16) : "transparent"
                }
                contentItem: Text {
                    text: "×"
                    color: Config.textMuted
                    font.pixelSize: Config.uiFontSize(22)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            // Keep every action and both confirmation controls reachable on
            // short screens or when the desktop UI scale makes the content taller.
            // The fixed panel height remains compact on normal displays; only its
            // contents become scrollable when they no longer fit.
            Flickable {
                id: panelScroll
                anchors.fill: parent
                anchors.margins: 10
                clip: true
                contentWidth: width
                contentHeight: Math.max(panelScroll.height, panelContent.implicitHeight + 32)
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height
                ScrollBar.vertical: ScrollBar {
                    policy: panelScroll.contentHeight > panelScroll.height
                        ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                }

                ColumnLayout {
                    id: panelContent
                    x: 16
                    y: 16
                    width: Math.max(0, panelScroll.width - 32)
                    spacing: 16

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.rightMargin: 42
                            spacing: 3

                            Text {
                                text: "Питание"
                                color: Config.text
                                font.family: Config.resolveFontFamily(Config.settingsFontFamily)
                                font.pixelSize: Config.uiFontSize(24)
                                font.bold: true
                            }
                            Text {
                                text: "Управление сеансом и питанием компьютера"
                                color: Config.textMuted
                                font.family: Config.resolveFontFamily(Config.settingsFontFamily)
                                font.pixelSize: Config.uiFontSize(10)
                            }
                        }
                    }

                    GridLayout {
                        id: actionsGrid
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignTop
                        // Use one centered column for a single action, two equal columns
                        // for two/four actions, and center the final card when there are three.
                        columns: PowerWindowActions.gridColumns(root.actions.length)
                        rowSpacing: 12
                        columnSpacing: 12

                        Repeater {
                            id: actionRepeater
                            model: root.actions

                            delegate: Button {
                                id: actionButton
                                required property var modelData
                                required property int index
                                // A lone action is centered at a readable width. With an
                                // odd action count, the last card is centered in the final row.
                                readonly property bool centeredGridItem: PowerWindowActions.isCenteredGridItem(
                                    root.actions.length, index)
                                implicitWidth: 0
                                Layout.fillWidth: !centeredGridItem
                                Layout.minimumWidth: 0
                                Layout.preferredWidth: PowerWindowActions.cardPreferredWidth(panel.width, root.actions.length)
                                Layout.maximumWidth: PowerWindowActions.cardPreferredWidth(panel.width, root.actions.length)
                                Layout.columnSpan: PowerWindowActions.gridColumnSpan(root.actions.length, index)
                                Layout.alignment: centeredGridItem ? Qt.AlignHCenter : Qt.AlignVCenter
                                Layout.preferredHeight: 108
                                Layout.minimumHeight: 108
                                Layout.maximumHeight: 108
                                focusPolicy: Qt.NoFocus
                                activeFocusOnTab: false
                                enabled: root.pendingAction === ""
                                Accessible.name: modelData.title
                                Accessible.description: modelData.subtitle
                                onClicked: {
                                    root.setSelectedActionIndex(index)
                                    root.requestAction(modelData.id)
                                }
                                background: Rectangle {
                                    radius: Config.scaledCornerRadius(13)
                                    color: actionButton.hovered
                                        ? Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.2)
                                        : Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.09)
                                    border.width: root.selectedActionIndex === index ? 2 : (Config.cardBordersEnabled ? 1 : 0)
                                    border.color: root.selectedActionIndex === index ? Config.accent : Config.settingsBorder
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }
                                contentItem: Item {
                                    implicitWidth: 0
                                    implicitHeight: 78

                                    Column {
                                        anchors.fill: parent
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 6
                                        spacing: 5
                                        Item {
                                            width: parent.width
                                            height: Config.uiFontSize(30)
                                            Text {
                                                visible: actionButton.modelData.iconEnabled !== false
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.horizontalCenterOffset: Config.uiFontOffset(Number(actionButton.modelData.iconX || 0))
                                                anchors.verticalCenterOffset: Config.uiFontOffset(Number(actionButton.modelData.iconY || 0))
                                                text: actionButton.modelData.icon
                                                color: String(actionButton.modelData.iconColor || "").trim() || Config.accent
                                                font.family: Config.ledFont
                                                font.pixelSize: Config.uiFontSize(actionButton.modelData.iconSize || 25)
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                            }
                                        }
                                        Text {
                                            width: parent.width
                                            text: actionButton.modelData.title
                                            color: Config.text
                                            font.family: Config.resolveFontFamily(Config.settingsFontFamily)
                                            font.pixelSize: Config.uiFontSize(13)
                                            font.bold: true
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            width: parent.width
                                            text: actionButton.modelData.subtitle
                                            color: Config.textMuted
                                            font.family: Config.resolveFontFamily(Config.settingsFontFamily)
                                            font.pixelSize: Config.uiFontSize(9)
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: confirmationPanel
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.pendingAction === "" ? 26 : 58
                        color: root.pendingAction === "" ? "transparent" : "#332f2f"
                        radius: Config.scaledCornerRadius(9)
                        visible: root.pendingAction !== ""

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 8
                            spacing: 8
                            Text {
                                Layout.fillWidth: true
                                text: root.pendingAction === "reboot"
                                    ? "Перезагрузить компьютер?"
                                    : "Выключить компьютер?"
                                color: Config.text
                                font.family: Config.resolveFontFamily(Config.settingsFontFamily)
                                font.pixelSize: Config.uiFontSize(11)
                                font.bold: true
                            }
                            Button {
                                text: "Отмена"
                                focusPolicy: Qt.NoFocus
                                onClicked: root.cancelConfirmation()
                            }
                            Button {
                                text: "Подтвердить"
                                focusPolicy: Qt.NoFocus
                                onClicked: root.executeAction(root.pendingAction)
                                background: Rectangle {
                                    radius: Config.scaledCornerRadius(7)
                                    color: "#713c3c"
                                }
                                contentItem: Text {
                                    text: "Подтвердить"
                                    color: "#ffffff"
                                    font.family: Config.resolveFontFamily(Config.settingsFontFamily)
                                    font.pixelSize: Config.uiFontSize(10)
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.pendingAction === ""
                            ? "← ↑ ↓ → — выбор · Enter — действие · Esc — закрыть окно"
                            : "Enter — подтвердить · Esc — закрыть окно"
                        color: Config.textMuted
                        font.family: Config.resolveFontFamily(Config.settingsFontFamily)
                        font.pixelSize: Config.uiFontSize(9)
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }


        }

        Item {
            id: powerWindowEditInputRegion
            x: panel.x
            y: panel.y
            width: panel.width
            height: panel.height
        }

        Item {
            id: layoutEditVisual
            x: panel.x
            y: panel.y
            width: panel.width
            height: panel.height
            visible: root.layoutEditMode && !root.layoutDragHidden
            z: 1000

            Rectangle {
                anchors.fill: parent
                visible: !root.layoutDragHidden
                color: "transparent"
                border.color: Config.accent
                border.width: Math.max(2, Config.frameBorderWidth + 1)
                radius: Config.scaledCornerRadius(Config.frameRadius + 10)
                antialiasing: true
            }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 7
                visible: !root.layoutDragHidden
                width: powerWindowEditLabel.implicitWidth + 14
                height: powerWindowEditLabel.implicitHeight + 8
                radius: Config.scaledCornerRadius(4)
                color: Config.accent
                Text {
                    id: powerWindowEditLabel
                    anchors.centerIn: parent
                    text: "ОКНО ПИТАНИЯ"
                    color: Config.black
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(11)
                    font.bold: true
                }
            }
        }

        MouseArea {
            id: layoutEditDragArea
            x: panel.x
            y: panel.y
            width: panel.width
            height: panel.height
            visible: root.layoutEditMode
            z: 1001
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            onPressed: function(mouse) { root.beginLayoutDrag(mouse) }
            onPositionChanged: function(mouse) {
                if (pressed) root.updateLayoutDrag(mouse)
            }
            onReleased: function(mouse) { root.finishLayoutDrag(mouse.x, mouse.y) }
            onCanceled: root.cancelLayoutDrag()
        }
    }

    onActionsChanged: {
        if (root.pendingAction !== "" && !root.actionById(root.pendingAction))
            root.pendingAction = ""
        root.reconcileSelectedAction()
    }

    onOpenChanged: {
        root.pendingAction = ""
        root.setSelectedActionIndex(-1)
        if (root.open) {
            // The Flickable survives while the panel is hidden for its exit
            // animation. Start every new session at the title and first action,
            // rather than reopening at a stale scroll offset from the last use.
            panelScroll.contentY = 0
            closeWindowTimer.stop()
            if (!root.keepPanelDuringClose || !root.visibilityAnimationReady) {
                root.keepPanelDuringClose = true
                root.visibilityAnimationReady = false
                visibilityAnimationReadyTimer.restart()
            }
            Qt.callLater(function() {
                if (root.open) inputSurface.forceActiveFocus()
            })
        } else {
            visibilityAnimationReadyTimer.stop()
            if (root.keepPanelDuringClose && root.visibilityAnimationReady) {
                closeWindowTimer.restart()
            } else {
                closeWindowTimer.stop()
                root.keepPanelDuringClose = false
                root.visibilityAnimationReady = false
            }
        }
    }

    Component.onCompleted: {
        if (root.open) {
            root.keepPanelDuringClose = true
            visibilityAnimationReadyTimer.restart()
        }
    }
}
