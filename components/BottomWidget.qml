import QtQuick
import ".."
import Quickshell
import "../js/ModulePresentation.js" as ModulePresentation
import "../js/AnimationCurves.js" as AnimationCurves
import "../js/settings/SettingsBottomOrder.js" as ModuleBottomOrder

Item {
    id: root
    property int offsetX: 0
    property int offsetY: 0
    property int contentWidth: 315
    property int contentHeight: 100
    // Module roots stay mounted while their content transitions. This keeps
    // Wayland surfaces stable and lets the input region become click-through
    // immediately when a module is disabled.
    property bool moduleEnabled: true
    property bool moduleMotionReady: false
    // Some content roots (notably Networks) already animate their implicit
    // height. Allow them to opt out of this second, host-level size animation
    // so visibility geometry is driven by one stable height timeline.
    property bool animateContentHeight: true
    // Optional visibility animation on the actual module host. This avoids an
    // extra nested Item when a shared-surface module needs animated visibility:
    // input, blur and rendered content all follow the same moving Item.
    property bool visibilityControlEnabled: false
    property bool visibilityShown: true
    property int visibilityAnimationDuration: 250
    property real visibilitySlideDistanceX: -1
    property real visibilitySlideDistanceY: -1
    property real visibilityTransitionProgress: 0
    property real visibilityTargetProgress: 0
    property int activeVisibilityTransitionDuration: 250
    property string activeVisibilityStyle: "none"
    property string activeVisibilityProfile: "ease-out"
    property real activeVisibilityHiddenX: 0
    property real activeVisibilityHiddenY: 0
    readonly property bool visibilityRunning: transientVisibilityAnimation.running
    property real moduleVisibilityProgress: 1
    property real animatedContentWidth: Math.max(1, Number(root.contentWidth) || 1)
    property real animatedContentHeight: Math.max(1, Number(root.contentHeight) || 1)
    readonly property real moduleAppearanceScale: 0.975 + 0.025 * Math.max(0, Math.min(1, root.moduleVisibilityProgress))

    function captureVisibilityGeometry() {
        var width = Math.max(0, Number(root.visibilitySlideDistanceX >= 0
            ? root.visibilitySlideDistanceX : root.animatedContentWidth) || 0)
        var height = Math.max(0, Number(root.visibilitySlideDistanceY >= 0
            ? root.visibilitySlideDistanceY : root.animatedContentHeight) || 0)

        activeVisibilityHiddenX = activeVisibilityStyle === "slideLeft" ? -width
            : activeVisibilityStyle === "slideRight" ? width : 0
        activeVisibilityHiddenY = activeVisibilityStyle === "slideUp" ? -height
            : activeVisibilityStyle === "slideDown" ? height : 0
    }

    function applyVisibilityImmediately(shown) {
        transientVisibilityAnimation.stop()
        visibilityTransitionProgress = shown ? 0 : 1
        contentHost.visible = root.moduleEnabled && shown
        contentHost.enabled = root.moduleEnabled && shown
    }

    function startVisibilityTransition() {
        if (!root.visibilityControlEnabled || !root.moduleMotionReady)
            return

        var wasRunning = root.visibilityRunning
        var wasVisible = contentHost.visible
        if (!wasRunning) {
            activeVisibilityStyle = String(root.visibilityAnimationStyle || "fade")
            activeVisibilityProfile = String(root.visibilityAnimationProfile || "ease-out")
            activeVisibilityTransitionDuration = Math.max(0, Number(root.visibilityAnimationDuration) || 0)
            captureVisibilityGeometry()
        }

        transientVisibilityAnimation.stop()
        if (!root.moduleEnabled) {
            applyVisibilityImmediately(false)
            return
        }

        var targetProgress = root.visibilityShown ? 0 : 1
        visibilityTargetProgress = targetProgress

        if (!root.visibilityShown && !wasVisible) {
            applyVisibilityImmediately(false)
            return
        }

        if (activeVisibilityStyle === "none" || activeVisibilityTransitionDuration <= 0) {
            applyVisibilityImmediately(root.visibilityShown)
            return
        }

        if (root.visibilityShown) {
            contentHost.visible = true
            contentHost.enabled = true
            if (!wasVisible)
                visibilityTransitionProgress = 1
        } else {
            contentHost.visible = true
            contentHost.enabled = false
        }

        var remaining = Math.abs(targetProgress - Number(visibilityTransitionProgress))
        if (remaining <= 0.001) {
            applyVisibilityImmediately(root.visibilityShown)
            return
        }

        visibilityDurationForTransition = Math.max(1, Math.round(activeVisibilityTransitionDuration * remaining))
        transientVisibilityAnimation.start()
    }

    property int visibilityDurationForTransition: 250

    function handleModuleEnabledChange() {
        if (!root.moduleMotionReady) return
        if (root.visibilityControlEnabled) {
            if (!root.moduleEnabled) {
                root.moduleVisibilityProgress = 0
                applyVisibilityImmediately(false)
            } else {
                root.moduleVisibilityProgress = 1
                if (root.visibilityShown) {
                    visibilityTransitionProgress = 1
                    contentHost.visible = true
                    contentHost.enabled = true
                    startVisibilityTransition()
                } else {
                    applyVisibilityImmediately(false)
                }
            }
            return
        }
        if (root.moduleEnabled) {
            contentHost.visible = true
            contentHost.enabled = true
            root.moduleVisibilityProgress = 1
        } else {
            contentHost.enabled = false
            root.moduleVisibilityProgress = 0
        }
    }

    Component.onCompleted: {
        root.moduleMotionReady = true
        root.moduleVisibilityProgress = root.moduleEnabled ? 1 : 0
        if (root.visibilityControlEnabled) {
            activeVisibilityStyle = String(root.visibilityAnimationStyle || "fade")
            activeVisibilityProfile = String(root.visibilityAnimationProfile || "ease-out")
            activeVisibilityTransitionDuration = Math.max(0, Number(root.visibilityAnimationDuration) || 0)
            captureVisibilityGeometry()
            visibilityTransitionProgress = root.visibilityShown ? 0 : 1
            contentHost.visible = root.moduleEnabled && root.visibilityShown
            contentHost.enabled = root.moduleEnabled && root.visibilityShown
        } else {
            contentHost.visible = root.moduleEnabled
            contentHost.enabled = root.moduleEnabled
        }
    }
    onModuleEnabledChanged: handleModuleEnabledChange()
    onVisibilityShownChanged: startVisibilityTransition()
    onVisibilityControlEnabledChanged: {
        if (!root.moduleMotionReady) return
        if (root.visibilityControlEnabled) startVisibilityTransition()
        else applyVisibilityImmediately(root.moduleEnabled)
    }
    onVisibilityAnimationStyleChanged: {
        if (!root.visibilityRunning && root.visibilityControlEnabled) {
            activeVisibilityStyle = String(root.visibilityAnimationStyle || "fade")
            captureVisibilityGeometry()
        }
    }
    onVisibilityAnimationProfileChanged: {
        if (!root.visibilityRunning && root.visibilityControlEnabled)
            activeVisibilityProfile = String(root.visibilityAnimationProfile || "ease-out")
    }
    onVisibilityAnimationDurationChanged: {
        if (!root.visibilityRunning && root.visibilityControlEnabled)
            activeVisibilityTransitionDuration = Math.max(0, Number(root.visibilityAnimationDuration) || 0)
    }
    onAnimatedContentWidthChanged: {
        if (!root.visibilityRunning && root.visibilityControlEnabled) captureVisibilityGeometry()
    }
    onAnimatedContentHeightChanged: {
        if (!root.visibilityRunning && root.visibilityControlEnabled) captureVisibilityGeometry()
    }

    Behavior on animatedContentWidth {
        enabled: root.moduleMotionReady
        NumberAnimation {
            duration: Config.animationDuration(190, "size")
            easing.type: Easing.OutCubic
        }
    }
    Behavior on animatedContentHeight {
        enabled: root.moduleMotionReady && root.animateContentHeight
        NumberAnimation {
            duration: Config.animationDuration(190, "size")
            easing.type: Easing.OutCubic
        }
    }
    Behavior on moduleVisibilityProgress {
        enabled: root.moduleMotionReady && !root.visibilityControlEnabled
        NumberAnimation {
            id: moduleVisibilityBehaviorAnimation
            duration: Config.animationDuration(180, "appearance")
            easing.type: Easing.OutCubic
            onFinished: {
                if (!root.moduleEnabled && root.moduleVisibilityProgress <= 0.001)
                    contentHost.visible = false
            }
        }
    }

    NumberAnimation {
        id: transientVisibilityAnimation
        target: root
        property: "visibilityTransitionProgress"
        to: root.visibilityTargetProgress
        duration: root.visibilityDurationForTransition
        easing.type: Config.animationEasingType(root.activeVisibilityProfile, root.visibilityShown ? "enter" : "exit")
        easing.bezierCurve: Config.animationBezierCurve(root.activeVisibilityProfile, root.visibilityShown ? "enter" : "exit")
        onFinished: {
            if (!root.visibilityControlEnabled || !root.moduleEnabled)
                return
            if (root.visibilityShown) {
                contentHost.visible = true
                contentHost.enabled = true
                root.visibilityTransitionProgress = 0
            } else {
                contentHost.visible = false
                contentHost.enabled = false
                root.visibilityTransitionProgress = 1
            }
        }
    }
    // Directional entry/exit animations may legitimately overshoot their
    // nominal geometry. Expand the transparent layer-shell surface only by
    // the curve's measured overflow, while keeping visible content at the
    // configured coordinates and preserving the original input geometry.
    property string visibilityAnimationStyle: "none"
    property string visibilityAnimationProfile: "ease-out"
    readonly property real visibilityOvershootFactor: AnimationCurves.overshootFactor(root.visibilityAnimationProfile)
    readonly property real visibilityOverscanX: (root.visibilityAnimationStyle === "slideLeft" || root.visibilityAnimationStyle === "slideRight")
        ? Math.ceil(Math.max(0, Number(root.animatedContentWidth) || 0) * root.visibilityOvershootFactor) : 0
    readonly property real visibilityOverscanY: (root.visibilityAnimationStyle === "slideUp" || root.visibilityAnimationStyle === "slideDown")
        ? Math.ceil(Math.max(0, Number(root.animatedContentHeight) || 0) * root.visibilityOvershootFactor) : 0
    readonly property real visualContentWidth: Math.max(1, Math.round(root.animatedContentWidth * root.surfaceScale))
    readonly property real visualContentHeight: Math.max(1, Math.round(root.animatedContentHeight * root.surfaceScale))
    readonly property real visibilityOverscanPhysicalX: Math.round(root.visibilityOverscanX * root.surfaceScale)
    readonly property real visibilityOverscanPhysicalY: Math.round(root.visibilityOverscanY * root.surfaceScale)
    property bool keyboardEnabled: false
    property bool backgroundBlurEnabled: root.moduleName !== "" && Settings.moduleBlurEnabled[root.moduleName] === true
    property int backgroundBlurRadius: Config.backgroundBlurRadius
    // Animated module windows keep their transparent layer-shell surface alive
    // to avoid compositor-level open/close fades overriding the module's
    // explicit "none" animation style. An empty input region makes a hidden
    // surface click-through, while blur follows the actually moving content.
    property bool manageInputMask: false
    property bool inputMaskEnabled: true
    property Item backgroundBlurItem: contentHost
    property bool backgroundBlurVisible: true
    property string moduleName: ""
    property bool layoutEditMode: false
    property bool settingsDragMode: false
    readonly property real surfaceScale: root.moduleName === "settings"
        ? Config.settingsUiScaleFactor() : Config.moduleUiScale()
    // Built-in modules share one width-to-presentation contract. The default
    // breakpoints use logical pixels, before surfaceScale is applied; modules
    // may opt into a fixed mode when their content requires it.
    property string presentationModeOverride: "auto"
    property int compactWidthBreakpoint: 260
    property int wideWidthBreakpoint: 420
    readonly property string presentationMode: ModulePresentation.resolveMode(
        root.animatedContentWidth,
        root.presentationModeOverride,
        root.compactWidthBreakpoint,
        root.wideWidthBreakpoint
    )
    property bool liveDragging: false
    signal layoutDragFinished()
    signal layoutDragCanceled()
    property var layoutEditor: null
    property real dragBaseGlobalX: 0
    property real dragBaseGlobalY: 0
    property real dragPressX: 0
    property real dragPressY: 0
    property string screenName: {
        if (root.settingsDragMode)
            return String(Settings.settingsMonitorName || Config.monitorName)
        var configured = root.moduleName && Settings.moduleMonitors ? Settings.moduleMonitors[root.moduleName] : ""
        return String(configured || Config.monitorName)
    }

    function screenMatchesName(screen, name) {
        if (!screen || !name) return false
        var wanted = String(name).trim().toLowerCase()
        return String(screen.name || "").trim().toLowerCase() === wanted
            || String(screen.model || "").trim().toLowerCase() === wanted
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
        if (!ScreenTopology.surfacesReady)
            return null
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

    function resolveScreen(name) {
        return ScreenTopology.resolveScreen(name, Config.monitorName)
    }

    readonly property var screen: ScreenTopology.resolveScreen(root.screenName || Config.monitorName, Config.monitorName)

    Connections {
        target: ScreenTopology
        function onSurfacesReadyChanged() {
            if (ScreenTopology.surfacesReady || !root.liveDragging)
                return
            if (root.layoutEditor)
                root.layoutEditor.endProxyDrag()
            if (!root.settingsDragMode)
                Settings.cancelGeometryDrag(root.moduleName)
            root.layoutDragCanceled()
            root.liveDragging = false
            contentHost.opacity = 1
        }
    }

    readonly property int stackOrder: ModuleBottomOrder.zValue(Settings.moduleBottomOrder, root.moduleName)
    // The shared Bottom PanelWindow owns the Wayland surface. Each module is
    // now a visual child positioned in that monitor's common coordinate space.
    property Item surfaceHost: null
    parent: root.surfaceHost
    x: root.offsetX - root.visibilityOverscanPhysicalX
    y: root.offsetY - root.visibilityOverscanPhysicalY
    width: Math.max(1, root.visualContentWidth + root.visibilityOverscanPhysicalX * 2)
    height: Math.max(1, root.visualContentHeight + root.visibilityOverscanPhysicalY * 2)
    z: root.stackOrder
    readonly property Item surfaceInputItem: {
        if (!root.moduleEnabled || !contentHost.visible || !contentHost.enabled) return null
        if (!root.manageInputMask) return root
        return root.inputMaskEnabled ? contentHost : null
    }
    readonly property Item surfaceBlurItem: root.moduleEnabled && root.backgroundBlurEnabled && root.backgroundBlurVisible
        ? root.backgroundBlurItem : null

    default property alias contentData: moduleVisualHost.data

    Item {
        id: contentHost
        // Read-only host context consumed by the root item of a built-in module.
        // `active` follows the owning layer-shell surface; hidden modules can
        // pause view-only work without destroying their persistent state.
        readonly property string presentationMode: root.presentationMode
        readonly property real widthBudget: root.animatedContentWidth
        readonly property bool active: root.moduleEnabled
        x: root.visibilityOverscanPhysicalX
            + Math.round(root.activeVisibilityHiddenX * root.visibilityTransitionProgress * root.surfaceScale)
        y: root.visibilityOverscanPhysicalY
            + Math.round(root.activeVisibilityHiddenY * root.visibilityTransitionProgress * root.surfaceScale)
        opacity: root.visibilityControlEnabled && root.activeVisibilityStyle === "fade"
            ? Math.max(0, Math.min(1, 1 - root.visibilityTransitionProgress)) : 1
        // Children keep their stored/logical dimensions; only the rendered
        // subtree and its input coordinates are scaled as one surface.
        width: root.animatedContentWidth
        height: root.animatedContentHeight
        scale: root.surfaceScale
        transformOrigin: Item.TopLeft
        z: 0

        Item {
            id: moduleVisualHost
            anchors.fill: parent
            readonly property string presentationMode: contentHost.presentationMode
            readonly property real widthBudget: contentHost.widthBudget
            readonly property bool active: contentHost.active
            opacity: root.moduleVisibilityProgress
            scale: root.moduleAppearanceScale
            transformOrigin: Item.Center
        }
    }

    Item {
        id: editOverlay
        // Keep every edit outline above every module's normal content, even
        // while the module roots themselves are reordered for runtime stacking.
        parent: root.surfaceHost
        x: root.offsetX
        y: root.offsetY
        width: root.visualContentWidth
        height: root.visualContentHeight
        visible: root.moduleEnabled && root.layoutEditMode && root.moduleName !== "" && !root.settingsDragMode
        z: 10000 + root.stackOrder

        Rectangle {
            id: editBorder
            anchors.fill: parent
            visible: !root.liveDragging
            color: "transparent"
            border.color: Config.accent
            border.width: Math.max(2, Math.round((Config.frameBorderWidth + 1) * root.surfaceScale))
            radius: Math.round(Config.scaledCornerRadius(Config.frameRadius) * root.surfaceScale)
            antialiasing: true
        }

        Rectangle {
            id: editLabelBox
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Math.round(5 * root.surfaceScale)
            visible: !root.liveDragging
            width: editLabel.implicitWidth + Math.round(14 * root.surfaceScale)
            height: editLabel.implicitHeight + Math.round(8 * root.surfaceScale)
            radius: Math.round(4 * root.surfaceScale)
            color: Config.accent
            border.color: Config.accent
            border.width: Math.max(1, Math.round(root.surfaceScale))

            Text {
                id: editLabel
                anchors.centerIn: parent
                text: root.moduleName
                color: Config.black
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(11)
                font.bold: true
            }
        }

        MouseArea {
            id: editDragArea
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            preventStealing: true
            hoverEnabled: true

            function finishDrag(mouseX, mouseY) {
                if (!root.liveDragging)
                    return

                var currentGlobalX = root.dragBaseGlobalX + (Number(mouseX) - root.dragPressX)
                var currentGlobalY = root.dragBaseGlobalY + (Number(mouseY) - root.dragPressY)
                var currentScreen = root.findScreenForGlobalPoint(
                    currentGlobalX + root.visualContentWidth / 2,
                    currentGlobalY + root.visualContentHeight / 2
                )
                var targetName = root.screenStorageName(currentScreen)
                var localX = currentGlobalX - Number(currentScreen && currentScreen.x || 0)
                var localY = currentGlobalY - Number(currentScreen && currentScreen.y || 0)

                if (root.layoutEditor)
                    root.layoutEditor.endProxyDrag()

                Settings.endGeometryDrag(root.moduleName, targetName, localX, localY)

                root.liveDragging = false
                Qt.callLater(function() {
                    contentHost.opacity = 1
                })
            }

            onPressed: function(mouse) {
                if (!root.layoutEditMode || root.liveDragging)
                    return

                root.dragPressX = Number(mouse.x)
                root.dragPressY = Number(mouse.y)
                root.dragBaseGlobalX = Number(root.screen && root.screen.x || 0) + Number(root.offsetX)
                root.dragBaseGlobalY = Number(root.screen && root.screen.y || 0) + Number(root.offsetY)
                root.liveDragging = true
                if (root.settingsDragMode)
                    Settings.beginSettingsGeometryDrag()
                else
                    Settings.beginGeometryDrag(root.moduleName)

                var startGlobalX = root.dragBaseGlobalX
                var startGlobalY = root.dragBaseGlobalY
                if (root.layoutEditor) {
                    root.layoutEditor.beginProxyDrag(
                        root.moduleName,
                        startGlobalX,
                        startGlobalY,
                        root.visualContentWidth,
                        root.visualContentHeight
                    )
                }

                contentHost.grabToImage(function(result) {
                    if (!root.liveDragging) {
                        contentHost.opacity = 1
                        return
                    }
                    contentHost.opacity = 0
                    if (root.layoutEditor)
                        root.layoutEditor.setProxySource(result.url)
                }, Qt.size(Math.max(1, Math.round(root.visualContentWidth)), Math.max(1, Math.round(root.visualContentHeight))))
            }

            onPositionChanged: function(mouse) {
                if (!pressed || !root.liveDragging)
                    return

                var currentGlobalX = root.dragBaseGlobalX + (Number(mouse.x) - root.dragPressX)
                var currentGlobalY = root.dragBaseGlobalY + (Number(mouse.y) - root.dragPressY)
                if (root.layoutEditor)
                    root.layoutEditor.updateProxyDrag(
                        currentGlobalX,
                        currentGlobalY,
                        root.visualContentWidth,
                        root.visualContentHeight
                    )
            }

            onReleased: function(mouse) {
                finishDrag(mouse.x, mouse.y)
            }

            onCanceled: function() {
                if (!root.liveDragging)
                    return
                if (root.layoutEditor)
                    root.layoutEditor.endProxyDrag()
                if (!root.settingsDragMode)
                    Settings.cancelGeometryDrag(root.moduleName)
                root.layoutDragCanceled()
                root.liveDragging = false
                contentHost.opacity = 1
            }
        }
    }

}
