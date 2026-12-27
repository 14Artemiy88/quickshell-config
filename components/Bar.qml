import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."
import "../js/bar/BarModel.js" as BarModel
import "../js/bar/BarSettings.js" as BarSettings
import "primitives" as Primitives
import "bar" as BarComponents

// A single informational Bar lives on its configured module monitor.
// It participates in the shared Modules geometry and Smart Editing workflow.
PanelWindow {
    id: root

    property bool layoutEditMode: false
    property var layoutEditor: null
    property bool layoutDragging: false
    property bool layoutDragHidden: false
    property real layoutDragPressX: 0
    property real layoutDragPressY: 0
    property real layoutDragBaseGlobalX: 0
    property real layoutDragBaseGlobalY: 0

    readonly property string desktopEnvironment: String(
        Quickshell.env("XDG_CURRENT_DESKTOP") || Quickshell.env("XDG_SESSION_DESKTOP") || "")
    readonly property bool plasmaSession: desktopEnvironment.toUpperCase().indexOf("KDE") >= 0
        || desktopEnvironment.toUpperCase().indexOf("PLASMA") >= 0
        || String(Quickshell.env("KDE_FULL_SESSION") || "").toLowerCase() === "true"
    readonly property var barOptions: BarSettings.normalize(Settings.barSettings)
    readonly property int applicationIconSize: barOptions.applicationIconSize
    readonly property int applicationTileWidth: Math.max(27, applicationIconSize + 6)
    readonly property int applicationTileHeight: Math.max(28, applicationIconSize + 7)
    readonly property var systemTrayItemsModel: systemTrayBackend.item ? systemTrayBackend.item.model : null
    readonly property var systemTrayItems: systemTrayBackend.item ? systemTrayBackend.item.items : []
    readonly property int systemTrayItemCount: systemTrayBackend.item ? systemTrayBackend.item.count : 0
    readonly property int systemTrayIconSize: Math.max(14, Math.min(20, applicationIconSize))
    readonly property int systemTrayCellSize: systemTrayIconSize + 6
    readonly property bool barOnRight: capsuleLeft > availableScreenWidth / 2
    readonly property bool barOnBottom: capsuleTop > availableScreenHeight / 2
    readonly property var targetScreen: ScreenTopology.resolveScreen(
        String((Settings.moduleMonitors || {}).bar || Config.monitorName || ""), Config.monitorName)
    readonly property var panelGeometry: Settings.geometryForLayout("bar")
    readonly property bool verticalOrientation: barOptions.orientation === "vertical"
    // Width is the main-axis length limit (automatic when 0); Height is the
    // cross-axis thickness. This keeps the same geometry fields useful in both
    // orientations without changing existing horizontal profiles.
    readonly property real configuredCapsuleWidth: Math.max(0, Number(panelGeometry[2]) || 0)
    // A stored height of zero selects content-sized thickness. Missing or
    // invalid values retain the established 34px default.
    readonly property real configuredCapsuleHeight: {
        var value = Number(panelGeometry[3])
        return isFinite(value) && value >= 0 ? Math.min(100, Math.round(value)) : 34
    }
    readonly property real availableScreenWidth: Math.max(1, Number(targetScreen && targetScreen.width) || 1920)
    readonly property real availableScreenHeight: Math.max(1, Number(targetScreen && targetScreen.height) || 1080)
    readonly property real maximumCapsuleWidth: verticalOrientation
        ? Math.max(1, availableScreenWidth - 16)
        : (configuredCapsuleWidth > 0
            ? Math.min(Math.max(1, availableScreenWidth - 16), configuredCapsuleWidth)
            : Math.max(0, availableScreenWidth - 334))
    readonly property real maximumCapsuleLength: verticalOrientation
        ? (configuredCapsuleWidth > 0
            ? Math.min(Math.max(1, availableScreenHeight - 16), configuredCapsuleWidth)
            : Math.max(1, availableScreenHeight - 32))
        : maximumCapsuleWidth
    readonly property real applicationCapacityScreenWidth: configuredCapsuleWidth > 0
        ? (verticalOrientation ? maximumCapsuleLength : maximumCapsuleWidth + 334)
        : (verticalOrientation ? maximumCapsuleLength + 32 : availableScreenWidth)
    readonly property var runningApplications: barOptions.showApplications !== false
        ? (plasmaSession
            ? (plasmaTasksBackend.item ? plasmaTasksBackend.item.applications : [])
            : BarModel.runningApplications(
                ToplevelManager.toplevels.values || [], targetScreen, ScreenTopology.firstScreen()))
        : []
    readonly property bool applicationListTargetVisible: barOptions.showApplications !== false
        && runningApplications.length > 0
    readonly property bool systemTrayTargetVisible: barOptions.showSystemTray !== false
        && systemTrayItemCount > 0
    property var applicationSnapshot: []
    readonly property bool keyboardIndicatorTargetVisible: barOptions.showKeyboardLayout !== false
        && BarStatus.keyboardState === "available"
    readonly property bool updatesIndicatorTargetVisible: barOptions.showUpdates !== false
        && BarStatus.updatesState === "available" && BarStatus.updatesCount > 0
    readonly property bool gmailIndicatorTargetVisible: barOptions.showGmail !== false
        && BarModel.gmailIndicatorVisible(BarStatus.gmail)
    readonly property var widgetOrder: barOptions.widgetOrder
    readonly property var targetWidgetProgress: ({
        applications: applicationSnapshot.length > 0 || applicationListTargetVisible ? 1 : 0,
        systemTray: systemTrayTargetVisible ? 1 : systemTraySlot.normalizedProgress,
        keyboard: keyboardIndicatorTargetVisible ? 1 : keyboardIndicatorSlot.normalizedProgress,
        updates: updatesIndicatorTargetVisible ? 1 : updatesIndicatorSlot.normalizedProgress,
        gmail: gmailIndicatorTargetVisible ? 1 : gmailIndicatorTarget.normalizedProgress
    })
    // Current, animated visibility progress is used for content-sized height.
    // The target progress above intentionally reserves capacity early and would
    // make automatic thickness jump ahead of the actual entrance transition.
    readonly property var widgetVisibilityProgress: ({
        applications: appsVisibilitySlot.normalizedProgress,
        systemTray: systemTraySlot.normalizedProgress,
        keyboard: keyboardIndicatorSlot.normalizedProgress,
        updates: updatesIndicatorSlot.normalizedProgress,
        gmail: gmailIndicatorTarget.normalizedProgress
    })
    readonly property var targetStatusSizes: ({
        systemTray: verticalOrientation
            ? (systemTrayTargetVisible ? systemTraySlot.contentHeight : systemTraySlot.height)
            : (systemTrayTargetVisible ? systemTraySlot.contentWidth : systemTraySlot.width),
        keyboard: verticalOrientation
            ? (keyboardIndicatorTargetVisible ? keyboardIndicatorSlot.contentHeight : keyboardIndicatorSlot.height)
            : (keyboardIndicatorTargetVisible ? keyboardIndicatorSlot.contentWidth : keyboardIndicatorSlot.width),
        updates: verticalOrientation
            ? (updatesIndicatorTargetVisible ? updatesIndicatorSlot.contentHeight : updatesIndicatorSlot.height)
            : (updatesIndicatorTargetVisible ? updatesIndicatorSlot.contentWidth : updatesIndicatorSlot.width),
        gmail: verticalOrientation
            ? (gmailIndicatorTargetVisible ? gmailIndicatorTarget.contentHeight : gmailIndicatorTarget.height)
            : (gmailIndicatorTargetVisible ? gmailIndicatorTarget.contentWidth : gmailIndicatorTarget.width)
    })
    // App slot dimensions grow with the profile-backed icon size; the default
    // 21px icon retains the established 27x28 slot and 7px inter-slot gap.
    readonly property int maximumApplicationSlots: applicationSnapshot.length === 0 ? 0
        : (verticalOrientation
            ? BarModel.applicationSlotsForVerticalBarWidgetOrder(maximumCapsuleLength, targetStatusSizes, widgetOrder, targetWidgetProgress, applicationIconSize)
            : BarModel.applicationSlotsForBarWidgetOrder(applicationCapacityScreenWidth, targetStatusSizes, widgetOrder, targetWidgetProgress, applicationIconSize))
    readonly property var displayApplications: BarModel.fitRunningApplications(
        applicationSnapshot, maximumApplicationSlots)
    readonly property real appVisibilityProgress: appsVisibilitySlot.normalizedProgress
    readonly property real indicatorVisibilityProgress: Math.max(
        systemTraySlot.normalizedProgress,
        Math.max(keyboardIndicatorSlot.normalizedProgress,
            Math.max(updatesIndicatorSlot.normalizedProgress, gmailIndicatorTarget.normalizedProgress)))
    readonly property real capsuleInsetProgress: widgetLayout.insetProgress
    readonly property var widgetLayout: BarModel.barWidgetLayout(widgetOrder, ({
        applications: verticalOrientation ? appsVisibilitySlot.height : appsVisibilitySlot.width,
        systemTray: verticalOrientation ? systemTraySlot.height : systemTraySlot.width,
        keyboard: verticalOrientation ? keyboardIndicatorSlot.height : keyboardIndicatorSlot.width,
        updates: verticalOrientation ? updatesIndicatorSlot.height : updatesIndicatorSlot.width,
        gmail: verticalOrientation ? gmailIndicatorTarget.height : gmailIndicatorTarget.width
    }), ({
        applications: appVisibilityProgress,
        systemTray: systemTraySlot.normalizedProgress,
        keyboard: keyboardIndicatorSlot.normalizedProgress,
        updates: updatesIndicatorSlot.normalizedProgress,
        gmail: gmailIndicatorTarget.normalizedProgress
    }))
    readonly property real verticalPreferredCrossWidth: BarModel.barWidgetCrossSize(({
        applications: appsVisibilitySlot.contentWidth,
        systemTray: systemTraySlot.contentWidth,
        keyboard: keyboardIndicatorSlot.contentWidth,
        updates: updatesIndicatorSlot.contentWidth,
        gmail: gmailIndicatorTarget.contentWidth
    }), widgetVisibilityProgress) + 20 * capsuleInsetProgress
    readonly property real capsulePreferredWidth: verticalOrientation
        ? verticalPreferredCrossWidth : widgetLayout.totalWidth + 20 * capsuleInsetProgress
    readonly property real automaticCapsuleHeight: BarModel.barWidgetCrossSize(({
        applications: appsVisibilitySlot.contentHeight,
        systemTray: systemTraySlot.contentHeight,
        keyboard: keyboardIndicatorSlot.contentHeight,
        updates: updatesIndicatorSlot.contentHeight,
        gmail: gmailIndicatorTarget.contentHeight
    }), targetWidgetProgress) + 20 * capsuleInsetProgress
    readonly property real capsulePreferredHeight: verticalOrientation
        ? widgetLayout.totalWidth + 20 * capsuleInsetProgress
        : (configuredCapsuleHeight === 0 ? automaticCapsuleHeight : configuredCapsuleHeight)
    readonly property real capsuleWidth: verticalOrientation
        ? Math.min(maximumCapsuleWidth, Math.max(configuredCapsuleHeight, capsulePreferredWidth))
        : Math.min(maximumCapsuleWidth, capsulePreferredWidth)
    readonly property real capsuleHeight: verticalOrientation
        ? Math.min(maximumCapsuleLength, capsulePreferredHeight) : capsulePreferredHeight
    readonly property real capsuleLeft: {
        var configured = Number(panelGeometry[0])
        var wanted = isFinite(configured) && configured > -10000
            ? configured : availableScreenWidth - capsuleWidth - 8
        return Math.max(0, Math.min(Math.max(0, availableScreenWidth - capsuleWidth), wanted))
    }
    readonly property real capsuleTop: {
        var configured = Number(panelGeometry[1])
        var screenHeight = Math.max(1, Number(targetScreen && targetScreen.height) || 1080)
        var wanted = isFinite(configured) && configured > -10000 ? configured : 4
        return Math.max(0, Math.min(Math.max(0, screenHeight - capsuleHeight), wanted))
    }
    readonly property real widgetDividerX: 10 * capsuleInsetProgress + widgetLayout.divider.x
    readonly property real widgetDividerY: 10 * capsuleInsetProgress + widgetLayout.divider.x
    readonly property real widgetDividerProgress: widgetLayout.divider.progress
    readonly property real systemTrayDividerX: 10 * capsuleInsetProgress + widgetLayout.systemTrayDivider.x
    readonly property real systemTrayDividerY: 10 * capsuleInsetProgress + widgetLayout.systemTrayDivider.x
    readonly property real systemTrayDividerProgress: widgetLayout.systemTrayDivider.progress

    function widgetX(widgetId) {
        var position = Number(root.widgetLayout.positions[String(widgetId)])
        return 10 * root.capsuleInsetProgress + (Number.isFinite(position) ? position : 0)
    }

    function widgetY(widgetId) {
        var position = Number(root.widgetLayout.positions[String(widgetId)])
        return 10 * root.capsuleInsetProgress + (Number.isFinite(position) ? position : 0)
    }

    function activateApplication(application) {
        if (!application || application.overflow === true || root.layoutEditMode) return

        if (root.plasmaSession) {
            var backend = plasmaTasksBackend.item
            if (!backend || typeof backend.activateApplication !== "function") {
                console.warn("Bar: Plasma task activation backend is unavailable")
                return
            }
            backend.activateApplication(application.taskRow, application.appId, application.launcherUrl, application.taskTitle)
            return
        }

        var toplevel = BarModel.toplevelForApplication(
            ToplevelManager.toplevels.values || [], application.appId,
            root.targetScreen, ScreenTopology.firstScreen())
        if (!toplevel) return
        try {
            if (toplevel.minimized === true) toplevel.minimized = false
            toplevel.activate()
        } catch (error) {
            console.warn("Bar: could not activate application window: " + error)
        }
    }

    function syncApplicationSnapshot() {
        if (root.applicationListTargetVisible)
            root.applicationSnapshot = root.runningApplications.slice(0)
    }

    function clearApplicationSnapshotAfterExit() {
        if (!root.applicationListTargetVisible)
            root.applicationSnapshot = []
    }

    function publishRuntimeGeometry() {
        Settings.barRuntimeGeometry = [
            Math.round(root.capsuleLeft), Math.round(root.capsuleTop),
            Math.round(root.capsuleWidth), Math.round(root.capsuleHeight)
        ]
    }

    function screenStorageName(screen) {
        if (!screen) return ""
        if (screen.name && String(screen.name).trim() !== "") return String(screen.name)
        if (screen.model && String(screen.model).trim() !== "") return String(screen.model)
        return ""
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
        if (!root.layoutEditMode || root.layoutDragging || !root.layoutEditor || !root.targetScreen)
            return
        root.layoutDragPressX = Number(mouse.x)
        root.layoutDragPressY = Number(mouse.y)
        root.layoutDragBaseGlobalX = Number(root.targetScreen.x || 0) + root.capsuleLeft
        root.layoutDragBaseGlobalY = Number(root.targetScreen.y || 0) + root.capsuleTop
        root.layoutDragging = true
        root.layoutDragHidden = false
        Settings.beginGeometryDrag("bar")
        Settings.updateGeometryDrag("bar", root.capsuleLeft, root.capsuleTop)
        root.layoutEditor.beginProxyDrag(
            "Bar", root.layoutDragBaseGlobalX, root.layoutDragBaseGlobalY,
            root.capsuleWidth, root.capsuleHeight
        )
        capsule.grabToImage(function(result) {
            if (!root.layoutDragging) return
            root.layoutDragHidden = true
            if (root.layoutEditor) root.layoutEditor.setProxySource(result.url)
        }, Qt.size(Math.max(1, Math.round(root.capsuleWidth)), Math.max(1, Math.round(root.capsuleHeight))))
    }

    function updateLayoutDrag(mouse) {
        if (!root.layoutEditMode || !root.layoutDragging || !root.layoutEditor) return
        var globalX = root.layoutDragBaseGlobalX + Number(mouse.x) - root.layoutDragPressX
        var globalY = root.layoutDragBaseGlobalY + Number(mouse.y) - root.layoutDragPressY
        root.layoutEditor.updateProxyDrag(globalX, globalY, root.capsuleWidth, root.capsuleHeight)
    }

    function finishLayoutDrag(mouseX, mouseY) {
        if (!root.layoutDragging) return
        var globalX = root.layoutDragBaseGlobalX + Number(mouseX) - root.layoutDragPressX
        var globalY = root.layoutDragBaseGlobalY + Number(mouseY) - root.layoutDragPressY
        var target = root.findScreenForGlobalPoint(
            globalX + root.capsuleWidth / 2, globalY + root.capsuleHeight / 2)
        var monitorName = root.screenStorageName(target)
        if (!target || !ScreenTopology.isCurrentScreen(target) || !monitorName) {
            root.cancelLayoutDrag()
            return
        }
        var localX = Math.round(globalX - Number(target.x || 0))
        var localY = Math.round(globalY - Number(target.y || 0))
        if (root.layoutEditor) root.layoutEditor.endProxyDrag()
        Settings.updateGeometryDrag("bar", localX, localY)
        Settings.endGeometryDrag("bar", monitorName, localX, localY)
        root.layoutDragging = false
        root.layoutDragHidden = false
    }

    function cancelLayoutDrag() {
        if (!root.layoutDragging) return
        if (root.layoutEditor) root.layoutEditor.endProxyDrag()
        Settings.cancelGeometryDrag("bar")
        root.layoutDragging = false
        root.layoutDragHidden = false
    }

    onRunningApplicationsChanged: syncApplicationSnapshot()
    onApplicationListTargetVisibleChanged: syncApplicationSnapshot()
    onCapsuleLeftChanged: publishRuntimeGeometry()
    onCapsuleTopChanged: publishRuntimeGeometry()
    onCapsuleWidthChanged: publishRuntimeGeometry()
    onCapsuleHeightChanged: publishRuntimeGeometry()
    onLayoutEditModeChanged: {
        if (!root.layoutEditMode) root.cancelLayoutDrag()
    }

    Component.onCompleted: {
        syncApplicationSnapshot()
        publishRuntimeGeometry()
    }

    Connections {
        target: ScreenTopology
        function onSurfacesReadyChanged() {
            if (!ScreenTopology.surfacesReady) root.cancelLayoutDrag()
        }
    }

    screen: targetScreen
    visible: Settings.loaded && Settings.bar && ScreenTopology.surfacesReady && targetScreen !== null
    color: "transparent"
    implicitWidth: Math.max(1, capsuleWidth)
    implicitHeight: Math.max(1, capsuleHeight)
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    anchors {
        top: true
        left: true
    }
    margins.left: root.capsuleLeft
    margins.top: root.capsuleTop
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-widgets-bar"

    // KWin does not implement the wlr foreign-toplevel protocol used by
    // ToplevelManager. Load Plasma's read-only TaskManager model only in
    // KDE sessions so other compositors never need the KDE QML module.
    // SystemTray is lazy-loaded so disabled Bar instances do not register a
    // StatusNotifierHost or subscribe to tray D-Bus activity.
    Loader {
        id: systemTrayBackend
        active: root.barOptions.showSystemTray !== false
        source: "bar/SystemTrayBackend.qml"
    }

    BarComponents.SystemTrayMenu {
        id: systemTrayMenu
        verticalOrientation: root.verticalOrientation
        barOnRight: root.barOnRight
        barOnBottom: root.barOnBottom
        menuFont: root.barOptions.systemTrayMenuFont
        menuFontSize: root.barOptions.systemTrayMenuFontSize
        menuHorizontalPadding: root.barOptions.systemTrayMenuHorizontalPadding
        menuVerticalPadding: root.barOptions.systemTrayMenuVerticalPadding
        menuOffset: root.barOptions.systemTrayMenuOffset
    }

    Loader {
        id: plasmaTasksBackend
        active: root.plasmaSession && root.barOptions.showApplications !== false
        source: "bar/PlasmaTasksBackend.qml"
        onStatusChanged: {
            if (status === Loader.Error && root.plasmaSession)
                console.warn("Bar: could not load org.kde.taskmanager; running application icons are unavailable")
        }
    }

    // Keep the Bar click-through except over the running-app strip, System Tray,
    // and Gmail. Other status indicators remain passive; Smart Editing captures the full capsule.
    mask: Region {
        Region { item: root.layoutEditMode ? capsule : (root.applicationListTargetVisible ? appsVisibilitySlot : null) }
        Region { item: root.layoutEditMode ? null : (root.systemTrayTargetVisible ? systemTraySlot : null) }
        Region { item: root.layoutEditMode ? null : gmailIndicatorTarget.inputRegion }
    }

    Rectangle {
        id: capsule
        x: 0
        y: 0
        width: root.width
        height: root.height
        clip: true
        radius: 12
        color: Settings.moduleBackgrounds.bar !== false
            ? Config.background : (root.layoutEditMode ? Qt.rgba(0.08, 0.1, 0.14, 0.52) : "transparent")
        border.width: root.layoutEditMode ? 2
            : (Settings.moduleFrames.bar !== false && Config.cardBordersEnabled ? 1 : 0)
        border.color: root.layoutEditMode ? Config.accent : Config.settingsBorder
        visible: width >= 24 || root.appVisibilityProgress < 0.999
            || root.indicatorVisibilityProgress < 0.999
        opacity: root.layoutDragHidden ? 0 : Math.max(root.appVisibilityProgress, root.indicatorVisibilityProgress)

        Item {
            id: appsViewport
            x: root.verticalOrientation ? (parent.width - appsVisibilitySlot.width) / 2 : root.widgetX("applications")
            y: root.verticalOrientation ? root.widgetY("applications") : 0
            width: appsVisibilitySlot.width
            height: root.verticalOrientation ? appsVisibilitySlot.height : parent.height
            clip: true

            Primitives.BarVisibilitySlot {
                id: appsVisibilitySlot
                x: 0
                y: root.verticalOrientation ? 0 : (parent.height - height) / 2
                vertical: root.verticalOrientation
                shown: root.applicationListTargetVisible
                contentWidth: root.verticalOrientation ? Math.max(root.applicationTileWidth, appsRow.implicitWidth) : appsRow.implicitWidth
                contentHeight: Math.max(root.applicationTileHeight, appsRow.implicitHeight)
                onHidden: root.clearApplicationSnapshotAfterExit()

                Grid {
                    id: appsRow
                    x: root.verticalOrientation ? (parent.width - implicitWidth) / 2 : 0
                    y: root.verticalOrientation ? 0 : (parent.height - implicitHeight) / 2
                    columns: root.verticalOrientation ? 1 : Math.max(1, root.displayApplications.length)
                    spacing: 7

                    Repeater {
                        model: root.displayApplications
                        delegate: Item {
                            id: appIndicator
                            required property var modelData
                            width: root.applicationTileWidth
                            height: root.applicationTileHeight
                            readonly property bool overflowOnly: modelData.overflow === true
                            Accessible.name: overflowOnly
                                ? String(modelData.count || 0) + " other applications"
                                : String(modelData.appName || modelData.appId || "Application")
                            function resolveDesktopEntry() {
                                var candidates = BarModel.plasmaDesktopEntryCandidates(
                                    modelData.appId || "", modelData.launcherUrl || "")
                                for (var i = 0; i < candidates.length; ++i) {
                                    var entry = null
                                    try { entry = DesktopEntries.byId(candidates[i]) } catch (error) {}
                                    if (entry && String(entry.icon || "").trim()) return entry
                                }
                                return null
                            }
                            readonly property var desktopEntry: overflowOnly ? null : resolveDesktopEntry()
                            readonly property string desktopIcon: desktopEntry && desktopEntry.icon
                                ? String(desktopEntry.icon).trim() : ""
                            readonly property string iconSource: desktopIcon
                                ? (BarModel.isDesktopEntryIconPath(desktopIcon)
                                    ? desktopIcon : String(Quickshell.iconPath(desktopIcon, true)))
                                : String(Quickshell.iconPath("application-x-executable", true))

                            Loader {
                                id: plasmaAppIcon
                                anchors.centerIn: parent
                                width: root.applicationIconSize
                                height: root.applicationIconSize
                                active: root.plasmaSession && !appIndicator.overflowOnly
                                source: active ? "bar/PlasmaTaskIcon.qml" : ""
                                property var taskIcon: appIndicator.modelData.taskIcon
                                onTaskIconChanged: if (item) item.icon = taskIcon
                                onLoaded: item.icon = taskIcon
                                visible: active && status === Loader.Ready && item.valid
                            }

                            Image {
                                id: appIcon
                                anchors.centerIn: parent
                                width: root.applicationIconSize
                                height: root.applicationIconSize
                                source: appIndicator.iconSource
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                visible: !appIndicator.overflowOnly
                                    && (!root.plasmaSession || plasmaAppIcon.status !== Loader.Ready || !plasmaAppIcon.item.valid)
                                    && status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: appIndicator.overflowOnly
                                text: "+" + String(appIndicator.modelData.count || 0)
                                color: Config.text
                                font.pixelSize: 10
                                font.bold: true
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !appIndicator.overflowOnly
                                    && appIcon.status !== Image.Ready
                                    && (!root.plasmaSession || plasmaAppIcon.status !== Loader.Ready || !plasmaAppIcon.item.valid)
                                text: String(appIndicator.modelData.appId || "?").charAt(0).toUpperCase()
                                color: Config.text
                                font.pixelSize: Math.max(10, Math.round(root.applicationIconSize * 0.62))
                                font.bold: true
                            }

                            Primitives.BarVisibilitySlot {
                                shown: root.barOptions.showActiveIndicator !== false
                                    && !appIndicator.overflowOnly && appIndicator.modelData.active === true
                                contentWidth: 12
                                contentHeight: 2
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 1
                                    color: Config.accent
                                }
                            }

                            Primitives.BarVisibilitySlot {
                                shown: root.barOptions.showWindowCount !== false && !appIndicator.overflowOnly
                                    && Number(appIndicator.modelData.count || 0) > 1
                                    && Number(appIndicator.modelData.overflowCount || 0) === 0
                                contentWidth: 13
                                contentHeight: 13
                                anchors.right: parent.right
                                anchors.top: parent.top
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 7
                                    color: Config.accent
                                    Text {
                                        anchors.centerIn: parent
                                        text: String(appIndicator.modelData.count)
                                        color: Config.text
                                        font.pixelSize: 8
                                        font.bold: true
                                    }
                                }
                            }

                            Primitives.BarVisibilitySlot {
                                shown: root.barOptions.showWindowCount !== false && !appIndicator.overflowOnly
                                    && Number(appIndicator.modelData.overflowCount || 0) > 0
                                contentWidth: 17
                                contentHeight: 13
                                anchors.right: parent.right
                                anchors.top: parent.top
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 7
                                    color: Config.accent
                                    Text {
                                        anchors.centerIn: parent
                                        text: "+" + String(appIndicator.modelData.overflowCount)
                                        color: Config.text
                                        font.pixelSize: 7
                                        font.bold: true
                                    }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                z: 20
                                enabled: root.applicationListTargetVisible && !appIndicator.overflowOnly && !root.layoutEditMode
                                visible: enabled
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                Accessible.role: Accessible.Button
                                Accessible.name: String(appIndicator.modelData.appName || appIndicator.modelData.appId || "Application")
                                onClicked: root.activateApplication(appIndicator.modelData)
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            id: indicatorDivider
            x: root.verticalOrientation ? (parent.width - 18) / 2 : root.widgetDividerX
            y: root.verticalOrientation ? root.widgetDividerY : (parent.height - 18) / 2
            width: root.verticalOrientation ? 18 * root.widgetDividerProgress
                : (root.widgetDividerProgress > 0.001 ? 1 : 0)
            height: root.verticalOrientation ? (root.widgetDividerProgress > 0.001 ? 1 : 0) : 18
            radius: 1
            color: Config.textMuted
            opacity: 0.45 * root.widgetDividerProgress
            visible: root.widgetDividerProgress > 0.001
        }

        Rectangle {
            id: systemTrayDivider
            x: root.verticalOrientation ? (parent.width - 18) / 2 : root.systemTrayDividerX
            y: root.verticalOrientation ? root.systemTrayDividerY : (parent.height - 18) / 2
            width: root.verticalOrientation ? 18 * root.systemTrayDividerProgress
                : (root.systemTrayDividerProgress > 0.001 ? 1 : 0)
            height: root.verticalOrientation ? (root.systemTrayDividerProgress > 0.001 ? 1 : 0) : 18
            radius: 1
            color: Config.textMuted
            opacity: 0.45 * root.systemTrayDividerProgress
            visible: root.systemTrayDividerProgress > 0.001
        }

        Item {
            id: indicatorsRow
            anchors.fill: parent

            Primitives.BarVisibilitySlot {
                id: systemTraySlot
                x: root.verticalOrientation ? (parent.width - width) / 2 : root.widgetX("systemTray")
                y: root.verticalOrientation ? root.widgetY("systemTray") : (parent.height - height) / 2
                vertical: root.verticalOrientation
                shown: root.systemTrayTargetVisible
                contentWidth: systemTrayContent.implicitWidth
                contentHeight: systemTrayContent.implicitHeight

                Item {
                    id: systemTrayContent
                    anchors.fill: parent
                    implicitWidth: systemTrayGrid.implicitWidth
                    implicitHeight: systemTrayGrid.implicitHeight

                    Grid {
                        id: systemTrayGrid
                        columns: root.verticalOrientation ? 1 : Math.max(1, root.systemTrayItemCount)
                        spacing: 2

                        Repeater {
                            model: root.systemTrayItemsModel
                            delegate: Item {
                                id: systemTrayDelegate
                                required property var modelData
                                width: root.systemTrayCellSize
                                height: root.systemTrayCellSize
                                Accessible.role: Accessible.Button
                                Accessible.name: String(modelData.tooltipTitle || modelData.title || modelData.id || "System tray item")

                                Image {
                                    anchors.centerIn: parent
                                    width: root.systemTrayIconSize
                                    height: root.systemTrayIconSize
                                    source: String(systemTrayDelegate.modelData.icon || "")
                                    sourceSize.width: width
                                    sourceSize.height: height
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    asynchronous: true
                                }

                                MouseArea {
                                    id: systemTrayMouse
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    Accessible.role: Accessible.Button
                                    Accessible.name: String(systemTrayDelegate.modelData.tooltipTitle || systemTrayDelegate.modelData.title || systemTrayDelegate.modelData.id || "System tray item")

                                    function displayThemedMenu() {
                                        var trayItem = systemTrayDelegate.modelData
                                        if (!trayItem || trayItem.hasMenu !== true || !trayItem.menu) return
                                        try {
                                            systemTrayMenu.openFor(trayItem.menu, systemTrayDelegate)
                                        } catch (error) {
                                            console.warn("Bar: could not open themed system tray menu for "
                                                + String(trayItem.id || "item") + ": " + error)
                                        }
                                    }

                                    onClicked: function(mouse) {
                                        var trayItem = systemTrayDelegate.modelData
                                        if (!trayItem || root.layoutEditMode) return
                                        try {
                                            if (mouse.button === Qt.RightButton) {
                                                displayThemedMenu()
                                            } else if (mouse.button === Qt.MiddleButton) {
                                                trayItem.secondaryActivate()
                                            } else if (mouse.button === Qt.LeftButton) {
                                                if (BarModel.systemTrayUsesMenuOnPrimary(trayItem)) displayThemedMenu()
                                                else trayItem.activate()
                                            }
                                        } catch (error) {
                                            console.warn("Bar: system tray action failed for "
                                                + String(trayItem.id || "item") + ": " + error)
                                        }
                                    }

                                    onWheel: function(wheel) {
                                        var trayItem = systemTrayDelegate.modelData
                                        if (!trayItem) return
                                        try {
                                            if (wheel.angleDelta.x !== 0)
                                                trayItem.scroll(wheel.angleDelta.x, true)
                                            else if (wheel.angleDelta.y !== 0)
                                                trayItem.scroll(wheel.angleDelta.y, false)
                                            wheel.accepted = true
                                        } catch (error) {
                                            console.warn("Bar: system tray scroll failed for "
                                                + String(trayItem.id || "item") + ": " + error)
                                        }
                                    }

                                }
                            }
                        }
                    }
                }
            }

            Primitives.BarVisibilitySlot {
                id: keyboardIndicatorSlot
                x: root.verticalOrientation ? (parent.width - width) / 2 : root.widgetX("keyboard")
                y: root.verticalOrientation ? root.widgetY("keyboard") : (parent.height - height) / 2
                vertical: root.verticalOrientation
                shown: root.keyboardIndicatorTargetVisible
                contentWidth: keyboardLayoutContent.implicitWidth
                contentHeight: keyboardLayoutContent.implicitHeight

                Item {
                    id: keyboardLayoutContent
                    anchors.fill: parent
                    readonly property real iconOffsetX: Number(root.barOptions.keyboardIconX) || 0
                    readonly property real iconOffsetY: Number(root.barOptions.keyboardIconY) || 0
                    implicitWidth: keyboardLayoutGlyph.implicitWidth + Math.abs(iconOffsetX) * 2
                    implicitHeight: Math.max(22, keyboardLayoutGlyph.implicitHeight + Math.abs(iconOffsetY) * 2)
                    Text {
                        id: keyboardLayoutGlyph
                        x: Math.abs(parent.iconOffsetX) + parent.iconOffsetX
                        y: Math.abs(parent.iconOffsetY) + parent.iconOffsetY
                        text: BarModel.keyboardIndicatorGlyph(root.barOptions, BarStatus)
                        color: String(root.barOptions.keyboardIconColor || "").trim() || Config.text
                        font.family: BarModel.keyboardIndicatorFont(root.barOptions, BarStatus) || Config.font
                        font.pixelSize: Math.max(6, Math.min(32, Number(root.barOptions.keyboardIconSize) || 12))
                        font.bold: true
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            Primitives.BarVisibilitySlot {
                id: updatesIndicatorSlot
                x: root.verticalOrientation ? (parent.width - width) / 2 : root.widgetX("updates")
                y: root.verticalOrientation ? root.widgetY("updates") : (parent.height - height) / 2
                vertical: root.verticalOrientation
                shown: root.updatesIndicatorTargetVisible
                contentWidth: updatesContent.implicitWidth
                contentHeight: updatesContent.implicitHeight

                Row {
                    id: updatesContent
                    anchors.fill: parent
                    spacing: 0
                    Item {
                        id: updatesIconContainer
                        visible: root.barOptions.updatesIconEnabled !== false
                        readonly property real iconOffsetX: Number(root.barOptions.updatesIconX) || 0
                        readonly property real iconOffsetY: Number(root.barOptions.updatesIconY) || 0
                        width: visible ? updatesGlyph.implicitWidth + Math.abs(iconOffsetX) * 2 : 0
                        height: visible ? updatesGlyph.implicitHeight + Math.abs(iconOffsetY) * 2 : 0

                        Text {
                            id: updatesGlyph
                            x: Math.abs(parent.iconOffsetX) + parent.iconOffsetX
                            y: Math.abs(parent.iconOffsetY) + parent.iconOffsetY
                            text: String(root.barOptions.updatesIcon || "↑")
                            color: String(root.barOptions.updatesIconColor || "").trim() || Config.accent
                            font.family: Config.font
                            font.pixelSize: Math.max(6, Math.min(32, Number(root.barOptions.updatesIconSize) || 15))
                            font.bold: true
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }

            Primitives.BarVisibilitySlot {
                id: gmailIndicatorTarget
                x: root.verticalOrientation ? (parent.width - width) / 2 : root.widgetX("gmail")
                y: root.verticalOrientation ? root.widgetY("gmail") : (parent.height - height) / 2
                vertical: root.verticalOrientation
                shown: root.gmailIndicatorTargetVisible
                contentWidth: gmailContent.implicitWidth
                contentHeight: gmailContent.implicitHeight
                interactive: true
                onClicked: {
                    if (!Qt.openUrlExternally("https://mail.google.com/"))
                        console.warn("Bar: could not open Gmail in the default browser")
                }

                Item {
                    id: gmailContent
                    readonly property var badgeLayout: BarModel.gmailBadgeLayout(
                        gmailIconSlot.width,
                        4 * gmailIconSlot.normalizedProgress,
                        gmailUnreadCount.implicitWidth,
                        gmailCountContent.textOffsetX)
                    implicitWidth: badgeLayout.width
                    implicitHeight: Math.max(gmailIconSlot.implicitHeight, gmailCountContent.implicitHeight)
                    width: implicitWidth
                    height: implicitHeight

                    Primitives.BarVisibilitySlot {
                        id: gmailIconSlot
                        x: gmailContent.badgeLayout.iconX
                        shown: root.barOptions.gmailIconEnabled !== false
                        contentWidth: gmailIconContent.implicitWidth
                        contentHeight: gmailIconContent.implicitHeight

                        Item {
                            id: gmailIconContent
                            anchors.fill: parent
                            readonly property real iconOffsetX: Number(root.barOptions.gmailIconX) || 0
                            readonly property real iconOffsetY: Number(root.barOptions.gmailIconY) || 0
                            implicitWidth: gmailIconGlyph.implicitWidth + Math.abs(iconOffsetX) * 2
                            implicitHeight: Math.max(22, gmailIconGlyph.implicitHeight + Math.abs(iconOffsetY) * 2)
                            Text {
                                id: gmailIconGlyph
                                x: Math.abs(parent.iconOffsetX) + parent.iconOffsetX
                                y: Math.abs(parent.iconOffsetY) + parent.iconOffsetY
                                text: String(root.barOptions.gmailIcon || "✉")
                                color: String(root.barOptions.gmailIconColor || "").trim()
                                    || (BarModel.gmailNeedsAttention(BarStatus.gmail) ? Config.tempWarm : Config.text)
                                font.family: Config.font
                                font.pixelSize: Math.max(6, Math.min(32, Number(root.barOptions.gmailIconSize) || 13))
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }

                    Item {
                        id: gmailCountContent
                        x: gmailContent.badgeLayout.countX
                        readonly property real textOffsetX: Number(root.barOptions.gmailCountTextX) || 0
                        readonly property real textOffsetY: Number(root.barOptions.gmailCountTextY) || 0
                        implicitWidth: gmailUnreadCount.implicitWidth
                        implicitHeight: Math.max(22, gmailUnreadCount.implicitHeight + Math.abs(textOffsetY) * 2)
                        width: implicitWidth
                        height: implicitHeight
                        Primitives.StyledText {
                            id: gmailUnreadCount
                            styleId: "gmailCountFont"
                            x: 0
                            y: Math.abs(parent.textOffsetY) + parent.textOffsetY
                            text: BarModel.gmailDisplayText(BarStatus.gmail)
                            color: String(root.barOptions.gmailCountTextColor || "").trim()
                                || (BarModel.gmailNeedsAttention(BarStatus.gmail) ? Config.tempWarm : Config.text)
                            font.family: String(root.barOptions.gmailCountFont || "").trim() || Config.font
                            font.pixelSize: Math.max(6, Math.min(48, Number(root.barOptions.gmailCountFontSize) || 11))
                            font.bold: true
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }
        }

        MouseArea {
            id: layoutDragArea
            anchors.fill: parent
            z: 10000
            visible: root.layoutEditMode
            enabled: root.layoutEditMode
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            Accessible.name: "Move Bar"
            onPressed: function(mouse) { root.beginLayoutDrag(mouse) }
            onPositionChanged: function(mouse) {
                if (pressed) root.updateLayoutDrag(mouse)
            }
            onReleased: function(mouse) { root.finishLayoutDrag(mouse.x, mouse.y) }
            onCanceled: root.cancelLayoutDrag()
        }
    }

    BackgroundEffect.blurRegion: Region {
        item: Settings.moduleBlurEnabled.bar === true && Settings.bar && root.visible ? capsule : null
        radius: Math.max(0, Number(Config.backgroundBlurRadius) || 0)
    }
}
