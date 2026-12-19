import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: root

    visible: ScreenTopology.surfacesReady && root.active && ScreenTopology.isCurrentScreen(root.editScreen)
    screen: ScreenTopology.isCurrentScreen(root.editScreen) ? root.editScreen : null
    implicitWidth: ScreenTopology.isCurrentScreen(root.editScreen) ? Math.max(1, root.editScreen.width) : 1
    implicitHeight: ScreenTopology.isCurrentScreen(root.editScreen) ? Math.max(1, root.editScreen.height) : 1
    anchors.left: true
    anchors.top: true
    aboveWindows: true
    color: Config.transparent
    focusable: root.active
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: root.active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property real proxyUiScale: Config.settingsUiScaleFactor()
    property bool active: false
    property var settings: Settings
    property var editScreen: ScreenTopology.firstScreen()
    property string editScreenName: ScreenTopology.screenStorageName(Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
    property bool proxyActive: false
    property string proxyModuleName: ""
    property string proxySource: ""
    property real proxyGlobalX: 0
    property real proxyGlobalY: 0
    property real proxyWidth: 1
    property real proxyHeight: 1
    property var proxyTargetScreen: null
    property bool dragging: false
    property real pressMouseX: 0
    property real pressMouseY: 0
    property real dragStartGlobalX: 0
    property real dragStartGlobalY: 0
    signal exitRequested()

    function screenMatchesName(screen, name) {
        if (!screen || !name) return false
        var wanted = String(name).trim().toLowerCase()
        return String(screen.name || '').trim().toLowerCase() === wanted
            || String(screen.model || '').trim().toLowerCase() === wanted
            || String(screen).trim().toLowerCase() === wanted
    }

    function screenStorageName(screen) {
        if (!screen) return ""
        if (screen.name && String(screen.name).trim() !== "")
            return String(screen.name)
        if (screen.model && String(screen.model).trim() !== "")
            return String(screen.model)
        return ""
    }

    function findScreenForGlobalPoint(globalX, globalY) {
        var nearest = null
        var nearestDistance = Number.POSITIVE_INFINITY
        for (var i = 0; i < Quickshell.screens.length; ++i) {
            var s = Quickshell.screens[i]
            if (!s) continue
            var sx = Number(s.x || 0)
            var sy = Number(s.y || 0)
            var sw = Number(s.width || 0)
            var sh = Number(s.height || 0)
            if (globalX >= sx && globalX < sx + sw && globalY >= sy && globalY < sy + sh)
                return s
            var cx = Math.max(sx, Math.min(globalX, sx + sw))
            var cy = Math.max(sy, Math.min(globalY, sy + sh))
            var dx = globalX - cx
            var dy = globalY - cy
            var distance = dx * dx + dy * dy
            if (distance < nearestDistance) {
                nearestDistance = distance
                nearest = s
            }
        }
        return nearest || ScreenTopology.firstScreen()
    }

    function setProxySource(source) {
        if (!root.proxyActive)
            return
        root.proxySource = String(source || "")
    }

    function beginProxyDrag(moduleName, globalX, globalY, width, height, inputScreenName) {
        root.proxyModuleName = String(moduleName || "")
        root.proxyGlobalX = Number(globalX) || 0
        root.proxyGlobalY = Number(globalY) || 0
        root.proxyWidth = Math.max(1, Number(width) || 1)
        root.proxyHeight = Math.max(1, Number(height) || 1)
        root.proxySource = ""
        root.proxyActive = true
        root.proxyTargetScreen = root.findScreenForGlobalPoint(
            root.proxyGlobalX + root.proxyWidth / 2,
            root.proxyGlobalY + root.proxyHeight / 2
        )
        if (root.proxyTargetScreen)
            root.editScreen = root.proxyTargetScreen
    }

    function updateProxyScreen() {
        var centerX = root.proxyGlobalX + root.proxyWidth / 2
        var centerY = root.proxyGlobalY + root.proxyHeight / 2
        root.proxyTargetScreen = root.findScreenForGlobalPoint(centerX, centerY)
        if (root.proxyTargetScreen)
            root.editScreen = root.proxyTargetScreen
    }

    function updateProxyDrag(globalX, globalY, width, height) {
        if (!root.proxyActive)
            return
        root.proxyGlobalX = Number(globalX) || 0
        root.proxyGlobalY = Number(globalY) || 0
        if (width !== undefined)
            root.proxyWidth = Math.max(1, Number(width) || 1)
        if (height !== undefined)
            root.proxyHeight = Math.max(1, Number(height) || 1)
        root.updateProxyScreen()
    }

    function endProxyDrag() {
        root.dragging = false
        root.proxyActive = false
        root.proxyModuleName = ""
        root.proxySource = ""
        root.proxyTargetScreen = null
    }

    function pointInProxy(globalX, globalY) {
        if (!root.proxyActive)
            return false
        return globalX >= root.proxyGlobalX
            && globalX <= root.proxyGlobalX + root.proxyWidth
            && globalY >= root.proxyGlobalY
            && globalY <= root.proxyGlobalY + root.proxyHeight
    }

    function globalFromMouse(mouseX, mouseY) {
        return {
            x: Number(root.editScreen && root.editScreen.x || 0) + Number(mouseX),
            y: Number(root.editScreen && root.editScreen.y || 0) + Number(mouseY)
        }
    }

    function beginSettingsDrag(mouseX, mouseY) {
        var global = root.globalFromMouse(mouseX, mouseY)
        if (!root.pointInProxy(global.x, global.y))
            return false
        root.dragging = true
        root.pressMouseX = Number(mouseX)
        root.pressMouseY = Number(mouseY)
        root.dragStartGlobalX = root.proxyGlobalX
        root.dragStartGlobalY = root.proxyGlobalY
        Settings.beginSettingsGeometryDrag()
        return true
    }

    function updateSettingsDrag(mouseX, mouseY) {
        if (!root.dragging || !root.proxyActive)
            return
        var globalX = root.dragStartGlobalX + (Number(mouseX) - root.pressMouseX)
        var globalY = root.dragStartGlobalY + (Number(mouseY) - root.pressMouseY)
        root.updateProxyDrag(globalX, globalY, root.proxyWidth, root.proxyHeight)
    }

    function finishSettingsDrag() {
        if (!root.dragging || !root.proxyActive)
            return
        var centerX = root.proxyGlobalX + root.proxyWidth / 2
        var centerY = root.proxyGlobalY + root.proxyHeight / 2
        var currentScreen = root.findScreenForGlobalPoint(centerX, centerY)
        if (currentScreen) {
            var localX = root.proxyGlobalX - Number(currentScreen.x || 0)
            var localY = root.proxyGlobalY - Number(currentScreen.y || 0)
            Settings.endSettingsGeometryDrag(
                root.screenStorageName(currentScreen),
                localX,
                localY
            )
        }
        root.dragging = false
    }

    function cancelSettingsDragMode() {
        root.endProxyDrag()
        root.exitRequested()
    }

    onEditScreenChanged: {
        if (ScreenTopology.isCurrentScreen(root.editScreen))
            root.editScreenName = ScreenTopology.screenStorageName(root.editScreen)
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            var editScreenRemoved = root.editScreen && !ScreenTopology.isCurrentScreen(root.editScreen)
            var proxyScreenRemoved = root.proxyTargetScreen && !ScreenTopology.isCurrentScreen(root.proxyTargetScreen)
            if (editScreenRemoved || proxyScreenRemoved) {
                // The pointer's global coordinates may still refer to the old
                // output layout. Stop the transient drag; the editor reacquires
                // a current screen after the topology controller settles.
                root.endProxyDrag()
            }
            if (editScreenRemoved)
                root.editScreen = null
            if (proxyScreenRemoved)
                root.proxyTargetScreen = null
        }
    }

    Connections {
        target: ScreenTopology
        function onSurfacesReadyChanged() {
            if (!ScreenTopology.surfacesReady && root.proxyActive)
                root.endProxyDrag()
        }
        function onTopologySettled(generation, reason) {
            if (root.proxyActive)
                root.updateProxyScreen()
            else if (!ScreenTopology.isCurrentScreen(root.editScreen))
                root.editScreen = ScreenTopology.resolveScreen(root.editScreenName, Config.monitorName)
        }
    }

    Item {
        id: keyHandler
        anchors.fill: parent
        focus: root.active

        Component.onCompleted: {
            if (root.active)
                forceActiveFocus()
        }

        onVisibleChanged: {
            if (root.active && visible)
                forceActiveFocus()
        }

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
                event.accepted = true
                root.cancelSettingsDragMode()
            }
        }
    }

    Item {
        id: proxyItem
        x: root.proxyGlobalX - Number(root.editScreen && root.editScreen.x || 0)
        y: root.proxyGlobalY - Number(root.editScreen && root.editScreen.y || 0)
        width: root.proxyWidth
        height: root.proxyHeight
        visible: root.proxyActive
        z: 10000

        Image {
            anchors.fill: parent
            visible: source !== ""
            source: root.proxySource || ""
            asynchronous: true
            fillMode: Image.Stretch
            smooth: true
            cache: false
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.color: Config.accent
            border.width: Math.max(2, Math.round((Config.frameBorderWidth + 1) * root.proxyUiScale))
            radius: Math.round(Config.scaledCornerRadius(Config.frameRadius) * root.proxyUiScale)
            antialiasing: true
        }

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Math.round(5 * root.proxyUiScale)
            width: proxyLabel.implicitWidth + Math.round(14 * root.proxyUiScale)
            height: proxyLabel.implicitHeight + Math.round(8 * root.proxyUiScale)
            radius: Math.round(4 * root.proxyUiScale)
            color: Config.accent

            Text {
                id: proxyLabel
                anchors.centerIn: parent
                text: root.proxyModuleName
                color: Config.black
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(11)
                font.bold: true
            }
        }
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        enabled: root.active && root.proxyActive
        visible: root.active && root.proxyActive
        acceptedButtons: Qt.LeftButton
        preventStealing: true
        hoverEnabled: true

        onPressed: function(mouse) {
            mouse.accepted = root.beginSettingsDrag(mouse.x, mouse.y)
        }

        onPositionChanged: function(mouse) {
            if (!pressed || !root.dragging)
                return
            root.updateSettingsDrag(mouse.x, mouse.y)
        }

        onReleased: function(mouse) {
            if (!root.dragging)
                return
            root.updateSettingsDrag(mouse.x, mouse.y)
            root.finishSettingsDrag()
        }

        onCanceled: {
            root.dragging = false
        }
    }

    mask: Region {
        item: root.proxyActive ? proxyInputRegion : null
    }

    Item {
        id: proxyInputRegion
        x: proxyItem.x
        y: proxyItem.y
        width: proxyItem.width
        height: proxyItem.height
    }

    onActiveChanged: {
        if (active) {
            Qt.callLater(function() {
                if (root.active)
                    keyHandler.forceActiveFocus()
            })
        } else {
            root.endProxyDrag()
        }
    }
}
