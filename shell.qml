import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "components"
import "components/mopidy" as MopidyComponents
import "components/settings"
import "services"
import "components/primitives" as Primitives
import "components/notifications" as NotificationComponents
import "components/osd"
import "components/hotkeys"
import "js/launcher/LauncherWallpaperPicker.js" as LauncherWallpaperPicker
import "js/timer/TimerFinishedNotification.js" as TimerFinishedNotification

ShellRoot {
    id: shell

    // Prune only old, redundant launcher-recovery snapshots. The script is
    // deliberately conservative and never removes active locks or user data.
    Process {
        id: storageCleanupProcess
        command: [Quickshell.shellDir + "/scripts/cleanup_storage"]
    }
    Component.onCompleted: storageCleanupProcess.running = true
    Clock { id: clock; active: Settings.loaded && (Settings.time || shell.dashboardVisible || ((shell.calendarVisible || Config.calendarAlwaysVisible) && Settings.calendar)) }
    SystemMonitor { id: monitor }
    SystemOsd { id: volumeOsd; presentationMode: "volume" }
    SystemOsd { id: mediaOsd; presentationMode: "media" }
    SystemOsd { id: dndOsd; presentationMode: "dnd" }
    // NotificationServer is backed by a process-wide C++ singleton. Do not
    // construct it until the user session bus has answered a real method call:
    // creating it before D-Bus is ready can leave its internal name watcher
    // uninitialized for the rest of this process.
    property bool notificationSessionBusReady: false
    property bool notificationBusProbeToolWarningShown: false
    // Keep the first readiness probe immediate, then back off only while the
    // user session bus is unavailable. Healthy desktop startup still performs
    // one probe; a missing bus/tool cannot spawn a helper every second forever.
    property int notificationSessionBusRetryDelay: 1000
    readonly property int notificationSessionBusMaxRetryDelay: 30000

    Process {
        id: notificationSessionBusProbe
        command: [Quickshell.shellDir + "/scripts/check_session_bus"]
        running: false
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: function(exitCode) {
            if (exitCode === 0) {
                shell.notificationSessionBusReady = true
                shell.notificationSessionBusRetryDelay = 1000
                notificationSessionBusRetryTimer.stop()
                console.info("NotificationServer: session D-Bus is ready")
                return
            }
            if (exitCode === 127 && !shell.notificationBusProbeToolWarningShown) {
                shell.notificationBusProbeToolWarningShown = true
                console.warn("NotificationServer: waiting for dbus-send or busctl to probe the session bus")
            }
            if (Settings.loaded && !shell.notificationSessionBusReady) {
                notificationSessionBusRetryTimer.interval = shell.notificationSessionBusRetryDelay
                shell.notificationSessionBusRetryDelay = Math.min(
                    shell.notificationSessionBusMaxRetryDelay,
                    Math.max(1000, shell.notificationSessionBusRetryDelay * 2))
                notificationSessionBusRetryTimer.restart()
            }
        }
    }

    Timer {
        id: notificationSessionBusRetryTimer
        interval: 1000
        repeat: false
        running: Settings.loaded && !shell.notificationSessionBusReady
        triggeredOnStart: true
        onTriggered: {
            if (!shell.notificationSessionBusReady && !notificationSessionBusProbe.running)
                notificationSessionBusProbe.running = true
        }
    }

    // Keep the bridge loaded after initialization even if the Notifications
    // module toggle is off. Destroying this Loader would not release the
    // process-wide D-Bus name; the toggle only gates UI-side acceptance and
    // cannot hand the D-Bus name to another daemon at runtime.
    Loader {
        id: notificationsModuleLoader
        active: Settings.loaded && shell.notificationSessionBusReady
        sourceComponent: Component { NotificationComponents.Notifications {} }
        onLoaded: {
            item.layoutEditor = moduleLayoutEditorWindow
            item.layoutEditMode = shell.layoutEditMode
            // NotificationServer is a process-wide singleton. If its session
            // D-Bus connection is lost and another owner takes the name, only
            // a full Quickshell process restart can recreate the server.
            Quickshell.execDetached([
                Quickshell.shellDir + "/scripts/notification-server-watchdog",
                String(Quickshell.processId)
            ])
        }
        onStatusChanged: {
            if (status === Loader.Error)
                console.warn("NotificationServer bridge failed to load; inspect the Quickshell log for QML errors.")
        }
    }
    Connections {
        target: shell
        function onLayoutEditModeChanged() {
            if (notificationsModuleLoader.item)
                notificationsModuleLoader.item.layoutEditMode = shell.layoutEditMode
        }
    }
    Loader {
        id: weatherLoader
        active: Settings.loaded && (Settings.weatherNow || Settings.weatherHourly || Settings.weatherDaily)
        sourceComponent: Component { Weather {} }
    }
    property bool calendarVisible: false
    property bool dashboardVisible: false
    property bool powerWindowVisible: false
    property bool mopidyVisible: false
    property bool settingsVisible: false
    property bool layoutEditMode: false
    property bool settingsMoveMode: false
    property bool mopidyTopReveal: false
    property bool networksVisible: false
    property string pendingLauncherMode: ""

    Connections {
        target: Settings
        function onDashboardChanged() {
            if (!Settings.dashboard)
                shell.dashboardVisible = false
        }
        function onPowerWindowChanged() {
            if (!Settings.powerWindow)
                shell.powerWindowVisible = false
        }
    }

    function hideLauncherSurface() {
        pendingLauncherMode = ""
        if (launcherLoader.status === Loader.Ready && launcherLoader.item && launcherLoader.item.launcherOpen)
            launcherLoader.item.hideLauncher()
    }

    function showSettings() {
        hideLauncherSurface()
        dashboardVisible = false
        powerWindowVisible = false
        settingsVisible = true
    }

    function toggleSettings() {
        if (settingsVisible) {
            settingsVisible = false
            return
        }
        showSettings()
    }

    function showDashboard() {
        if (!Settings.dashboard) return
        hideLauncherSurface()
        // Keep Settings open underneath Dashboard. The settings layer is
        // lowered while the overlay is active and restored when it closes.
        powerWindowVisible = false
        dashboardVisible = true
    }

    function showLauncherMode(modeName) {
        if (!Config.launcherEnabled) return
        // Settings remains open while Launcher is shown; its layer is lowered
        // temporarily so the launcher can receive pointer and keyboard input.
        dashboardVisible = false
        powerWindowVisible = false
        pendingLauncherMode = String(modeName || "apps")
        if (launcherLoader.status === Loader.Ready && launcherLoader.item) {
            const requestedMode = pendingLauncherMode
            pendingLauncherMode = ""
            launcherLoader.item.openMode(requestedMode)
            return
        }
        launcherLoader.active = true
    }

    function toggleLauncher() {
        if (!Config.launcherEnabled) return
        if (launcherLoader.status === Loader.Ready && launcherLoader.item && launcherLoader.item.launcherOpen) {
            launcherLoader.item.hideLauncher()
            return
        }
        showLauncherMode("default")
    }

    function showPowerWindow() {
        if (!Settings.powerWindow || layoutEditMode || settingsMoveMode) return
        hideLauncherSurface()
        dashboardVisible = false
        powerWindowVisible = true
    }

    function togglePowerWindow() {
        if (!Settings.powerWindow) return
        if (powerWindowVisible) {
            powerWindowVisible = false
            return
        }
        showPowerWindow()
    }

    Connections {
        target: mopidyWidget
        function onTopPanelHideRequested() {
            shell.mopidyTopReveal = false
        }
    }

    onLayoutEditModeChanged: {
        if (layoutEditMode) {
            settingsMoveMode = false
            settingsVisible = false
            if (Config.launcherEnabled) {
                launcherLoader.active = true
                Qt.callLater(function() {
                    if (shell.layoutEditMode && launcherLoader.status === Loader.Ready && launcherLoader.item)
                        launcherLoader.item.beginLayoutEdit()
                })
            }
        } else if (launcherLoader.status === Loader.Ready && launcherLoader.item) {
            launcherLoader.item.endLayoutEdit()
        }
    }

    onSettingsMoveModeChanged: {
        if (settingsMoveMode) {
            layoutEditMode = false
            settingsVisible = false
        }
    }

    Connections {
        target: Settings
        function onNetworksChanged() {
            if (!Settings.networks)
                shell.networksVisible = false
        }
    }

    Connections {
        target: Config
        function onNetworksAlwaysVisibleChanged() {
            if (Config.networksAlwaysVisible)
                shell.networksVisible = false
        }
    }

    Connections {
        target: Settings
        function onMopidyChanged() {
            if (!Settings.mopidy) {
                shell.mopidyVisible = false
                shell.mopidyTopReveal = false
            }
        }
    }

    Connections {
        target: Config
        function onMopidyToggleWithPlayerRightClickChanged() {
            if (Config.mopidyToggleWithPlayerRightClick) {
                shell.mopidyVisible = false
                shell.mopidyTopReveal = false
            }
        }
    }

    Connections {
        target: Config
        function onLauncherEnabledChanged() {
            if (!Config.launcherEnabled) {
                shell.pendingLauncherMode = ""
                if (launcherLoader.status === Loader.Ready && launcherLoader.item)
                    launcherLoader.item.hideLauncher()
            }
        }
    }

    // Keep the launcher out of the critical shell startup path, then warm its
    // QML component asynchronously after the settings snapshot is ready. Its
    // user data/process initialization remains deferred until the first open.
    Timer {
        id: launcherWarmupTimer
        interval: 1800
        repeat: false
        running: Settings.loaded && Config.launcherEnabled && launcherLoader.status === Loader.Null
        onTriggered: {
            if (Settings.loaded && Config.launcherEnabled && launcherLoader.status === Loader.Null)
                launcherLoader.active = true
        }
    }

    Loader {
        id: launcherLoader
        active: false
        asynchronous: true
        source: "components/launcher/Launcher.qml"
        onLoaded: {
            item.layoutEditor = moduleLayoutEditorWindow
            if (!Config.launcherEnabled) {
                shell.pendingLauncherMode = ""
                item.hideLauncher()
                return
            }
            if (shell.layoutEditMode) {
                item.beginLayoutEdit()
                return
            }
            if (shell.pendingLauncherMode !== "") {
                const requestedMode = shell.pendingLauncherMode
                shell.pendingLauncherMode = ""
                item.openMode(requestedMode)
            }
        }
        onStatusChanged: {
            if (status === Loader.Error)
                console.warn("Launcher could not be loaded. Inspect the Quickshell log for QML errors.")
        }
    }

    // Show the wallpaper target on the physical output being configured, not
    // merely on the screen that currently hosts the Launcher surface.
    readonly property bool launcherWallpaperTargetIndicatorActive:
        launcherLoader.status === Loader.Ready && launcherLoader.item !== null
        && launcherLoader.item.launcherOpen === true
        && launcherLoader.item.mode === launcherLoader.item.modeApps
        && launcherLoader.item.wallpaperPickerActive === true
    readonly property string launcherWallpaperTargetIndicatorConnector:
        shell.launcherWallpaperTargetIndicatorActive
            ? String(launcherLoader.item.wallpaperSelectedScreenName || "") : ""

    Variants {
        id: wallpaperTargetIndicatorSurfaces
        model: shell.launcherWallpaperTargetIndicatorActive ? Quickshell.screens : []

        PanelWindow {
            id: wallpaperTargetIndicatorSurface
            required property var modelData
            readonly property bool selectedWallpaperTarget:
                LauncherWallpaperPicker.isWallpaperTargetScreen(
                    Quickshell.screens, modelData, shell.launcherWallpaperTargetIndicatorConnector)
            screen: modelData
            visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(modelData) && shell.launcherWallpaperTargetIndicatorActive
            color: Config.transparent
            focusable: false
            aboveWindows: true
            exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            WlrLayershell.layer: WlrLayer.Overlay
            mask: Region {}

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                color: "transparent"
                opacity: wallpaperTargetIndicatorSurface.selectedWallpaperTarget ? 1 : 0
                Behavior on opacity {
                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                }
                border.color: Config.accent
                border.width: 4
                radius: Config.scaledCornerRadius(12)
                antialiasing: true
            }
        }
    }

    Connections {
        target: launcherLoader.status === Loader.Ready ? launcherLoader.item : null
        function onDashboardRequested() { shell.showDashboard() }
    }

    IpcHandler {
        target: "networks"

        function toggle(): void {
            if (Settings.networks && !Config.networksAlwaysVisible)
                shell.networksVisible = !shell.networksVisible
        }
        function show(): void {
            if (Settings.networks)
                shell.networksVisible = true
        }
        function hide(): void { shell.networksVisible = false }
    }

    IpcHandler {
        target: "power"
        function toggle(): void { shell.togglePowerWindow() }
        function show(): void { shell.showPowerWindow() }
        function hide(): void { shell.powerWindowVisible = false }
    }

    IpcHandler {
        target: "dashboard"

        function toggle(): void {
            if (Settings.dashboard) {
                if (shell.dashboardVisible) shell.dashboardVisible = false
                else shell.showDashboard()
            }
        }
        function show(): void {
            if (Settings.dashboard) shell.showDashboard()
        }
        function hide(): void { shell.dashboardVisible = false }
    }

    Dashboard {
        id: dashboardPanel
        open: Settings.dashboard && shell.dashboardVisible
        layoutEditMode: Settings.dashboard && shell.layoutEditMode
        layoutEditor: moduleLayoutEditorWindow
        clock: clock
        cpuSource: cpuWidget
        playerSource: playerWidget
        weatherSource: weatherLoader.item
        monitorSource: monitor
        notificationHistoryModel: notificationsModuleLoader.item ? notificationsModuleLoader.item.notificationHistoryGrouped : []
        notificationHistoryUnreadCount: notificationsModuleLoader.item ? notificationsModuleLoader.item.notificationHistoryUnreadCount : 0
        notificationHistoryLimit: Config.notificationsHistoryLimit
        notificationHistoryRetentionDays: Config.notificationsHistoryRetentionDays
        backOrCloseSequence: hotkeyManager.sequenceFor("dashboard.backOrClose")
        backOrCloseShortcutEnabled: hotkeyManager.inDashboardContext()
        onBackOrCloseRequested: hotkeyManager.activate("dashboard.backOrClose")
        onCloseRequested: shell.dashboardVisible = false
        onSettingsRequested: shell.showSettings()
        onHistoryRequested: {
            if (notificationsModuleLoader.item) notificationsModuleLoader.item.markNotificationHistoryRead()
            dashboardPanel.historyViewActive = true
        }
        onHistoryClearRequested: {
            if (notificationsModuleLoader.item) notificationsModuleLoader.item.clearNotificationHistory()
        }
        onHistoryEntryDeleteRequested: function(entryId) {
            if (notificationsModuleLoader.item) notificationsModuleLoader.item.removeNotificationHistoryEntry(entryId)
        }
        onHistoryGroupDeleteRequested: function(appGroup) {
            if (notificationsModuleLoader.item) notificationsModuleLoader.item.removeNotificationHistoryGroup(appGroup)
        }
    }

    PowerWindow {
        id: powerWindow
        open: Settings.powerWindow && shell.powerWindowVisible
        layoutEditMode: Settings.powerWindow && shell.layoutEditMode
        layoutEditor: moduleLayoutEditorWindow
        closeSequence: hotkeyManager.sequenceFor("powerWindow.close")
        onCloseRequested: shell.powerWindowVisible = false
    }

    IpcHandler {
        target: "launcher"

        function toggle(): void { shell.toggleLauncher() }
        function openTab(modeName: string): void { shell.showLauncherMode(modeName) }
        function openApps(): void { shell.showLauncherMode("apps") }
        function openRun(): void { shell.showLauncherMode("run") }
        function openWindows(): void { shell.showLauncherMode("windows") }
        function openClipboard(): void { shell.showLauncherMode("clipboard") }
        function openPower(): void { shell.showLauncherMode("power") }
        function openNetwork(): void { shell.showLauncherMode("network") }
        function openPackages(): void { shell.showLauncherMode("packages") }
        function openPass(): void { shell.showLauncherMode("pass") }
        function openProjects(): void { shell.showLauncherMode("projects") }
        function openCalculator(): void { shell.showLauncherMode("calculator") }
    }

    property bool timerOptionsVisible: false
    property bool timerCommentVisible: false
    property bool timerFinishedVisible: false
    property string timerCommentFile: ""
    property string timerCommentText: ""
    property string timerFinishedComment: ""
    property string timerFinishedTitle: ""
    property string timerFinishedColor: Config.text
    property var timerFinishedPopupQueue: []

    function showTimerFinishedPopup(entry) {
        if (!entry) return
        shell.timerFinishedComment = String(entry.comment || "")
        shell.timerFinishedTitle = String(entry.title || "Время вышло")
        shell.timerFinishedColor = String(entry.color || Config.text)
        shell.timerFinishedVisible = true
        focusedOutputProcess.running = true
    }

    function enqueueTimerFinishedPopup(file, comment, color, timerText, deliveryMode) {
        var entry = TimerFinishedNotification.createPopupEntry(file, comment, color, timerText, deliveryMode)
        if (!entry) return
        if (shell.timerFinishedVisible) {
            shell.timerFinishedPopupQueue = TimerFinishedNotification.enqueuePopup(shell.timerFinishedPopupQueue, entry)
            return
        }
        shell.showTimerFinishedPopup(entry)
    }

    function dismissTimerFinishedPopup() {
        var next = TimerFinishedNotification.dequeuePopup(shell.timerFinishedPopupQueue)
        shell.timerFinishedPopupQueue = next.queue
        if (next.entry) {
            shell.showTimerFinishedPopup(next.entry)
            return
        }
        shell.timerFinishedVisible = false
    }
    readonly property string timerFinishedImageSource: {
        var p = String(Config.timerFinishedImagePath || "").trim()
        if (p === "") return ""
        if (p.indexOf("~/") === 0) p = Quickshell.env("HOME") + p.slice(1)
        if (/^[A-Za-z][A-Za-z0-9+.-]*:/.test(p)) return p
        return "file://" + p
    }
    property string focusedOutputName: ""
    readonly property var focusedOutputScreen: ScreenTopology.resolveScreen(shell.focusedOutputName, Config.monitorName)

    // One informational Bar is placed on the globally selected monitor.
    // Its screen selection is independent from the per-monitor Bottom surfaces.
    Bar { layoutEditMode: shell.layoutEditMode; layoutEditor: moduleLayoutEditorWindow }

    // One Bottom layer-shell surface per monitor hosts all ordinary modules.
    // Their child Items share a single stacking context, so `z` is now a real
    // and deterministic module-to-module order rather than compositor policy.
    Variants {
        id: bottomLayerSurfaces
        model: Quickshell.screens

        PanelWindow {
            id: bottomLayerSurface
            required property var modelData
            property alias contentRoot: bottomSurfaceContentRoot
            property var surfaceScreen: modelData
            screen: modelData
            visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(modelData)
            color: Config.transparent
            exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            anchors.bottom: true
            anchors.left: true
            anchors.right: true
            WlrLayershell.layer: shell.layoutEditMode ? WlrLayer.Top : WlrLayer.Bottom

            mask: Region {
                Region { item: timeWindow.screen === modelData ? timeWindow.surfaceInputItem : null }
                Region { item: cpuWindow.screen === modelData ? cpuWindow.surfaceInputItem : null }
                Region { item: cpuGraphWindow.screen === modelData ? cpuGraphWindow.surfaceInputItem : null }
                Region { item: topAppsCpuWindow.screen === modelData ? topAppsCpuWindow.surfaceInputItem : null }
                Region { item: topAppsRamWindow.screen === modelData ? topAppsRamWindow.surfaceInputItem : null }
                Region { item: networkStatWindow.screen === modelData ? networkStatWindow.surfaceInputItem : null }
                Region { item: weatherNowWindow.screen === modelData ? weatherNowWindow.surfaceInputItem : null }
                Region { item: weatherHourlyWindow.screen === modelData ? weatherHourlyWindow.surfaceInputItem : null }
                Region { item: weatherDailyWindow.screen === modelData ? weatherDailyWindow.surfaceInputItem : null }
                Region { item: timerWindow.screen === modelData ? timerWindow.surfaceInputItem : null }
                Region { item: volumesWindow.screen === modelData ? volumesWindow.surfaceInputItem : null }
                Region { item: playerWindow.screen === modelData ? playerWindow.surfaceInputItem : null }
                Region { item: cavaWindow.screen === modelData ? cavaWindow.surfaceInputItem : null }
            }

            BackgroundEffect.blurRegion: Region {
                Region { item: timeWindow.screen === modelData ? timeWindow.surfaceBlurItem : null; radius: Math.max(0, timeWindow.backgroundBlurRadius) }
                Region { item: cpuWindow.screen === modelData ? cpuWindow.surfaceBlurItem : null; radius: Math.max(0, cpuWindow.backgroundBlurRadius) }
                Region { item: cpuGraphWindow.screen === modelData ? cpuGraphWindow.surfaceBlurItem : null; radius: Math.max(0, cpuGraphWindow.backgroundBlurRadius) }
                Region { item: topAppsCpuWindow.screen === modelData ? topAppsCpuWindow.surfaceBlurItem : null; radius: Math.max(0, topAppsCpuWindow.backgroundBlurRadius) }
                Region { item: topAppsRamWindow.screen === modelData ? topAppsRamWindow.surfaceBlurItem : null; radius: Math.max(0, topAppsRamWindow.backgroundBlurRadius) }
                Region { item: networkStatWindow.screen === modelData ? networkStatWindow.surfaceBlurItem : null; radius: Math.max(0, networkStatWindow.backgroundBlurRadius) }
                Region { item: weatherNowWindow.screen === modelData ? weatherNowWindow.surfaceBlurItem : null; radius: Math.max(0, weatherNowWindow.backgroundBlurRadius) }
                Region { item: weatherHourlyWindow.screen === modelData ? weatherHourlyWindow.surfaceBlurItem : null; radius: Math.max(0, weatherHourlyWindow.backgroundBlurRadius) }
                Region { item: weatherDailyWindow.screen === modelData ? weatherDailyWindow.surfaceBlurItem : null; radius: Math.max(0, weatherDailyWindow.backgroundBlurRadius) }
                Region { item: timerWindow.screen === modelData ? timerWindow.surfaceBlurItem : null; radius: Math.max(0, timerWindow.backgroundBlurRadius) }
                Region { item: volumesWindow.screen === modelData ? volumesWindow.surfaceBlurItem : null; radius: Math.max(0, volumesWindow.backgroundBlurRadius) }
                Region { item: playerWindow.screen === modelData ? playerWindow.surfaceBlurItem : null; radius: Math.max(0, playerWindow.backgroundBlurRadius) }
                Region { item: cavaWindow.screen === modelData ? cavaWindow.surfaceBlurItem : null; radius: Math.max(0, cavaWindow.backgroundBlurRadius) }
            }

            Item {
                id: bottomSurfaceContentRoot
                anchors.fill: parent
            }
        }
    }

    function bottomSurfaceContentForScreen(targetScreen) {
        if (!targetScreen) return null
        var instances = bottomLayerSurfaces.instances
        for (var i = 0; i < instances.length; ++i) {
            var surface = instances[i]
            if (surface && surface.surfaceScreen === targetScreen)
                return surface.contentRoot
        }
        return null
    }

    BottomWidget { id: timeWindow; surfaceHost: shell.bottomSurfaceContentForScreen(timeWindow.screen); moduleEnabled: Settings.time; moduleName: "time"; layoutEditMode: shell.layoutEditMode; layoutEditor: moduleLayoutEditorWindow; offsetX: Settings.geometryForLayout("time")[0]; offsetY: Settings.geometryForLayout("time")[1]; contentWidth: Settings.geometry.time[2]; contentHeight: Settings.geometry.time[3]
        TimeWidget { anchors.fill: parent; clock: clock; onCalendarRequested: shell.calendarVisible = !shell.calendarVisible; onSettingsToggleRequested: shell.toggleSettings() }
}
    BottomWidget {
        id: cpuWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "cpu"
        surfaceHost: shell.bottomSurfaceContentForScreen(cpuWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.cpu
        offsetX: Settings.geometryForLayout("cpu")[0]
        offsetY: Settings.geometryForLayout("cpu")[1]
        contentWidth: Settings.geometry.cpu[2]
        contentHeight: Settings.geometry.cpu[3]
        CpuWidget { id: cpuWidget; anchors.fill: parent }
}
    BottomWidget {
        id: cpuGraphWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "cpuGraph"
        surfaceHost: shell.bottomSurfaceContentForScreen(cpuGraphWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.cpuGraph
        offsetX: Settings.geometryForLayout("cpuGraph")[0]
        offsetY: Settings.geometryForLayout("cpuGraph")[1]
        contentWidth: Settings.geometry.cpuGraph[2]
        contentHeight: Settings.geometry.cpuGraph[3]
        CpuGraph { anchors.fill: parent }
}
    BottomWidget {
        id: topAppsCpuWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "topAppsCpu"
        surfaceHost: shell.bottomSurfaceContentForScreen(topAppsCpuWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.topAppsCpu
        offsetX: Settings.geometryForLayout("topAppsCpu")[0]
        offsetY: Settings.geometryForLayout("topAppsCpu")[1]
        contentWidth: Settings.geometry.topAppsCpu[2]
        contentHeight: Settings.geometry.topAppsCpu[3]
        TopApps { id: topAppsCpuView; anchors.fill: parent; monitor: monitor; sectionType: "cpu" }
    }
    BottomWidget {
        id: topAppsRamWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "topAppsRam"
        surfaceHost: shell.bottomSurfaceContentForScreen(topAppsRamWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.topAppsRam
        offsetX: Settings.geometryForLayout("topAppsRam")[0]
        offsetY: Settings.geometryForLayout("topAppsRam")[1]
        contentWidth: Settings.geometry.topAppsRam[2]
        contentHeight: Settings.geometry.topAppsRam[3]
        TopApps { id: topAppsRamView; anchors.fill: parent; monitor: monitor; sectionType: "ram" }
    }
    BottomWidget {
        id: networkStatWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "networkStat"
        surfaceHost: shell.bottomSurfaceContentForScreen(networkStatWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.networkStat
        offsetX: Settings.geometryForLayout("networkStat")[0]
        offsetY: Settings.geometryForLayout("networkStat")[1]
        contentWidth: Settings.geometry.networkStat[2]
        contentHeight: Settings.geometry.networkStat[3]
        NetworkStat {
            anchors.fill: parent
            monitor: monitor
            onNetworksRequested: {
                if (Settings.networks && !Config.networksAlwaysVisible)
                    shell.networksVisible = !shell.networksVisible
            }
        }
}
    BottomWidget {
        id: weatherNowWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "weatherNow"
        surfaceHost: shell.bottomSurfaceContentForScreen(weatherNowWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.weatherNow
        // Weather surfaces stay below normal application windows; layout editing raises them temporarily.
        offsetX: Settings.geometryForLayout("weatherNow")[0]
        offsetY: Settings.geometryForLayout("weatherNow")[1]
        contentWidth: Settings.geometry.weatherNow[2]
        contentHeight: Settings.geometry.weatherNow[3]
        WeatherNow {
            anchors.fill: parent
            weather: weatherLoader.item ? weatherLoader.item.now : ({})
            weatherService: weatherLoader.item
            onSettingsRequested: {
                shell.showSettings()
                settingsWidget.openWeatherSettings()
            }
        }
}
    BottomWidget {
        id: weatherHourlyWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "weatherHourly"
        surfaceHost: shell.bottomSurfaceContentForScreen(weatherHourlyWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.weatherHourly
        // Weather surfaces stay below normal application windows; layout editing raises them temporarily.
        offsetX: Settings.geometryForLayout("weatherHourly")[0]
        offsetY: Settings.geometryForLayout("weatherHourly")[1]
        contentWidth: Settings.geometry.weatherHourly[2]
        contentHeight: Settings.geometry.weatherHourly[3]
        WeatherList {
            anchors.fill: parent
            entries: weatherLoader.item ? weatherLoader.item.day : []
            hourly: true
            weatherService: weatherLoader.item
            onSettingsRequested: {
                shell.showSettings()
                settingsWidget.openWeatherSettings()
            }
        }
}
    BottomWidget {
        id: weatherDailyWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "weatherDaily"
        surfaceHost: shell.bottomSurfaceContentForScreen(weatherDailyWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.weatherDaily
        // Weather surfaces stay below normal application windows; layout editing raises them temporarily.
        offsetX: Settings.geometryForLayout("weatherDaily")[0]
        offsetY: Settings.geometryForLayout("weatherDaily")[1]
        contentWidth: Settings.geometry.weatherDaily[2]
        contentHeight: Settings.geometry.weatherDaily[3]
        WeatherList {
            anchors.fill: parent
            entries: weatherLoader.item ? weatherLoader.item.week : []
            hourly: false
            weatherService: weatherLoader.item
            onSettingsRequested: {
                shell.showSettings()
                settingsWidget.openWeatherSettings()
            }
        }
}
    BottomWidget {
        layoutEditor: moduleLayoutEditorWindow
        id: timerWindow
        moduleName: "timer"
        surfaceHost: shell.bottomSurfaceContentForScreen(timerWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.timer
        offsetX: Settings.geometryForLayout("timer")[0]
        offsetY: Settings.geometryForLayout("timer")[1]
        contentWidth: Settings.geometry.timer[2]
        contentHeight: timerWidget.adaptiveHeight
        TimerWidget { id: timerWidget; anchors.fill: parent }

        // Keep a transparent fullscreen layer-shell surface alive while the
        // timer module is enabled. The options card itself is a small QML item
        // on this stable surface, so the selected QML slide/fade animation is
        // not replaced by a compositor transition when the card is dismissed.
        // The input mask is empty while closed and covers the screen only while
        // options are open. The card is stacked above the outside-click catcher.
        PanelWindow {
            id: timerOptionsOverlay
            visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(timerWindow.screen) && Settings.timer
            screen: timerWindow.screen
            color: Config.transparent
            focusable: timerOptionsPopup.commentMode || timerOptionsPopup.durationMode || timerOptionsPopup.colorMode
            exclusionMode: ExclusionMode.Ignore
            anchors.top: true
            anchors.left: true
            anchors.right: true
            anchors.bottom: true
            WlrLayershell.layer: WlrLayer.Overlay
            mask: Region { item: timerOptionsInputRegion }

            Item {
                id: timerOptionsInputRegion
                width: shell.timerOptionsVisible ? parent.width : 0
                height: shell.timerOptionsVisible ? parent.height : 0
            }

            MouseArea {
                anchors.fill: parent
                enabled: shell.timerOptionsVisible && !timerOptionsPopup.closing
                acceptedButtons: Qt.AllButtons
                z: 0
                onClicked: mouse => {
                    // This full-screen catcher normally dismisses the options
                    // card. Timer rows live on the lower shared Bottom surface,
                    // so route clicks landing on a row back to TimerWidget
                    // instead of swallowing them as outside clicks.
                    var timerFile = timerOptionsOverlay.timerFileAtOverlayPoint(mouse.x, mouse.y)
                    if (timerFile !== "") {
                        // The same configurable dispatcher handles row and
                        // overlay-routed clicks, so button remapping behaves
                        // identically while the options card is open.
                        timerWidget.performTimerMouseAction(mouse.button, timerFile)
                        return
                    }
                    timerOptionsOverlay.closeForOptions()
                }
            }

            function timerFileAtOverlayPoint(x, y) {
                var scale = Math.max(0.1, Number(timerWindow.surfaceScale) || 1)
                var localX = (Number(x) - (Number(timerWindow.offsetX) || 0)) / scale
                var localY = (Number(y) - (Number(timerWindow.offsetY) || 0)) / scale
                return timerWidget.timerFileAtPoint(localX, localY)
            }

            function closeForOptions() {
                if (timerOptionsPopup.closing || !shell.timerOptionsVisible) return
                // Outside-click dismissal still has the selected row available;
                // same-row toggle and row-switch requests captured it earlier.
                timerWidget.captureOptionsClosingAnchor()
                timerWidget.optionsClosing = true
                shell.timerOptionsVisible = false
                timerOptionsPopup.commentMode = false
                timerOptionsPopup.closeDurationEditor()
                timerOptionsPopup.closeColorEditor()
                timerOptionsPopup.startClose()
            }

            function hideAfterClose() {
                shell.timerOptionsVisible = false
                timerWidget.optionsClosing = false
                timerWidget.pendingOptionsFile = ""
                timerWidget.clearOptionsClosingAnchor()
                timerOptionsPopup.commentMode = false
                timerOptionsPopup.closeDurationEditor()
                timerOptionsPopup.closeColorEditor()
                timerOptionsPopup.closing = false
            }

            // Keep the user-configured horizontal position, but vertically
            // anchor the options card to the selected timer row. The anchor is
            // derived from the live delegate geometry and clamped to this
            // monitor so a timer near an edge cannot push the popup off-screen.
            function timerOptionsAnchoredY() {
                var hasFrozenAnchor = timerWidget.optionsClosingRowCenterYValid
                if (!hasFrozenAnchor && (!timerWidget.selectedFile || timerWidget.selectedIndex < 0))
                    return Number(Settings.geometry.timerOptions[1]) || 0

                var scale = Math.max(0.1, Number(timerWindow.surfaceScale) || 1)
                var popupScale = Math.max(0.1, Number(timerOptionsScaleHost.scale) || 1)
                var timerTop = Number(timerWindow.offsetY) || 0
                var rowCenter = Number(timerWidget.optionsAnchorRowCenterY) || 0
                var popupHeight = Math.max(0, Number(timerOptionsScaleHost.height) || 95) * popupScale
                var targetY = timerTop + rowCenter * scale - popupHeight / 2
                var availableHeight = Number(timerOptionsOverlay.screen && timerOptionsOverlay.screen.height) || 0
                if (availableHeight > 0)
                    targetY = Math.max(0, Math.min(Math.max(0, availableHeight - popupHeight), targetY))
                return Math.round(targetY)
            }

            // Keep persisted timerOptions geometry logical while scaling the
            // complete popup surface and its hit targets with ordinary modules.
            Item {
                id: timerOptionsScaleHost
                x: Settings.geometry.timerOptions[0]
                y: timerOptionsOverlay.timerOptionsAnchoredY()
                width: Math.max(110, Settings.geometry.timerOptions[2])
                height: Settings.geometry.timerOptions[3]
                scale: Config.moduleUiScale()
                transformOrigin: Item.TopLeft
                z: 1

                TimerOptions {
                    id: timerOptionsPopup
                    anchors.fill: parent
                    timers: timerWidget.timers
                    selectedFile: timerWidget.selectedFile
                    onCloseRequested: timerOptionsOverlay.closeForOptions()
                    onCommentRequested: file => {
                        timerOptionsPopup.commentFile = file
                        timerOptionsPopup.commentText = timerWidget.commentForFile(file)
                        timerOptionsPopup.commentMode = true
                        timerOptionsPopup.focusCommentInput()
                    }
                    onCloseFinished: {
                        var nextFile = timerWidget.takePendingOptionsFile()
                        if (nextFile !== "") {
                            // The old card has completed its exit. Re-enable
                            // the stable overlay before binding the next file,
                            // so the following card gets a clean entry transition.
                            timerOptionsPopup.closing = false
                            shell.timerOptionsVisible = true
                            timerWidget.selectedFile = nextFile
                            timerWidget.clearOptionsClosingAnchor()
                        } else {
                            timerWidget.selectedFile = ""
                            timerOptionsOverlay.hideAfterClose()
                        }
                    }
                }
            }
        }

        PanelWindow {
            id: timerFinishedPopup
            visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(shell.focusedOutputScreen) && shell.timerFinishedVisible
            screen: shell.focusedOutputScreen
            color: Config.transparent
            focusable: true
            exclusionMode: ExclusionMode.Ignore
            anchors.left: true
            anchors.right: true
            anchors.top: true
            anchors.bottom: true
            WlrLayershell.layer: WlrLayer.Overlay

            Rectangle {
                id: timerFinishedCard
                anchors.centerIn: parent
                readonly property bool imageMode: Config.timerFinishedImageEnabled && shell.timerFinishedImageSource !== ""
                                width: imageMode ? Math.max(305, Config.timerFinishedImageWidth + Config.timerFinishedImageMargin * 2) : 305
                height: imageMode
                    ? timerFinishedImageTitle.y + timerFinishedImageTitle.height + Config.timerFinishedImageMargin + timerFinishedImage.height + Config.timerFinishedImageMargin
                    : 102
                color: Config.timerFinishedBackgroundUsesTimerColor ? shell.timerFinishedColor : Config.timerFinishedBackgroundColor
                scale: Config.moduleUiScale()
                transformOrigin: Item.Center
                focus: true

                Component.onCompleted: forceActiveFocus()

                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Space) {
                        shell.dismissTimerFinishedPopup()
                        event.accepted = true
                    }
                }
                radius: Config.scaledCornerRadius(Config.frameRadius)
                border.color: Config.timerFinishedBorderUsesTimerColor ? shell.timerFinishedColor : Config.baseColor
                border.width: Config.popupBordersEnabled ? Config.frameBorderWidth : 0
                antialiasing: true

                Image {
                    id: timerFinishedImage
                    visible: timerFinishedCard.imageMode
                    source: visible ? shell.timerFinishedImageSource : ""
                    x: (parent.width - width) / 2
                    y: timerFinishedImageTitle.y + timerFinishedImageTitle.height + Config.timerFinishedImageMargin
                    width: Math.min(Config.timerFinishedImageWidth, parent.width - Config.timerFinishedImageMargin * 2)
                    height: implicitWidth > 0 && implicitHeight > 0 ? width * (implicitHeight / implicitWidth) : 0
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }

                Primitives.StyledText {
                    styleId: "timerFinishedTitleFont"
                    id: timerFinishedImageTitle
                    visible: timerFinishedCard.imageMode
                    x: Config.timerFinishedImageMargin
                    y: Config.timerFinishedImageMargin
                    width: parent.width - Config.timerFinishedImageMargin * 2
                    transform: Translate { x: Config.timerFinishedTitleTextX; y: Config.timerFinishedTitleTextY }
                    height: Math.max(24, Config.timerFinishedTitleFontSize + 4)
                    text: shell.timerFinishedTitle || "Время вышло"
                    color: String(Config.timerFinishedTitleTextColor || "").trim().length > 0
                        ? Config.timerFinishedTitleTextColor
                        : shell.timerFinishedColor
                    font.family: Config.timerFinishedTitleFont
                    font.pixelSize: Config.uiFontSize(Config.timerFinishedTitleFontSize)
                    horizontalAlignment: Config.timerFinishedTitleAlignment === 0
                        ? Text.AlignLeft
                        : (Config.timerFinishedTitleAlignment === 2 ? Text.AlignRight : Text.AlignHCenter)
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }

                Text {
                    visible: !timerFinishedCard.imageMode
                    x: 12
                    y: 10
                    width: parent.width - 24
                    height: 24
                    text: "󰀠  Таймер завершён"
                    color: shell.timerFinishedColor
                    font.family: Config.ledFont
                    font.pixelSize: Config.uiFontSize(18)
                }

                Text {
                    visible: !timerFinishedCard.imageMode
                    x: 12
                    y: 39
                    width: parent.width - 24
                    height: 20
                    text: shell.timerFinishedComment || "Время вышло"
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(13)
                    elide: Text.ElideRight
                }

                Text {
                    visible: !timerFinishedCard.imageMode
                    x: 12
                    y: 68
                    width: parent.width - 24
                    height: 18
                    text: "динь-динь"
                    color: Config.textDim
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(10)
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: shell.dismissTimerFinishedPopup()
                }
            }
        }
    }

    Process {
        id: focusedOutputProcess
        command: ["zsh", "-ic", "niri msg -j focused-output"]
        stdout: StdioCollector {
            id: focusedOutputCollector
        }
        onExited: {
            try {
                const data = JSON.parse(focusedOutputCollector.text)
                shell.focusedOutputName = data.name || ""
            } catch (e) {
                shell.focusedOutputName = ""
            }
        }
    }

    Connections {
        target: timerWidget
        function onTimerFinished(file, comment, color, timerText) {
            // Sample the setting at the completion transition. Already queued
            // popups and already sent system notifications are not rerouted by
            // a later settings change.
            var delivery = TimerFinishedNotification.resolveCompletionDelivery(Config.timerFinishedNotificationMode)
            var notificationBody = TimerFinishedNotification.notificationBody(comment, timerText)
            if (delivery.system) {
                // Use the same freedesktop notification path as Launcher. This
                // allows the existing Notifications module to apply DND,
                // history and presentation policy without a second UI stack.
                Quickshell.execDetached(TimerFinishedNotification.systemNotificationCommand(notificationBody))
            }
            if (delivery.popup)
                shell.enqueueTimerFinishedPopup(file, comment, color, timerText, delivery.mode)
        }
        function onSelectedFileChanged() {
            if (timerWidget.selectedFile !== "") {
                shell.timerOptionsVisible = true
                timerOptionsPopup.closing = false
            } else if (shell.timerOptionsVisible && !timerOptionsPopup.closing) {
                timerOptionsOverlay.closeForOptions()
            }
        }
    }

    Connections {
        target: Settings
        function onTimerChanged() {
            if (!Settings.timer) {
                shell.timerOptionsVisible = false
                timerWidget.pendingOptionsFile = ""
                timerWidget.optionsClosing = false
                timerWidget.clearOptionsClosingAnchor()
                timerOptionsPopup.popupHasBeenShown = false
                timerOptionsPopup.closing = false
                timerOptionsPopup.commentMode = false
                timerWidget.selectedFile = ""
                timerOptionsOverlay.hideAfterClose()
            }
        }
    }
    WidgetWindow {
        id: calendarWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "calendar"
        normalWlrLayer: WlrLayer.Bottom
        editWlrLayer: WlrLayer.Top
        visibilityAnimationStyle: Config.animationCalendarVisibilityStyle
        visibilityAnimationProfile: Config.animationCalendarVisibilityProfile
        // Match Networks: its own AnimatedVisibility controls the transition,
        // so the Window must not run a second content-height animation.
        animateContentHeight: false
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.calendar
        manageInputMask: true
        inputMaskEnabled: Config.calendarAlwaysVisible || shell.calendarVisible || calendarVisibility.running || shell.layoutEditMode
        backgroundBlurVisible: Config.calendarAlwaysVisible || shell.calendarVisible || calendarVisibility.running || shell.layoutEditMode
        backgroundBlurItem: calendarVisibility.blurRegionItem
        offsetX: Settings.geometryForLayout("calendar")[0]
        offsetY: Settings.geometryForLayout("calendar")[1]
        contentWidth: Settings.geometry.calendar[2]
        contentHeight: Settings.geometry.calendar[3]
        // Match the proven Networks window pattern: the layer-shell window owns
        // the saved screen coordinates, while AnimatedVisibility moves only its
        // local content from the bounded hidden position into those coordinates.
        keyboardEnabled: calendarNotesWidget.noteOverlayMode === "edit"
        Primitives.AnimatedVisibility {
            id: calendarVisibility
            anchors.fill: parent
            shown: Config.calendarAlwaysVisible || shell.calendarVisible || shell.layoutEditMode
            animationStyle: Config.animationCalendarVisibilityStyle
            animationProfile: Config.animationCalendarVisibilityProfile
            duration: Config.animationCalendarVisibilityStyle === "none" ? 0 : Config.animationDuration(Config.animationCalendarVisibilityStyle === "fade" ? Config.animationCalendarFadeDuration : Config.animationCalendarSlideDuration, "appearance")
            // Networks is a compact selector, so its 64px cap moves the whole
            // panel. Calendar is much taller: move by its complete content height
            // so it starts fully outside the fixed window viewport instead of
            // exposing roughly three quarters of the panel immediately.
            slideDistanceY: calendarWindow.animatedContentHeight
            CalendarWidget { id: calendarNotesWidget; anchors.fill: parent; date: clock.now; open: Settings.calendar && (shell.calendarVisible || Config.calendarAlwaysVisible) }
        }
    }

    BottomWidget {
        id: volumesWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "volumes"
        surfaceHost: shell.bottomSurfaceContentForScreen(volumesWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.volumes
        offsetX: Settings.geometryForLayout("volumes")[0]
        offsetY: Settings.geometryForLayout("volumes")[1]
        contentWidth: Settings.geometry.volumes[2]
        contentHeight: Math.min(Config.volumeMaxHeight, volumesWidget.animatedAdaptiveHeight)
        Volumes { id: volumesWidget; anchors.fill: parent; monitor: monitor }
}
    BottomWidget {
        id: playerWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "player"
        surfaceHost: shell.bottomSurfaceContentForScreen(playerWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.player
        offsetX: Settings.geometryForLayout("player")[0]
        offsetY: Settings.geometryForLayout("player")[1]
        contentWidth: Settings.geometry.player[2]
        contentHeight: Settings.geometry.player[3]
        Player {
            id: playerWidget
            anchors.fill: parent
            anchors.margins: 0
            dashboardActive: Settings.dashboard && shell.dashboardVisible
            onMediaTrackChanged: function(snapshot) { mediaOsd.showMediaOsd(snapshot) }
            onMopidyToggleRequested: {
                if (Settings.mopidy && Config.mopidyToggleWithPlayerRightClick) {
                    if (shell.mopidyVisible) {
                        mopidyWidget.resetToInitialScreen()
                        shell.mopidyTopReveal = false
                    }
                    shell.mopidyVisible = !shell.mopidyVisible
                }
            }
        }
}
    WidgetWindow {
        id: mopidyWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "mopidy"
        visibilityAnimationStyle: Config.animationMopidyVisibilityStyle
        visibilityAnimationProfile: Config.animationMopidyVisibilityProfile
        layoutEditMode: shell.layoutEditMode
        // Keep the transparent surface alive while Mopidy is enabled; only
        // its input and blur regions follow the module's visible/animated item.
        moduleEnabled: Settings.mopidy
        manageInputMask: true
        inputMaskEnabled: !Config.mopidyToggleWithPlayerRightClick || shell.mopidyVisible || mopidyVisibility.running || shell.layoutEditMode
        backgroundBlurVisible: !Config.mopidyToggleWithPlayerRightClick || shell.mopidyVisible || mopidyVisibility.running
        backgroundBlurItem: mopidyVisibility.blurRegionItem
        offsetX: Settings.geometryForLayout("mopidy")[0]
        offsetY: Settings.geometryForLayout("mopidy")[1]
        contentWidth: Settings.geometry.mopidy[2]
        contentHeight: Settings.geometry.mopidy[3]
        keyboardEnabled: true
        bottomLayer: !(Config.mopidyHideTopPanel && shell.mopidyTopReveal)
        Primitives.AnimatedVisibility {
            id: mopidyVisibility
            anchors.fill: parent
            shown: !Config.mopidyToggleWithPlayerRightClick || shell.mopidyVisible
            animationStyle: Config.animationMopidyVisibilityStyle
            animationProfile: Config.animationMopidyVisibilityProfile
            duration: Config.animationMopidyVisibilityStyle === "none" ? 0 : Config.animationDuration(280, "appearance")
            MopidyComponents.Mopidy {
                id: mopidyWidget
                anchors.fill: parent
                externalTopPanelHover: shell.mopidyTopReveal
                onTopPanelHideRequested: shell.mopidyTopReveal = false
            }
        }
    }
    PanelWindow {
        id: mopidyTopHoverWindow
        // The invisible hover strip is only needed while the Mopidy module itself
        // is available; otherwise it would remain an input-blocking surface too.
        visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(mopidyWindow.screen) && Settings.mopidy && (!Config.mopidyToggleWithPlayerRightClick || shell.mopidyVisible) && Config.mopidyHideTopPanel && !shell.mopidyTopReveal
        screen: mopidyWindow.screen
        implicitWidth: Math.round(Settings.geometry.mopidy[2] * Config.moduleUiScale())
        implicitHeight: Math.round(Config.mopidyTopPanelHoverHeight * Config.moduleUiScale())
        color: Config.transparent
        focusable: false
        exclusionMode: ExclusionMode.Ignore
        anchors.left: true
        anchors.top: true
        margins.left: Settings.geometryForLayout("mopidy")[0]
        margins.top: Settings.geometryForLayout("mopidy")[1]
        WlrLayershell.layer: WlrLayer.Top

        MouseArea {
            id: mopidyTopRevealMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onEntered: shell.mopidyTopReveal = true
        }
    }

    BottomWidget {
        id: cavaWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "cava"
        surfaceHost: shell.bottomSurfaceContentForScreen(cavaWindow.screen)
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.cava
        offsetX: Settings.geometryForLayout("cava")[0]
        offsetY: Settings.geometryForLayout("cava")[1]
        contentWidth: Settings.geometry.cava[2]
        contentHeight: Settings.geometry.cava[3]
        Cava {
            anchors.fill: parent
            onPlaybackToggleRequested: {
                var backend = String(playerWidget.player.player || "").trim().toLowerCase()
                if (backend !== "")
                    Quickshell.execDetached([Quickshell.shellDir + "/scripts/player_pausing", "pause", backend])
            }
            onMopidyToggleRequested: {
                if (Settings.mopidy && Config.mopidyToggleWithPlayerRightClick) {
                    if (shell.mopidyVisible) {
                        mopidyWidget.resetToInitialScreen()
                        shell.mopidyTopReveal = false
                    }
                    shell.mopidyVisible = !shell.mopidyVisible
                }
            }
        }
}
    WidgetWindow {
        id: networksWindow
        layoutEditor: moduleLayoutEditorWindow
        moduleName: "networks"
        visibilityAnimationStyle: Config.animationNetworkVisibilityStyle
        visibilityAnimationProfile: Config.animationNetworkVisibilityProfile
        layoutEditMode: shell.layoutEditMode
        moduleEnabled: Settings.networks
        // Networks already animates its implicit height; do not add the
        // WidgetWindow's generic size Behavior on top of that timeline.
        animateContentHeight: false
        manageInputMask: true
        inputMaskEnabled: Config.networksAlwaysVisible || shell.networksVisible || networksVisibility.running || shell.layoutEditMode
        backgroundBlurVisible: Config.networksAlwaysVisible || shell.networksVisible || networksVisibility.running || shell.layoutEditMode
        backgroundBlurItem: networksVisibility.blurRegionItem
        offsetX: Settings.geometryForLayout("networks")[0]
        offsetY: Settings.geometryForLayout("networks")[1]
        contentWidth: Settings.geometry.networks[2]
        contentHeight: networksContent.implicitHeight
        Primitives.AnimatedVisibility {
            id: networksVisibility
            anchors.fill: parent
            shown: Config.networksAlwaysVisible || shell.networksVisible || shell.layoutEditMode
            animationStyle: Config.animationNetworkVisibilityStyle
            animationProfile: Config.animationNetworkVisibilityProfile
            duration: Config.animationNetworkVisibilityDuration
            // A moderate reveal distance keeps the slide perceptible without
            // moving the selector an entire panel height away from its anchor.
            slideDistanceY: Math.min(64, networksWindow.animatedContentHeight)
            Networks {
                id: networksContent
                anchors.fill: parent
                monitor: monitor
                maxContentHeight: Settings.geometry.networks[3]
            }
        }
    }

    WidgetWindow {
        id: settingsWindow
        moduleName: "settings"
        visibilityAnimationStyle: Config.animationSettingsVisibilityStyle
        visibilityAnimationProfile: Config.animationSettingsVisibilityProfile
        settingsDragMode: shell.settingsMoveMode
        layoutEditMode: shell.settingsMoveMode
        layoutEditor: layoutEditorWindow
        // Settings stays visible while Launcher or Dashboard is opened, but
        // must sit below the active overlay so it cannot intercept its input.
        normalWlrLayer: (shell.dashboardVisible || shell.powerWindowVisible) ? WlrLayer.Top
            : (launcherLoader.status === Loader.Ready && launcherLoader.item && launcherLoader.item.visible
                ? WlrLayer.Bottom : WlrLayer.Overlay)
        editWlrLayer: WlrLayer.Overlay
        // Keep the transparent overlay surface alive to avoid compositor-owned
        // fade-in/out animations; an empty mask passes all input through while
        // the settings content is closed. During output recovery the shared
        // WidgetWindow gate is repeated here because this instance overrides
        // the component's default visible binding.
        visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(settingsWindow.resolvedWindowScreen)
        manageInputMask: true
        inputMaskEnabled: shell.settingsVisible || settingsVisibility.running
        backgroundBlurVisible: shell.settingsVisible || settingsVisibility.running
        backgroundBlurItem: settingsVisibility.blurRegionItem
        keyboardEnabled: shell.settingsVisible || settingsVisibility.running
        offsetX: Settings.settingsGeometry[0]
        offsetY: Settings.settingsGeometry[1]
        screenName: Settings.settingsMonitorName
        contentWidth: Settings.settingsGeometry[2]
        contentHeight: Settings.settingsGeometry[3]
        bottomLayer: false
        // Keep the close binding inside the Settings window's own shortcut
        // scope. The shell-level manager still owns dispatch, but an
        // ApplicationShortcut attached to the invisible ShellRoot may not
        // receive Escape consistently while a child control owns focus.
        Shortcut {
            sequence: hotkeyManager.sequenceFor("settings.close")
            context: Qt.WindowShortcut
            enabled: hotkeyManager.sequenceFor("settings.close").length > 0
                && hotkeyManager.inSettingsCloseContext()
            onActivated: hotkeyManager.activate("settings.close")
        }
        Shortcut {
            sequence: "Ctrl+F"
            context: Qt.WindowShortcut
            enabled: shell.settingsVisible && !settingsWidget.hotkeyCaptureActive
            onActivated: settingsWidget.openSettingsSearch()
        }

        Primitives.AnimatedVisibility {
            id: settingsVisibility
            anchors.fill: parent
            shown: shell.settingsVisible
            cacheContent: true
            animationStyle: Config.animationSettingsVisibilityStyle
            animationProfile: Config.animationSettingsVisibilityProfile
            duration: Config.animationSettingsVisibilityStyle === "none" ? 0 : Config.animationDuration(300, "appearance")
            SettingsWidget {
                id: settingsWidget
                settingsMoveMode: shell.settingsMoveMode
                settingsActive: shell.settingsVisible
                profileDirtyMonitoringEnabled: shell.settingsVisible
                anchors.fill: parent
            onCloseRequested: {
                shell.settingsVisible = false
            }
            onLayoutEditRequested: {
                shell.settingsMoveMode = false
                shell.settingsVisible = false
                shell.layoutEditMode = true
            }
            onSettingsMoveRequested: {
                shell.layoutEditMode = false
                shell.settingsVisible = false
                shell.settingsMoveMode = true
                Qt.callLater(function() {
                    if (!shell.settingsMoveMode)
                        return
                    var moveScreen = settingsWindow.resolveScreen(Settings.settingsMonitorName || Config.monitorName)
                    if (!moveScreen)
                        return
                    var geometry = Settings.settingsGeometry || [0, 0, 560, 850]
                    layoutEditorWindow.beginProxyDrag(
                        "settings",
                        Number(moveScreen.x || 0) + Number(geometry[0] || 0),
                        Number(moveScreen.y || 0) + Number(geometry[1] || 0),
                        Number(geometry[2] || settingsWindow.visualContentWidth || 560),
                        Number(geometry[3] || settingsWindow.visualContentHeight || 850),
                        settingsWindow.screenStorageName(moveScreen)
                    )
                })
                }
            }
        }
    }

    LayoutEditorProxyWindow { editor: layoutEditorWindow; targetScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null }
    LayoutEditorProxyWindow { editor: layoutEditorWindow; targetScreen: Quickshell.screens.length > 1 ? Quickshell.screens[1] : null }
    LayoutEditorProxyWindow { editor: layoutEditorWindow; targetScreen: Quickshell.screens.length > 2 ? Quickshell.screens[2] : null }
    LayoutEditorProxyWindow { editor: layoutEditorWindow; targetScreen: Quickshell.screens.length > 3 ? Quickshell.screens[3] : null }

    ModuleLayoutEditorWindow {
        id: moduleLayoutEditorWindow
        active: shell.layoutEditMode
        onExitRequested: {
            shell.layoutEditMode = false
            shell.settingsVisible = true
        }
    }

    LayoutEditorWindow {
        id: layoutEditorWindow
        active: shell.settingsMoveMode
        onExitRequested: {
            shell.settingsMoveMode = false
            shell.settingsVisible = true
        }
    }

    HotkeyManager {
        id: hotkeyManager
        shellHost: shell
        settingsHost: settingsWidget
        dashboardHost: dashboardPanel
        launcherHost: launcherLoader.status === Loader.Ready ? launcherLoader.item : null
    }

}
