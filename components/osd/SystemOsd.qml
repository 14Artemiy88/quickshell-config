import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import "../primitives" as Primitives
import "../../js/player/PlayerImage.js" as PlayerImage
import "../../js/NotificationsGeometry.js" as NotificationsGeometry
import "../../js/notifications/NotificationAnimation.js" as NotificationAnimation
import "../../js/notifications/NotificationTimeout.js" as NotificationTimeout
import "../../js/osd/AudioOsdEvents.js" as AudioOsdEvents
import "../../js/osd/OsdPresentationLayout.js" as OsdPresentationLayout
import "../../js/osd/OsdTimeoutIndicator.js" as OsdTimeoutIndicator
import "../.."

// One click-through OSD surface per mode. Instances have independent visibility,
// timeouts and transitions so simultaneous Volume, Media and DND events coexist.
PanelWindow {
    id: root

    property var sink: root.presentationMode === "volume" ? Pipewire.defaultAudioSink : null
    property bool audioStateReady: false
    property int trackedSinkId: -1
    property string trackedSinkIdentity: ""
    property string trackedSinkProfile: ""
    // Coalesce PipeWire notify bursts so a queued callback always reads the latest default sink.
    property bool audioSyncScheduled: false
    // Invalidate deferred callbacks when the current PwNode is removed or the
    // PipeWire service starts a new synchronization cycle.
    property int audioSyncGeneration: 0
    // A separate service epoch rejects callbacks captured before PipeWire's
    // daemon/service restart, even if a new default sink is already available.
    property int pipewireServiceGeneration: 0
    property real volume: 0
    property bool muted: false
    property string audioOutputName: ""
    // A sleep/wake cycle may leave PipeWire connected but make the last audio
    // snapshot stale. Preserve the sink identity while priming fresh values.
    property bool applicationWasSuspended: Qt.application.state === Qt.ApplicationSuspended
    property double lastAudioHealthTickAt: Date.now()
    property double lastAudioResyncAt: 0
    property bool volumeOutputChanged: false
    property string volumeOutputPresentationName: ""
    property bool osdVisible: false
    property bool windowActive: false
    // Fixed by the instance in shell.qml: volume, media or dnd.
    property string presentationMode: "volume"
    property bool dndStateInitialized: false
    property bool dndEnabled: false
    property string mediaTitle: ""
    property string mediaArtist: ""
    property string mediaBackend: ""
    property string mediaBackendId: ""
    property string mediaImagePath: ""
    readonly property bool mediaCoverEnabled: PlayerImage.isCoverEnabled(root.mediaBackendId, Config.playerPriority)
    property real timeoutElapsed: 0
    property real timeoutLastTick: 0
    property real timeoutRemainingFraction: 1
    // Use explicit Config references here. Dynamic property access through
    // Config[key] does not reliably register QML notify dependencies, so live
    // edits could leave compact mode stale until the next presentation switch.
    readonly property bool compactMode: root.presentationMode === "media" ? Config.playerOsdCompactMode
        : (root.presentationMode === "dnd" ? Config.notificationsDndOsdCompactMode : Config.volumeOsdCompactMode)

    readonly property int activeHideDelay: Math.max(250, Math.round(Number(root.presentationMode === "media" ? Config.playerOsdHideDelay
        : (root.presentationMode === "dnd" ? Config.notificationsDndOsdHideDelay : Config.volumeOsdHideDelay)) || 1400))
    // Explicit bindings are important: an indexed Config lookup may not
    // subscribe to the property-specific change notification in Qt's binding
    // engine. The checkbox and style selector must update an already visible OSD.
    readonly property bool timeoutIndicatorEnabled: root.presentationMode === "media" ? Config.playerOsdShowTimeoutIndicator
        : (root.presentationMode === "dnd" ? Config.notificationsDndOsdShowTimeoutIndicator : Config.volumeOsdShowTimeoutIndicator)
    readonly property string timeoutIndicatorStyle: root.presentationMode === "media" ? Config.playerOsdTimeoutIndicatorStyle
        : (root.presentationMode === "dnd" ? Config.notificationsDndOsdTimeoutIndicatorStyle : Config.volumeOsdTimeoutIndicatorStyle)
    readonly property string timeoutIndicatorDirection: root.presentationMode === "media" ? Config.playerOsdTimeoutIndicatorDirection
        : (root.presentationMode === "dnd" ? Config.notificationsDndOsdTimeoutIndicatorDirection : Config.volumeOsdTimeoutIndicatorDirection)
    readonly property string timeoutBackgroundMode: root.presentationMode === "media" ? Config.playerOsdTimeoutBackgroundMode
        : (root.presentationMode === "dnd" ? Config.notificationsDndOsdTimeoutBackgroundMode : Config.volumeOsdTimeoutBackgroundMode)
    readonly property string timeoutBackgroundDirection: root.presentationMode === "media" ? Config.playerOsdTimeoutBackgroundDirection
        : (root.presentationMode === "dnd" ? Config.notificationsDndOsdTimeoutBackgroundDirection : Config.volumeOsdTimeoutBackgroundDirection)
    readonly property color timeoutIndicatorResolvedColor: {
        var configured = root.presentationMode === "media" ? String(Config.playerOsdTimeoutIndicatorColor || "").trim()
            : (root.presentationMode === "dnd" ? String(Config.notificationsDndOsdTimeoutIndicatorColor || "").trim()
                : String(Config.volumeOsdTimeoutIndicatorColor || "").trim())
        return configured.length > 0 ? configured : Config.accent
    }
    readonly property bool notificationIntegrationEnabled: root.presentationMode === "media" ? Config.playerOsdIntegrateWithNotifications
        : (root.presentationMode === "dnd" ? Config.notificationsDndOsdIntegrateWithNotifications : Config.volumeOsdIntegrateWithNotifications)
    readonly property bool volumeIconMuted: root.muted || root.volume <= 0
    readonly property int volumeIconSize: root.volumeIconMuted ? Config.volumeMutedIconSize : Config.volumeIconSize
    readonly property color volumeIconColor: {
        var configured = String((root.volumeIconMuted ? Config.volumeMutedIconColor : Config.volumeIconColor) || "").trim()
        return configured.length > 0 ? configured : Config.text
    }
    readonly property int volumeIconX: root.volumeIconMuted ? Config.volumeMutedIconX : Config.volumeIconX
    readonly property int volumeIconY: root.volumeIconMuted ? Config.volumeMutedIconY : Config.volumeIconY
    readonly property bool volumeIconEnabled: root.volumeIconMuted ? Config.volumeMutedIconEnabled : Config.volumeIconEnabled
    // Keep the existing 23px OSD presentation while the Volume module's base icon size remains 16px.
    readonly property real volumeOsdIconScale: 23 / 16
    readonly property int volumeOsdIconPixelSize: Config.uiFontSize(root.volumeIconSize * root.volumeOsdIconScale * (root.compactMode ? 0.86 : 1))
    readonly property color playerOsdFallbackIconColor: {
        var configured = String(Config.playerOsdFallbackIconColor || "").trim()
        return configured.length > 0 ? configured : (Config.playerOsdIntegrateWithNotifications ? Config.text : Config.textMuted)
    }
    // Preserve the legacy 23px integrated-card Glyph and 28px standalone OSD Glyph
    // while exposing a single size setting for both presentations.
    readonly property real playerOsdFallbackIconScale: Config.playerOsdIntegrateWithNotifications ? 23 / 28 : 1
    readonly property int playerOsdFallbackIconPixelSize: Config.uiFontSize(root.playerOsdFallbackIconSize * root.playerOsdFallbackIconScale * (root.compactMode ? 0.86 : 1))
    readonly property real notificationUiScale: Config.moduleUiScale()
    readonly property var notificationTargetScreen: ScreenTopology.resolveScreen(
        (Settings.moduleMonitors || {}).notifications || Config.monitorName,
        Config.monitorName
    )
    readonly property var notificationGeometry: Settings.geometryForLayout
        ? Settings.geometryForLayout("notifications")
        : ((Settings.geometry || {}).notifications || [-999999, 16, Config.notificationsCardWidth, 0])
    readonly property int notificationCardBaseWidth: Math.max(280, Math.min(600,
        Number(root.notificationGeometry && root.notificationGeometry[2]) || Number(Config.notificationsCardWidth) || 380))
    readonly property int notificationCardWidth: Math.round(root.notificationCardBaseWidth * root.notificationUiScale * (root.compactMode ? 0.9 : 1))
    readonly property int notificationCardPadding: Math.round(Math.max(0, Math.min(32, Number(Config.notificationsCardPadding))) * root.notificationUiScale * (root.compactMode ? 0.75 : 1))
    readonly property int notificationLeadingVisualSize: Math.round(Math.max(24, Math.min(72, Number(Config.notificationsLeadingVisualSize) || 48)) * root.notificationUiScale * (root.compactMode ? 0.82 : 1))
    readonly property int notificationLeadingVisualRadius: Math.max(0, Math.min(root.notificationLeadingVisualSize / 2,
        Math.round(Number(Config.notificationsLeadingVisualRadius) * root.notificationUiScale)))
    readonly property int notificationFrameRadius: Math.max(0,
        Math.round(Config.scaledCornerRadius(Config.frameRadius) * root.notificationUiScale))
    readonly property int notificationFrameBorderWidth: Settings.moduleFrames.notifications !== false && Config.cardBordersEnabled
        ? Math.max(1, Math.round(Config.frameBorderWidth * root.notificationUiScale)) : 0
    readonly property int notificationStackHeight: Math.max(0, Number(Settings.notificationsWindowHeight) || 0)
    readonly property int notificationStackGap: Math.round(12 * root.notificationUiScale)
    readonly property int osdStackGap: Math.round(10 * root.notificationUiScale)
    readonly property int precedingOsdStackHeight: OsdPresentationLayout.precedingStackHeight(
        root.presentationMode,
        root.notificationIntegrationEnabled,
        ({
            volume: OsdPresentationLayout.surfaceState(Config.volumeOsdSurfaceActive,
                Config.volumeOsdIntegrateWithNotifications, Config.volumeOsdSurfaceHeight),
            media: OsdPresentationLayout.surfaceState(Config.playerOsdSurfaceActive,
                Config.playerOsdIntegrateWithNotifications, Config.playerOsdSurfaceHeight),
            dnd: OsdPresentationLayout.surfaceState(Config.notificationsDndOsdSurfaceActive,
                Config.notificationsDndOsdIntegrateWithNotifications, Config.notificationsDndOsdSurfaceHeight)
        }),
        root.osdStackGap
    )
    readonly property int integratedTextGap: Math.round((root.compactMode ? 2 : 3) * root.notificationUiScale)
    readonly property int integratedAppNameLineHeight: Config.uiFontSize(Math.max(8, Math.min(24, Number(Config.notificationsAppNameFontSize) || 11))) + Math.round(2 * root.notificationUiScale)
    readonly property int integratedSummaryLineHeight: Config.uiFontSize(Math.max(8, Math.min(32, Number(Config.notificationsSummaryFontSize) || 14)) * (root.compactMode ? 0.9 : 1)) + Math.round(2 * root.notificationUiScale)
    readonly property int integratedBodyLineHeight: Config.uiFontSize(Math.max(8, Math.min(32, Number(Config.notificationsBodyFontSize) || 12))) + Math.round(2 * root.notificationUiScale)
    readonly property int integratedVolumeLineHeight: Math.max(Config.uiFontSize(14), Math.round(8 * root.notificationUiScale)) + Math.round(2 * root.notificationUiScale)
    readonly property int integratedTextBlockHeight: root.compactMode
        ? root.integratedSummaryLineHeight + (root.presentationMode === "volume" ? root.integratedTextGap + root.integratedVolumeLineHeight : 0)
        : (Config.notificationsShowAppName !== false
            ? root.integratedAppNameLineHeight + root.integratedTextGap : 0)
            + root.integratedSummaryLineHeight + root.integratedTextGap
            + (root.presentationMode === "volume" ? root.integratedVolumeLineHeight
                + (root.volumeOutputChanged ? root.integratedTextGap + root.integratedBodyLineHeight : 0) : root.integratedBodyLineHeight)
    readonly property int notificationLeft: NotificationsGeometry.resolvedCoordinate(
        root.notificationGeometry, 0,
        root.notificationTargetScreen ? root.notificationTargetScreen.width : 1920,
        root.notificationCardWidth, 16)
    readonly property int notificationVerticalOffset: NotificationsGeometry.resolvedCoordinate(
        root.notificationGeometry, 1,
        root.notificationTargetScreen ? root.notificationTargetScreen.width : 1920,
        root.notificationCardWidth, 16)
    readonly property bool notificationBottomAnchored: String(Config.notificationsVerticalAnchor || "top") === "bottom"
    // Keep the familiar compact OSD proportions, but let the card grow when
    // font scale, module scale or notification padding would otherwise clip it.
    readonly property int integratedCardHeight: Math.max(
        Math.round((root.compactMode ? (root.presentationMode === "media" ? 62 : 54) : (root.presentationMode === "media" ? 80 : 72)) * root.notificationUiScale),
        Math.max(root.notificationLeadingVisualSize, root.integratedTextBlockHeight)
            + root.notificationCardPadding * 2 + Math.round(2 * root.notificationUiScale))
    readonly property string integratedAppName: root.presentationMode === "media" ? "Плеер"
        : (root.presentationMode === "volume" && root.volumeOutputChanged ? "Аудиовыход" : "Система")
    readonly property string integratedSummary: root.presentationMode === "media" ? root.mediaTitle
        : (root.presentationMode === "dnd"
            ? (root.dndEnabled ? "Не беспокоить включён" : "Не беспокоить выключен")
            : (root.volumeOutputChanged ? (root.volumeOutputPresentationName || "Выходное устройство") : "Громкость"))
    readonly property string integratedDescription: root.presentationMode === "media"
        ? [root.mediaArtist, root.mediaBackend].filter(function(value) { return String(value || "").trim() !== "" }).join(" · ")
        : (root.presentationMode === "dnd"
            ? (root.dndEnabled ? "Всплывающие уведомления фильтруются" : "Обычный показ уведомлений")
            : (root.volumeOutputChanged ? (root.muted ? "Без звука" : "Громкость " + String(Math.round(root.volume)) + "%")
                : (root.muted ? "Без звука" : "Уровень системного выхода")))

    // Integration changes the card layout, not the OSD's own animation controls.
    // Keep each presentation tied to its own profile and duration in both modes.
    readonly property string activeAnimationProfile: root.presentationMode === "media" ? Config.animationPlayerOsdMorphProfile
        : (root.presentationMode === "dnd" ? Config.animationNotificationsDndOsdMorphProfile : Config.animationVolumeOsdMorphProfile)
    readonly property int animationDuration: Config.animationDurationForProfile(
        true, root.activeAnimationProfile,
        root.presentationMode === "media" ? Config.playerOsdAnimationDuration
            : (root.presentationMode === "dnd" ? Config.notificationsDndOsdAnimationDuration : Config.volumeOsdAnimationDuration),
        "appearance")

    readonly property var resolvedOsdScreen: ScreenTopology.surfacesReady
        ? (root.notificationIntegrationEnabled ? root.notificationTargetScreen : ScreenTopology.firstScreen())
        : null
    // Keep the transparent layer surface mapped while idle. Mapping/unmapping
    // triggers KWin's own window fade, which overrides the selected slide/none
    // transition. Collapse the inactive surface to 1x1 like Notifications does.
    visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.resolvedOsdScreen)
    screen: root.resolvedOsdScreen
    // Keep the mapped surface at its final geometry even while idle. The
    // AnimatedVisibility child needs the real travel distance when a slide
    // starts; collapsing this layer to 1x1 makes the entrance appear instant.
    // Its empty mask and hidden content keep the idle surface click-through.
    implicitWidth: root.notificationIntegrationEnabled ? root.notificationCardWidth : 1
    implicitHeight: root.notificationIntegrationEnabled
        ? root.integratedCardHeight
        : Math.round((root.compactMode
            ? (root.presentationMode === "media" ? 90 : (root.presentationMode === "volume" && root.volumeOutputChanged ? 76 : 62))
            : (root.presentationMode === "media" ? 112 : (root.presentationMode === "volume" && root.volumeOutputChanged ? 96 : 82))) * Config.moduleUiScale())
    color: Config.transparent
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    anchors.left: true
    anchors.right: !root.notificationIntegrationEnabled
    anchors.top: !root.notificationIntegrationEnabled || !root.notificationBottomAnchored
    anchors.bottom: root.notificationIntegrationEnabled && root.notificationBottomAnchored
    margins.left: root.notificationIntegrationEnabled ? root.notificationLeft : 0
    margins.top: root.notificationIntegrationEnabled
        ? (root.notificationBottomAnchored ? 0 : root.notificationVerticalOffset
            + (root.notificationStackHeight > 0 ? root.notificationStackHeight + root.notificationStackGap : 0)
            + root.precedingOsdStackHeight)
        : (screen ? Math.round(screen.height * 0.10) : 64) + root.precedingOsdStackHeight
    margins.bottom: root.notificationIntegrationEnabled && root.notificationBottomAnchored
        ? root.notificationVerticalOffset
            + (root.notificationStackHeight > 0 ? root.notificationStackHeight + root.notificationStackGap : 0)
            + root.precedingOsdStackHeight
        : 0
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {}

    function integrationEnabledForMode(mode) {
        if (mode === "volume") return Config.volumeOsdIntegrateWithNotifications === true
        if (mode === "media") return Config.playerOsdIntegrateWithNotifications === true
        if (mode === "dnd") return Config.notificationsDndOsdIntegrateWithNotifications === true
        return false
    }

    function syncSharedSurfaceState() {
        var active = root.windowActive === true
        var height = active ? Math.max(0, Number(root.implicitHeight) || 0) : 0
        if (root.presentationMode === "volume") {
            Config.volumeOsdSurfaceActive = active
            Config.volumeOsdSurfaceHeight = height
        } else if (root.presentationMode === "media") {
            Config.playerOsdSurfaceActive = active
            Config.playerOsdSurfaceHeight = height
        } else if (root.presentationMode === "dnd") {
            Config.notificationsDndOsdSurfaceActive = active
            Config.notificationsDndOsdSurfaceHeight = height
        }
    }

    Component.onCompleted: {
        root.syncSharedSurfaceState()
        if (root.presentationMode === "dnd")
            root.syncDndState()
        if (root.presentationMode === "volume")
            root.scheduleAudioSync()
        // Recheck DND after the component has completed and startup bindings
        // have settled. Keep both startup paths in this single QML handler.
        Qt.callLater(root.syncDndState)
    }
    Component.onDestruction: {
        root.windowActive = false
        root.syncSharedSurfaceState()
    }
    onWindowActiveChanged: root.syncSharedSurfaceState()
    onImplicitHeightChanged: root.syncSharedSurfaceState()

    function backendLabel(backend) {
        var id = String(backend || "").trim().toLowerCase()
        var labels = ({
            deadbeef: "DeaDBeeF",
            mopidy: "Mopidy",
            mpv: "mpv",
            spotify: "Spotify",
            "plasma-browser-integration": "Браузер",
            "org.telegram.desktop": "Telegram"
        })
        return labels[id] || id
    }

    function restartTimeoutCountdown() {
        root.timeoutElapsed = 0
        root.timeoutLastTick = Date.now()
        root.timeoutRemainingFraction = 1
        hideTimer.restart()
    }

    function updateTimeoutCountdown() {
        if (!root.osdVisible) return
        var tickNow = Date.now()
        var tickElapsed = NotificationTimeout.elapsedDelta(root.timeoutLastTick, tickNow)
        root.timeoutLastTick = tickNow
        if (tickElapsed > 0)
            root.timeoutElapsed += tickElapsed
        root.timeoutRemainingFraction = NotificationTimeout.remainingFraction(root.timeoutElapsed, root.activeHideDelay)
    }

    function extractMediaTitle(snapshot) {
        var data = snapshot || ({})
        var backend = String(data.player || "").trim().toLowerCase()
        return String(backend === "deadbeef" ? (data.third_line || data.first_line || "") : (data.first_line || "")).trim()
    }

    function extractMediaArtist(snapshot) {
        var data = snapshot || ({})
        var backend = String(data.player || "").trim().toLowerCase()
        if (backend === "deadbeef" || backend === "mopidy")
            return String(data.text || "").trim()
        return String(data.second_line || "").trim()
    }

    function presentationEnabled(mode) {
        if (mode === "volume") return Config.volumeOsdEnabled === true
        if (mode === "media") return Config.playerOsdEnabled === true
        if (mode === "dnd") return Settings.notifications === true && Config.notificationsDndOsdEnabled === true
        return false
    }

    function applyPresentationNow(mode, payload) {
        if (mode !== root.presentationMode || !root.presentationEnabled(mode))
            return false

        if (mode === "volume") {
            var volumeData = payload && typeof payload === "object" ? payload : ({})
            root.volumeOutputChanged = volumeData.outputDeviceChanged === true
            root.volumeOutputPresentationName = root.volumeOutputChanged
                ? String(volumeData.outputDeviceName || root.audioOutputName || "Выходное устройство").trim()
                : ""
        } else {
            root.volumeOutputChanged = false
            root.volumeOutputPresentationName = ""
        }

        if (mode === "media") {
            var data = payload && typeof payload === "object" ? payload : ({})
            var title = root.extractMediaTitle(data)
            if (!title) return false
            root.mediaTitle = title
            root.mediaArtist = root.extractMediaArtist(data)
            root.mediaBackend = root.backendLabel(data.player)
            root.mediaBackendId = String(data.player || "")
            var rawImage = String(data.image || "")
            if (rawImage.endsWith("/assets/1px.png") || rawImage.endsWith("/album_cover.png"))
                rawImage = ""
            root.mediaImagePath = rawImage ? PlayerImage.imageSourceForPath(rawImage, Quickshell.shellDir) : ""
        } else if (mode === "dnd") {
            root.dndEnabled = payload === true
        }

        root.windowActive = true
        root.osdVisible = true
        root.restartTimeoutCountdown()
        unloadTimer.stop()
        return true
    }

    function requestPresentation(mode, payload) {
        // Each SystemOsd instance owns exactly one mode. No mode can replace,
        // queue behind or reset the countdown/animation of another instance.
        if (mode !== root.presentationMode || !root.presentationEnabled(mode))
            return false
        return root.applyPresentationNow(mode, payload)
    }

    function completeHideTransition() {
        if (root.osdVisible || !root.windowActive || osdVisibility.running)
            return false
        unloadTimer.stop()
        root.windowActive = false
        return true
    }

    function cancelPresentation(mode) {
        if (mode !== root.presentationMode)
            return false
        hideTimer.stop()
        root.timeoutRemainingFraction = 0
        root.timeoutLastTick = 0
        root.osdVisible = false
        if (root.windowActive)
            unloadTimer.restart()
        return true
    }

    function showMediaOsd(snapshot) {
        if (root.presentationMode !== "media") return false
        var data = snapshot && typeof snapshot === "object" ? snapshot : ({})
        var title = root.extractMediaTitle(data)
        if (!title || !Config.playerOsdEnabled)
            return false
        // Copy primitive fields so the card owns a stable snapshot while visible.
        var payload = {
            player: String(data.player || ""),
            first_line: String(data.first_line || ""),
            second_line: String(data.second_line || ""),
            third_line: String(data.third_line || ""),
            text: String(data.text || ""),
            image: String(data.image || "")
        }
        return root.requestPresentation("media", payload)
    }

    function showVolumeOsd(outputDeviceChanged) {
        if (root.presentationMode !== "volume") return false
        var previousPayload = {
            outputDeviceChanged: root.windowActive && root.volumeOutputChanged,
            outputDeviceName: root.volumeOutputPresentationName
        }
        var currentState = {
            deviceName: root.audioOutputName,
            volume: root.volume,
            muted: root.muted
        }
        return root.requestPresentation("volume", AudioOsdEvents.volumePresentationPayload(
            previousPayload, currentState, outputDeviceChanged === true))
    }

    function showDndOsd(enabled) {
        if (root.presentationMode !== "dnd") return false
        return root.requestPresentation("dnd", enabled === true)
    }

    function syncDndState() {
        if (root.presentationMode !== "dnd") return
        var nextEnabled = Config.notificationsDoNotDisturb === true
        // Profile restoration and initial settings migration must not look like
        // user actions. Only compare DND after Settings reports that loading ended.
        if (!Settings.loaded) {
            root.dndEnabled = nextEnabled
            root.dndStateInitialized = false
            return
        }
        if (!root.dndStateInitialized) {
            root.dndEnabled = nextEnabled
            root.dndStateInitialized = true
            return
        }
        if (nextEnabled === root.dndEnabled)
            return
        root.dndEnabled = nextEnabled
        root.showDndOsd(nextEnabled)
    }

    function markAudioSnapshotStale() {
        if (root.presentationMode !== "volume") return
        // A queued callback may belong to the node that has just disappeared.
        // Release its scheduling slot and make the callback a no-op; a newer
        // ready/default-node event may now schedule a fresh generation.
        root.audioSyncGeneration += 1
        root.audioSyncScheduled = false
        var stale = AudioOsdEvents.invalidateSinkSnapshot({
            initialized: root.audioStateReady,
            trackedSinkId: root.trackedSinkId,
            deviceIdentity: root.trackedSinkIdentity,
            deviceProfile: root.trackedSinkProfile,
            volume: root.volume,
            muted: root.muted,
            deviceName: root.audioOutputName
        })
        root.audioStateReady = stale.initialized
        root.trackedSinkId = stale.trackedSinkId
        root.trackedSinkIdentity = stale.deviceIdentity
        root.trackedSinkProfile = stale.deviceProfile
        root.volume = stale.volume
        root.muted = stale.muted
        root.audioOutputName = stale.deviceName
    }

    function scheduleAudioSync() {
        if (root.presentationMode !== "volume") return false
        // PipeWire can emit ready/default-sink/node/audio notifications in one
        // event-loop turn. Keep only one deferred read; it resolves root.sink
        // when it runs, so intermediate nodes cannot overwrite the final state.
        if (root.audioSyncScheduled)
            return false
        var generation = root.audioSyncGeneration
        var serviceGeneration = root.pipewireServiceGeneration
        root.audioSyncScheduled = true
        Qt.callLater(function() {
            // Never let a callback for a removed PwNode or an earlier PipeWire
            // service epoch clear a newer pending sync or publish stale state.
            if (generation !== root.audioSyncGeneration)
                return
            if (!AudioOsdEvents.isCurrentPipewireServiceGeneration(serviceGeneration, root.pipewireServiceGeneration))
                return
            root.audioSyncScheduled = false
            root.syncAudioState()
        })
        return true
    }

    function requestAudioResync() {
        if (root.presentationMode !== "volume") return false
        var now = Date.now()
        // Qt's application-state notification and the timer-gap fallback can
        // report the same wake. Coalesce them into one snapshot refresh.
        if (!AudioOsdEvents.shouldRequestAudioResync(root.lastAudioResyncAt, now, 2500))
            return false
        root.lastAudioResyncAt = now
        root.markAudioSnapshotStale()
        if (Pipewire.ready)
            root.scheduleAudioSync()
        return true
    }

    function syncAudioState() {
        if (root.presentationMode !== "volume") return
        // Pipewire.ready is the service-wide synchronization barrier. A stale
        // PwNode can briefly remain readable while the service reconnects.
        if (!Pipewire.ready) {
            root.markAudioSnapshotStale()
            return
        }
        // A default sink can disappear before its replacement is fully bound.
        // Do not read its audio properties until both the node and audio interface
        // are available through PwObjectTracker.
        if (!root.sink || root.sink.ready !== true || root.sink.isSink === false || !root.sink.audio) {
            root.markAudioSnapshotStale()
            return
        }

        var update = AudioOsdEvents.resolveSinkUpdate({
            initialized: root.audioStateReady,
            trackedSinkId: root.trackedSinkId,
            deviceIdentity: root.trackedSinkIdentity,
            deviceProfile: root.trackedSinkProfile,
            volume: root.volume,
            muted: root.muted,
            deviceName: root.audioOutputName
        }, root.sink)

        if (!update.ready) {
            // PipeWire may briefly clear defaultAudioSink while changing output
            // devices. Keep the last stable ID and wait for the next ready node.
            root.markAudioSnapshotStale()
            return
        }

        root.trackedSinkId = update.trackedSinkId
        root.trackedSinkIdentity = update.deviceIdentity
        root.trackedSinkProfile = update.deviceProfile
        root.volume = update.volume
        root.muted = update.muted
        root.audioOutputName = update.deviceName
        root.audioStateReady = true

        // First initialization is silent. A stable ID change is a device event;
        // level and mute changes on the same sink remain ordinary volume OSDs.
        if (update.deviceChanged)
            root.showVolumeOsd(true)
        else if (update.audioChanged)
            root.showVolumeOsd(false)
    }

    PwObjectTracker {
        // Do not bind nodes while PipeWire is synchronizing or tearing down.
        // PwNode.audio.volume/muted require a bound node; Pipewire.ready is the
        // service-wide barrier before we re-enter the tracker on reconnect.
        objects: root.presentationMode === "volume" && Pipewire.ready && root.sink ? [root.sink] : []
    }

    Connections {
        target: root.presentationMode === "volume" ? Pipewire : null
        function onReadyChanged() {
            // Every ready transition starts a distinct service epoch. A queued
            // Qt.callLater from before a rapid restart must not touch the new one.
            root.pipewireServiceGeneration = AudioOsdEvents.nextPipewireServiceGeneration(root.pipewireServiceGeneration)
            if (!Pipewire.ready) {
                root.markAudioSnapshotStale()
                return
            }
            root.scheduleAudioSync()
        }
        function onDefaultAudioSinkChanged() {
            root.markAudioSnapshotStale()
            if (Pipewire.ready)
                root.scheduleAudioSync()
        }
    }

    Connections {
        target: root.presentationMode === "volume" ? root.sink : null
        function onReadyChanged() {
            if (!root.sink || !root.sink.ready)
                root.markAudioSnapshotStale()
            else
                root.scheduleAudioSync()
        }
    }

    // PwNode has no audioChanged signal; PwNodeAudio.volume notifies through volumesChanged.
    Connections {
        target: root.presentationMode === "volume" && root.sink ? root.sink.audio : null
        function onVolumesChanged() { root.scheduleAudioSync() }
        function onMutedChanged() { root.scheduleAudioSync() }
    }

    onSinkChanged: {
        if (root.presentationMode !== "volume") return
        root.markAudioSnapshotStale()
        // Preserve trackedSinkId across PipeWire's transient null default sink.
        if (Pipewire.ready)
            root.scheduleAudioSync()
    }

    Connections {
        target: Qt.application
        function onStateChanged() {
            if (root.presentationMode !== "volume") return
            if (Qt.application.state === Qt.ApplicationSuspended) {
                root.applicationWasSuspended = true
                root.markAudioSnapshotStale()
                return
            }
            if (Qt.application.state !== Qt.ApplicationActive || !root.applicationWasSuspended)
                return
            root.applicationWasSuspended = false
            root.requestAudioResync()
        }
    }

    Timer {
        id: audioHealthTimer
        interval: 1000
        running: root.presentationMode === "volume"
        repeat: true
        onTriggered: {
            var now = Date.now()
            var elapsed = now - root.lastAudioHealthTickAt
            root.lastAudioHealthTickAt = now
            // Some desktops do not deliver Qt.ApplicationSuspended. A long
            // wall-clock gap is the fallback wake detector used by Mopidy too.
            if (AudioOsdEvents.shouldResyncAfterTickGap(elapsed, 5000))
                root.requestAudioResync()
        }
    }

    // Qt restarts a running Timer when its interval changes. Restart the wall-clock
    // progress accumulator at the same moment so the visual and hide deadline stay aligned.
    onActiveHideDelayChanged: {
        if (root.osdVisible)
            root.restartTimeoutCountdown()
    }

    Connections {
        target: Config
        function onVolumeOsdEnabledChanged() {
            if (root.presentationMode === "volume" && !Config.volumeOsdEnabled) root.cancelPresentation("volume")
        }
        function onPlayerOsdEnabledChanged() {
            if (root.presentationMode === "media" && !Config.playerOsdEnabled) root.cancelPresentation("media")
        }
        function onNotificationsDndOsdEnabledChanged() {
            if (root.presentationMode === "dnd" && !Config.notificationsDndOsdEnabled) root.cancelPresentation("dnd")
        }
        function onNotificationsDoNotDisturbChanged() { if (root.presentationMode === "dnd") root.syncDndState() }
    }

    Connections {
        target: Settings
        function onLoadedChanged() {
            if (Settings.loaded && root.presentationMode === "dnd") root.syncDndState()
        }
        function onNotificationsChanged() {
            if (root.presentationMode === "dnd" && !Settings.notifications) root.cancelPresentation("dnd")
        }
    }

    Timer {
        id: timeoutIndicatorTimer
        // OSD is visible only briefly. Keep a low-cost wall-clock accumulator
        // even while hidden indicators are disabled so toggling it mid-display
        // starts at the correct remaining fraction. Use display cadence when shown.
        interval: root.timeoutIndicatorEnabled ? 16 : 100
        running: root.osdVisible
        repeat: true
        onTriggered: root.updateTimeoutCountdown()
    }

    Timer {
        id: hideTimer
        interval: root.activeHideDelay
        repeat: false
        onTriggered: {
            root.timeoutElapsed = root.activeHideDelay
            root.timeoutRemainingFraction = 0
            root.timeoutLastTick = 0
            root.osdVisible = false
            unloadTimer.restart()
        }
    }

    Timer {
        id: unloadTimer
        // Fallback for immediate/disabled transitions. Keep this surface mapped
        // until its own exit animation finishes, independent of other OSDs.
        interval: Math.max(40, (osdVisibility.activeAnimationStyle !== "none"
            && osdVisibility.activeDuration > 0
                ? osdVisibility.activeTransitionDuration : 0) + 40)
        repeat: false
        onTriggered: root.completeHideTransition()
    }

    Connections {
        target: osdVisibility
        function onRunningChanged() {
            if (osdVisibility.running) return
            // Let AnimatedVisibility finish its onFinished handler before
            // unmapping this mode's independent surface.
            Qt.callLater(function() { root.completeHideTransition() })
        }
    }

    Primitives.AnimatedVisibility {
        id: osdVisibility
        anchors.fill: parent
        shown: root.osdVisible
        // OSD transitions remain independent from the Notifications animation,
        // even when their visual card is integrated into the notification stack.
        animationStyle: "fade"
        showAnimationStyle: root.presentationMode === "media" ? Config.playerOsdShowAnimationStyle
            : (root.presentationMode === "dnd" ? Config.notificationsDndOsdShowAnimationStyle : Config.volumeOsdShowAnimationStyle)
        hideAnimationStyle: root.presentationMode === "media" ? Config.playerOsdHideAnimationStyle
            : (root.presentationMode === "dnd" ? Config.notificationsDndOsdHideAnimationStyle : Config.volumeOsdHideAnimationStyle)
        animationProfile: root.activeAnimationProfile
        duration: root.animationDuration

        Rectangle {
            anchors.centerIn: parent
            width: root.notificationIntegrationEnabled
                ? root.notificationCardWidth
                : (root.compactMode
                    ? (root.presentationMode === "media" ? 380 : (root.presentationMode === "dnd" ? 300 : 260))
                    : (root.presentationMode === "media" ? 440 : (root.presentationMode === "dnd" ? 360 : 310)))
            height: root.notificationIntegrationEnabled
                ? root.integratedCardHeight
                : (root.compactMode
                    ? (root.presentationMode === "media" ? 76 : (root.presentationMode === "dnd" ? 58 : (root.volumeOutputChanged ? 66 : 52)))
                    : (root.presentationMode === "media" ? 92 : (root.presentationMode === "dnd" ? 72 : (root.volumeOutputChanged ? 78 : 64))))
            scale: root.notificationIntegrationEnabled ? 1 : Config.moduleUiScale()
            color: root.notificationIntegrationEnabled
                ? (Settings.moduleBackgrounds.notifications !== false ? Config.notificationsBackgroundColor : Config.transparent)
                : Config.background
            border.color: Config.baseColor
            border.width: root.notificationIntegrationEnabled
                ? root.notificationFrameBorderWidth
                : (Config.popupBordersEnabled ? Config.frameBorderWidth : 0)
            radius: root.notificationIntegrationEnabled
                ? root.notificationFrameRadius
                : Config.scaledCornerRadius(Config.frameRadius)
            antialiasing: true

            // Background countdown supports both the notification-style shrinking fill
            // and the original soft-fade treatment. Existing profiles default to Fade.
            Rectangle {
                readonly property var fillGeometry: OsdTimeoutIndicator.backgroundGeometry(
                    parent.width, parent.height, parent.border.width, root.timeoutRemainingFraction,
                    root.timeoutBackgroundMode, root.timeoutBackgroundDirection)
                x: fillGeometry.x
                y: fillGeometry.y
                width: fillGeometry.width
                height: fillGeometry.height
                z: 0
                radius: Math.max(0, parent.radius - parent.border.width)
                color: root.timeoutIndicatorResolvedColor
                opacity: fillGeometry.opacity
                visible: root.timeoutIndicatorEnabled
                    && root.timeoutIndicatorStyle === "background"
                    && root.osdVisible
            }

            RowLayout {
                visible: root.notificationIntegrationEnabled
                anchors.fill: parent
                anchors.margins: root.notificationCardPadding
                spacing: Math.round(12 * root.notificationUiScale)

                Rectangle {
                    Layout.preferredWidth: root.notificationLeadingVisualSize
                    Layout.preferredHeight: root.notificationLeadingVisualSize
                    radius: root.notificationLeadingVisualRadius
                    color: Config.notificationsShowAppIconBackground ? Config.baseColor : Config.transparent
                    clip: true

                    Image {
                        id: integratedMediaCover
                        anchors.fill: parent
                        source: root.presentationMode === "media" && root.mediaCoverEnabled ? root.mediaImagePath : ""
                        visible: root.presentationMode === "media" && status === Image.Ready
                        asynchronous: true
                        cache: true
                        fillMode: Image.PreserveAspectCrop
                    }
                    Text {
                        anchors.fill: parent
                        visible: root.presentationMode !== "media" || integratedMediaCover.status !== Image.Ready
                        text: root.presentationMode === "volume"
                            ? (root.volumeIconMuted ? Config.volumeMutedIcon : Config.volumeIcon)
                            : (root.presentationMode === "media" ? Config.playerOsdFallbackIcon : "DND")
                        color: root.presentationMode === "volume" ? root.volumeIconColor
                            : (root.presentationMode === "media" ? root.playerOsdFallbackIconColor : Config.text)
                        font.family: Config.font
                        font.pixelSize: root.presentationMode === "volume"
                            ? root.volumeOsdIconPixelSize
                            : (root.presentationMode === "media" ? root.playerOsdFallbackIconPixelSize : Config.uiFontSize(13))
                        font.bold: root.presentationMode === "dnd"
                        opacity: root.presentationMode === "volume" ? (root.volumeIconEnabled ? 1 : 0)
                            : (root.presentationMode === "media" && !Config.playerOsdFallbackIconEnabled ? 0 : 1)
                        transform: Translate {
                            x: root.presentationMode === "volume" ? root.volumeIconX
                                : (root.presentationMode === "media" ? Config.playerOsdFallbackIconX : 0)
                            y: root.presentationMode === "volume" ? root.volumeIconY
                                : (root.presentationMode === "media" ? Config.playerOsdFallbackIconY : 0)
                        }
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: root.integratedTextGap

                    Primitives.StyledText {
                       styleId: "notificationsAppNameFont"
                        Layout.fillWidth: true
                        visible: !root.compactMode && Config.notificationsShowAppName !== false
                        text: root.integratedAppName
                        color: Config.notificationsAppNameColor || Config.text
                        font.family: Config.resolveFontFamily(Config.notificationsAppNameFont)
                        font.pixelSize: Config.uiFontSize(Math.max(8, Math.min(24, Number(Config.notificationsAppNameFontSize) || 11)))
                        font.bold: Config.notificationsAppNameBold
                        transform: Translate { x: Config.notificationsAppNameX; y: Config.notificationsAppNameY }
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "notificationsSummaryFont"
                        Layout.fillWidth: true
                        text: root.integratedSummary
                        color: Config.notificationsSummaryColor || Config.text
                        font.family: Config.resolveFontFamily(Config.notificationsSummaryFont)
                        font.pixelSize: Config.uiFontSize(Math.max(8, Math.min(32, Number(Config.notificationsSummaryFontSize) || 14)) * (root.compactMode ? 0.9 : 1))
                        font.bold: true
                        transform: Translate { x: Config.notificationsSummaryX; y: Config.notificationsSummaryY }
                        elide: Text.ElideRight
                    }
                    Primitives.StyledText {
                       styleId: "notificationsBodyFont"
                        Layout.fillWidth: true
                        visible: !root.compactMode && (root.presentationMode !== "volume" || root.volumeOutputChanged) && root.integratedDescription !== ""
                        text: root.integratedDescription
                        color: Config.notificationsBodyColor || Config.textMuted
                        font.family: Config.resolveFontFamily(Config.notificationsBodyFont)
                        font.pixelSize: Config.uiFontSize(Math.max(8, Math.min(32, Number(Config.notificationsBodyFontSize) || 12)))
                        transform: Translate { x: Config.notificationsBodyX; y: Config.notificationsBodyY }
                        elide: Text.ElideRight
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.presentationMode === "volume"
                        spacing: Math.round((root.compactMode ? 5 : 8) * root.notificationUiScale)

                        Primitives.ProgressTrack {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(3, Math.round((root.compactMode ? 4 : 6) * root.notificationUiScale))
                            value: root.muted ? 0 : root.volume
                            valueAnimationDuration: 110
                            valueAnimationProfile: Config.animationVolumeOsdMorphProfile
                            fillColor: Config.volumeFill
                            trackColor: Config.volumeTrack
                            radius: Config.volumeTrackRadius
                        }
                        Text {
                            Layout.preferredWidth: Math.round(54 * root.notificationUiScale)
                            text: root.muted ? "Mute" : String(Math.round(root.volume)) + "%"
                            color: Config.notificationsBodyColor || Config.textMuted
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.uiFontSize(root.compactMode ? 12 : 14)
                            font.bold: true
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }

            RowLayout {
                visible: !root.notificationIntegrationEnabled && root.presentationMode === "media"
                anchors.fill: parent
                anchors.leftMargin: root.compactMode ? 9 : 13
                anchors.rightMargin: root.compactMode ? 9 : 13
                anchors.topMargin: root.compactMode ? 7 : 10
                anchors.bottomMargin: root.compactMode ? 7 : 10
                spacing: root.compactMode ? 8 : 12

                Rectangle {
                    Layout.preferredWidth: root.compactMode ? 54 : 72
                    Layout.preferredHeight: root.compactMode ? 54 : 72
                    radius: Math.max(0, Config.scaledCornerRadius(Config.frameRadius - 2))
                    color: Config.baseColor
                    clip: true

                    Image {
                        id: mediaCover
                        anchors.fill: parent
                        visible: status === Image.Ready
                        source: root.mediaCoverEnabled ? root.mediaImagePath : ""
                        asynchronous: true
                        cache: true
                        fillMode: Image.PreserveAspectCrop
                    }
                    Text {
                        anchors.fill: parent
                        visible: mediaCover.status !== Image.Ready
                        text: Config.playerOsdFallbackIcon
                        color: root.playerOsdFallbackIconColor
                        font.family: Config.font
                        font.pixelSize: root.playerOsdFallbackIconPixelSize
                        opacity: Config.playerOsdFallbackIconEnabled ? 1 : 0
                        transform: Translate { x: Config.playerOsdFallbackIconX; y: Config.playerOsdFallbackIconY }
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 3

                    Text {
                        Layout.fillWidth: true
                        text: root.mediaBackend
                        visible: !root.compactMode
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(9)
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.mediaTitle
                        color: Config.text
                        font.family: Config.font
                        font.pixelSize: Config.uiFontSize(root.compactMode ? 12 : 14)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: !root.compactMode && root.mediaArtist !== ""
                        text: root.mediaArtist
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(11)
                        elide: Text.ElideRight
                    }
                }
            }

            RowLayout {
                visible: !root.notificationIntegrationEnabled && root.presentationMode === "dnd"
                anchors.fill: parent
                anchors.leftMargin: root.compactMode ? 10 : 16
                anchors.rightMargin: root.compactMode ? 10 : 16
                anchors.topMargin: root.compactMode ? 6 : 10
                anchors.bottomMargin: root.compactMode ? 6 : 10
                spacing: root.compactMode ? 9 : 13

                Rectangle {
                    Layout.preferredWidth: root.compactMode ? 36 : 48
                    Layout.preferredHeight: root.compactMode ? 36 : 48
                    radius: Math.max(0, Config.scaledCornerRadius(Config.frameRadius - 2))
                    color: root.dndEnabled ? Config.accent : Config.baseColor
                    Text {
                        anchors.fill: parent
                        text: "DND"
                        color: root.dndEnabled ? Config.black : Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(root.compactMode ? 11 : 13)
                        font.weight: Font.Bold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 3

                    Text {
                        Layout.fillWidth: true
                        text: root.dndEnabled ? "Не беспокоить включён" : "Не беспокоить выключен"
                        color: Config.text
                        font.family: Config.font
                        font.pixelSize: Config.uiFontSize(root.compactMode ? 12 : 14)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: !root.compactMode
                        text: root.dndEnabled ? "Всплывающие уведомления фильтруются" : "Обычный показ уведомлений"
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(10)
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            ColumnLayout {
                visible: !root.notificationIntegrationEnabled && root.presentationMode === "volume"
                anchors.fill: parent
                anchors.leftMargin: root.compactMode ? 9 : 15
                anchors.rightMargin: root.compactMode ? 9 : 15
                anchors.topMargin: root.volumeOutputChanged ? (root.compactMode ? 4 : 5) : 0
                anchors.bottomMargin: root.volumeOutputChanged ? (root.compactMode ? 4 : 5) : 0
                spacing: root.volumeOutputChanged ? 2 : 0

                Text {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.compactMode ? 11 : 13
                    visible: root.volumeOutputChanged
                    text: root.volumeOutputPresentationName
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.uiFontSize(root.compactMode ? 9 : 10)
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: root.compactMode ? 8 : 12

                    Text {
                        Layout.preferredWidth: root.compactMode ? 22 : 27
                        Layout.fillHeight: true
                        text: root.volumeIconMuted ? Config.volumeMutedIcon : Config.volumeIcon
                        color: root.volumeIconColor
                        font.pixelSize: root.volumeOsdIconPixelSize
                        opacity: root.volumeIconEnabled ? 1 : 0
                        transform: Translate { x: root.volumeIconX; y: root.volumeIconY }
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Primitives.ProgressTrack {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.compactMode ? 5 : 8
                        value: root.muted ? 0 : root.volume
                        valueAnimationDuration: 110
                        valueAnimationProfile: Config.animationVolumeOsdMorphProfile
                        fillColor: Config.volumeFill
                        trackColor: Config.volumeTrack
                        radius: Config.volumeTrackRadius
                    }

                    Text {
                        Layout.preferredWidth: root.muted ? (root.compactMode ? 52 : 62) : (root.compactMode ? 34 : 40)
                        Layout.fillHeight: true
                        text: root.muted ? "Без звука" : String(Math.round(root.volume)) + "%"
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.uiFontSize(root.compactMode ? 10 : 12)
                        horizontalAlignment: Text.AlignRight
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            // Optional remaining-time indicator shared by Volume, Media and DND.
            // It follows the same wall-clock countdown as the OSD hide timer.
            Item {
                id: osdTimeoutIndicatorTrack
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: root.notificationIntegrationEnabled ? root.notificationCardPadding : 12
                anchors.rightMargin: root.notificationIntegrationEnabled ? root.notificationCardPadding : 12
                anchors.bottomMargin: root.notificationIntegrationEnabled ? Math.max(2, Math.round(3 * root.notificationUiScale)) : 4
                height: root.notificationIntegrationEnabled ? Math.max(1, Math.round(3 * root.notificationUiScale)) : 3
                visible: root.timeoutIndicatorEnabled
                    && root.timeoutIndicatorStyle === "bar"
                    && root.osdVisible
                z: 100

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: Config.baseColor
                    opacity: 0.35
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * root.timeoutRemainingFraction
                    radius: height / 2
                    color: root.timeoutIndicatorResolvedColor
                }
            }

            Canvas {
                id: osdTimeoutFrameIndicator
                anchors.fill: parent
                z: 101
                visible: root.timeoutIndicatorEnabled
                    && root.timeoutIndicatorStyle === "border"
                    && root.osdVisible
                property real countdownProgress: root.timeoutRemainingFraction
                property string progressDirection: root.timeoutIndicatorDirection
                property color progressColor: root.timeoutIndicatorResolvedColor
                property color trackColor: Config.baseColor
                onCountdownProgressChanged: requestPaint()
                onProgressDirectionChanged: requestPaint()
                onProgressColorChanged: requestPaint()
                onTrackColorChanged: requestPaint()
                onVisibleChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.clearRect(0, 0, width, height)
                    var strokeWidth = root.notificationIntegrationEnabled
                        ? Math.max(1, 2 * root.notificationUiScale) : 2
                    ctx.lineWidth = strokeWidth
                    ctx.lineCap = "round"
                    ctx.lineJoin = "round"
                    var radius = Math.max(0, Number(parent.radius) - strokeWidth)
                    var trackPoints = NotificationTimeout.roundedPerimeterPoints(width, height, radius, 1, strokeWidth, progressDirection)
                    if (trackPoints.length > 1) {
                        ctx.beginPath()
                        ctx.moveTo(trackPoints[0].x, trackPoints[0].y)
                        for (var i = 1; i < trackPoints.length; ++i)
                            ctx.lineTo(trackPoints[i].x, trackPoints[i].y)
                        ctx.strokeStyle = String(trackColor)
                        ctx.globalAlpha = 0.28
                        ctx.stroke()
                    }
                    var activePoints = NotificationTimeout.roundedPerimeterPoints(width, height, radius, countdownProgress, strokeWidth, progressDirection)
                    if (activePoints.length > 1) {
                        ctx.beginPath()
                        ctx.moveTo(activePoints[0].x, activePoints[0].y)
                        for (var j = 1; j < activePoints.length; ++j)
                            ctx.lineTo(activePoints[j].x, activePoints[j].y)
                        ctx.strokeStyle = String(progressColor)
                        ctx.globalAlpha = 1
                        ctx.stroke()
                    }
                }
            }
        }
    }

}
