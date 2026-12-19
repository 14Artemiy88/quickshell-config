import QtQuick
import "primitives" as Primitives
import ".."
import "../js/volumes/VolumeLayout.js" as VolumeLayout
import "../js/volumes/VolumePolling.js" as VolumePolling
import "../js/mouse/MouseActions.js" as MouseActions
import Quickshell
import Quickshell.Io

Primitives.ModuleFrame {
    id: root
    moduleName: "volumes"
    width: 275
    property var monitor
    property real mainBackendValue: 0
    property bool mainMuted: Boolean(root.monitor?.data?.current_muted ?? false)
    property bool mainBackendMuted: mainMuted
    property real mainDisplayedValue: Number(root.monitor?.data?.current_volume ?? 0)
    property real mainDragValue: mainDisplayedValue
    property bool mainDragging: false
    property bool mainHasPending: false
    property real mainPendingValue: mainDisplayedValue
    property double mainPendingUntil: 0
    // Keep the requested mute state visible until the backend confirms it.
    // Poll responses can race the async command and briefly report the old state.
    property bool mainMuteHasPending: false
    property bool mainPendingMuted: false
    property double mainMutePendingUntil: 0
    property bool mainMuteRefreshPending: false
    // Keep per-stream click targets outside delegates: SystemMonitor replaces
    // its JSON snapshot on every poll, which can recreate Repeater delegates.
    property var streamPendingValues: ({})
    // Right-click temporarily expands/collapses the per-application stream list.
    // The setting controls the initial state; the context toggle is runtime-only.
    property bool streamsExpanded: Config.volumeShowStreams
    readonly property int streamCount: streamRepeater.count
    readonly property int effectiveStreamCount: streamsExpanded ? streamCount : 0
    // Adapt only the rendered geometry; Config remains the saved user preference.
    readonly property real presentationScale: VolumeLayout.presentationScale(root.presentationMode)
    readonly property int effectiveHorizontalPadding: Math.max(0, Config.volumeHorizontalPadding)
    readonly property int effectiveVerticalPadding: VolumeLayout.verticalPadding(root.presentationMode, Config.volumeVerticalPadding)
    readonly property int effectiveMainTrackWidth: VolumeLayout.mainTrackWidth(
        root.presentationMode, root.width, root.effectiveHorizontalPadding,
        Config.volumeMainIconWidth, Config.volumeMainTrackWidth
    )
    readonly property int effectiveMainTrackHeight: VolumeLayout.trackHeight(root.presentationMode, Config.volumeMainTrackHeight)
    readonly property bool mainIconMuted: root.mainDragging
        ? (root.mainMuted || root.mainDragValue <= 0)
        : (root.mainMuted || root.mainDisplayedValue <= 0)
    readonly property bool mainIconEnabled: root.mainIconMuted ? Config.volumeMutedIconEnabled : Config.volumeIconEnabled
    readonly property int mainIconSize: root.mainIconMuted ? Config.volumeMutedIconSize : Config.volumeIconSize
    readonly property color mainIconColor: {
        var configured = String((root.mainIconMuted ? Config.volumeMutedIconColor : Config.volumeIconColor) || "").trim()
        return configured.length > 0 ? configured : Config.text
    }
    readonly property int mainIconX: root.mainIconMuted ? Config.volumeMutedIconX : Config.volumeIconX
    readonly property int mainIconY: root.mainIconMuted ? Config.volumeMutedIconY : Config.volumeIconY
    readonly property int effectiveStreamTrackHeight: VolumeLayout.trackHeight(root.presentationMode, Config.volumeStreamTrackHeight)
    readonly property int effectiveStreamRowHeight: VolumeLayout.streamRowHeight(
        root.presentationMode, Config.volumeStreamRowHeight, root.effectiveStreamTrackHeight
    )
    readonly property int effectiveStreamListSpacing: VolumeLayout.streamListSpacing(root.presentationMode)
    readonly property int effectiveStreamLabelSpacing: VolumeLayout.streamLabelSpacing(root.presentationMode, Config.volumeStreamSpacing)
    readonly property real effectiveStreamLabelFontSize: root.regularPresentation
        ? Config.uiFontSize(Config.volumeStreamLabelFontSize)
        : Math.max(9, Config.uiFontSize(Config.volumeStreamLabelFontSize) * root.presentationScale)
    readonly property int streamListContentHeight: Math.ceil(streamListContent.implicitHeight)
    readonly property int streamListGapHeight: streamsExpanded && streamCount > 0 ? root.effectiveStreamListSpacing : 0
    readonly property int mainContentHeight: 2 * root.effectiveVerticalPadding + Config.volumeMainRowHeight
    // Use the actual stream-list geometry so the window and clipped content
    // grow/shrink together without leaving unused space below a short list.
    readonly property int adaptiveHeight: VolumeLayout.adaptiveHeight(
        root.streamsExpanded, root.streamCount, root.mainContentHeight,
        root.streamListGapHeight, root.streamListContentHeight,
        Config.volumeMinHeight, Config.volumeMaxHeight
    )
    readonly property int streamListViewportTargetHeight: Math.min(
        streamListContentHeight,
        Math.max(0, adaptiveHeight - mainContentHeight - streamListGapHeight)
    )
    readonly property int streamAnimationDuration: Config.animationDurationForProfile(
        true, Config.animationVolumeMorphProfile, Config.volumeStreamsAnimationDuration, "appearance")
    readonly property int streamVisibilityDuration: Config.animationDuration(
        Config.volumeStreamsAnimationDuration, "appearance")
    readonly property string streamAnimationPhase: root.streamsExpanded ? "enter" : "exit"
    property real animatedAdaptiveHeight: adaptiveHeight
    Behavior on animatedAdaptiveHeight {
        NumberAnimation {
            duration: root.streamAnimationDuration
            easing.type: Config.animationEasingType(Config.animationVolumeMorphProfile, root.streamAnimationPhase)
            easing.bezierCurve: Config.animationBezierCurve(Config.animationVolumeMorphProfile, root.streamAnimationPhase)
        }
    }
    implicitHeight: animatedAdaptiveHeight

    function acceptBackendVolume(v, muted) {
        if (!isFinite(v)) return
        mainBackendValue = clampVolume(v)
        const hasMuteState = muted !== undefined && isFinite(Number(muted))
        if (hasMuteState)
            mainBackendMuted = Number(muted) !== 0
        if (mainDragging) return
        if (mainHasPending) {
            if (Math.abs(mainBackendValue - mainPendingValue) <= 0.5 || Date.now() >= mainPendingUntil)
                mainHasPending = false
            else
                return
        }
        mainDisplayedValue = mainBackendValue
        if (mainMuteHasPending) {
            if (hasMuteState && mainBackendMuted === mainPendingMuted) {
                mainMuteHasPending = false
            } else if (Date.now() < mainMutePendingUntil) {
                // Do not let an older poll undo the optimistic icon/track state.
                mainMuted = mainPendingMuted
                return
            } else {
                // Stop masking the backend if the requested state never arrived.
                mainMuteHasPending = false
            }
        }
        mainMuted = mainBackendMuted
    }

    function clampVolume(v) { return Math.max(0, Math.min(100, Number(v) || 0)) }
    function setMainFromX(x) {
        const next = clampVolume((x / mainTrack.width) * 100)
        mainDragValue = next
        return next
    }
    function expectMainMuteState(muted) {
        mainMuteHasPending = true
        mainPendingMuted = Boolean(muted)
        mainMutePendingUntil = Date.now() + 1800
        mainMuted = mainPendingMuted
    }

    function applyMainVolume(v, unmuteIfMuted = false) {
        const next = Math.round(clampVolume(v))
        const shouldUnmute = unmuteIfMuted && (mainMuted || mainBackendMuted)
        mainDragValue = next
        mainDisplayedValue = next
        mainPendingValue = next
        mainHasPending = true
        mainPendingUntil = Date.now() + 700
        if (shouldUnmute) {
            // Optimistically reveal the chosen level, while ignoring stale mute
            // state from a poll that races the set-volume + unmute command.
            expectMainMuteState(false)
            Quickshell.execDetached([Quickshell.shellDir + "/scripts/set_volume", "main", String(next), "unmute"])
            volumeMuteRefreshTimer.restart()
        } else {
            Quickshell.execDetached([Quickshell.shellDir + "/scripts/set_volume", "main", String(next)])
        }
    }
    function clearStreamPending(id) {
        const key = String(id)
        if (!Object.prototype.hasOwnProperty.call(streamPendingValues, key)) return
        const next = Object.assign({}, streamPendingValues)
        delete next[key]
        streamPendingValues = next
    }

    function reconcileStreamPending(id, backendValue) {
        const key = String(id)
        const pending = streamPendingValues[key]
        if (!pending) return
        if (Math.abs(Number(backendValue) - Number(pending.value)) <= 0.5 || Date.now() >= Number(pending.until))
            clearStreamPending(key)
    }

    function nextStreamPendingExpiryAt() {
        const current = root.streamPendingValues || ({})
        let next = 0
        for (const key in current) {
            if (!Object.prototype.hasOwnProperty.call(current, key)) continue
            const until = Number(current[key]?.until ?? 0)
            if (until > 0 && (next === 0 || until < next)) next = until
        }
        return next
    }

    function scheduleStreamPendingExpiry() {
        const next = root.nextStreamPendingExpiryAt()
        if (next <= 0) {
            streamPendingExpiryTimer.stop()
            return
        }
        streamPendingExpiryTimer.interval = Math.max(1, Math.ceil(next - Date.now()))
        streamPendingExpiryTimer.restart()
    }

    function expireStreamPendingValues() {
        const now = Date.now()
        const current = root.streamPendingValues || ({})
        const next = {}
        let changed = false
        for (const key in current) {
            if (!Object.prototype.hasOwnProperty.call(current, key)) continue
            if (Number(current[key]?.until ?? 0) > now)
                next[key] = current[key]
            else
                changed = true
        }
        if (changed) root.streamPendingValues = next
        else root.scheduleStreamPendingExpiry()
    }

    function applyStreamVolume(id, v) {
        const next = Math.round(clampVolume(v))
        const pending = Object.assign({}, streamPendingValues)
        pending[String(id)] = { value: next, until: Date.now() + 2000 }
        // Render the requested value immediately and keep it visible until a
        // monitor snapshot confirms it. This survives delegate recreation and
        // prevents stale polls from snapping the track back after a click.
        streamPendingValues = pending
        Quickshell.execDetached([Quickshell.shellDir + "/scripts/set_volume", "stream", String(next), String(id)])
    }

    Process {
        id: volumePoll
        command: ["bash", Quickshell.shellDir + "/scripts/get_volume"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const backendUpdate = VolumePolling.parseBackendVolumeOutput(this.text)
                if (backendUpdate !== null)
                    root.acceptBackendVolume(backendUpdate.volume, backendUpdate.muted)
                volumePoll.running = false
                if (root.mainMuteRefreshPending && Settings.volumes) {
                    root.mainMuteRefreshPending = false
                    volumeMuteRefreshTimer.restart()
                }
            }
        }
    }

    // Delay the confirmation poll until the explicit mute command has had a
    // chance to reach the audio server. If another poll is still in flight,
    // schedule one more after it completes rather than restarting it instantly.
    Timer {
        id: volumeMuteRefreshTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (!Settings.volumes) return
            if (volumePoll.running)
                root.mainMuteRefreshPending = true
            else
                volumePoll.running = true
        }
    }

    onStreamPendingValuesChanged: root.scheduleStreamPendingExpiry()

    // Pending stream targets expire at their own deadline. A one-shot timer
    // replaces the former 100 ms scan while preserving exact timeout behavior.
    Timer {
        id: streamPendingExpiryTimer
        interval: 1
        repeat: false
        onTriggered: root.expireStreamPendingValues()
    }

    Timer {
        interval: Config.volumeUpdateInterval
        running: Settings.loaded && Settings.volumes
        repeat: true
        triggeredOnStart: true
        onTriggered: if (Settings.volumes && !volumePoll.running) volumePoll.running = true
    }

    Connections {
        target: Config
        function onVolumeShowStreamsChanged() {
            root.streamsExpanded = Config.volumeShowStreams
        }
    }

    Connections {
        target: Settings
        function onVolumesChanged() {
            if (Settings.volumes && !volumePoll.running) volumePoll.running = true
            else if (!Settings.volumes && volumePoll.running) volumePoll.running = false
        }
        function onLoadedChanged() {
            if (Settings.loaded && Settings.volumes && !volumePoll.running) volumePoll.running = true
        }
    }

    // Keep configurable background clicks underneath the actual controls.
    // In particular, the main and per-stream volume tracks must receive the
    // left-button press/move/release sequence before this area can see it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: function(mouse) {
            var button = mouse.button === Qt.LeftButton ? "left"
                : mouse.button === Qt.MiddleButton ? "middle" : "right"
            var action = MouseActions.actionForButton(button,
                Config.volumeMouseLeftAction, Config.volumeMouseMiddleAction, Config.volumeMouseRightAction)
            if (action === "streams_toggle") root.streamsExpanded = !root.streamsExpanded
            else mouse.accepted = false
        }
    }

    Column {
        anchors.fill: parent
        anchors.leftMargin: root.effectiveHorizontalPadding
        anchors.rightMargin: root.effectiveHorizontalPadding
        anchors.topMargin: root.effectiveVerticalPadding
        anchors.bottomMargin: root.effectiveVerticalPadding
        spacing: 0

        Row {
            width: parent.width
            height: Config.volumeMainRowHeight

            Primitives.HoverButtonSurface {
                id: mainVolumeIcon
                width: Config.volumeMainIconWidth
                height: parent.height
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    const currentTarget = root.mainMuteHasPending ? root.mainPendingMuted : root.mainMuted
                    const nextMuted = !currentTarget
                    root.expectMainMuteState(nextMuted)
                    Quickshell.execDetached([Quickshell.shellDir + "/scripts/set_mute", nextMuted ? "1" : "0"])
                    volumeMuteRefreshTimer.restart()
                }

                Text {
                    anchors.fill: parent
                    visible: root.mainIconEnabled
                    text: root.mainIconMuted ? Config.volumeMutedIcon : Config.volumeIcon
                    color: root.mainIconColor
                    font.pixelSize: Config.uiFontSize(root.mainIconSize) * root.presentationScale
                    transform: Translate { x: root.mainIconX; y: root.mainIconY }
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Item {
                id: mainTrack
                width: root.effectiveMainTrackWidth
                height: 32
                property real shownValue: root.mainDragging ? root.mainDragValue : root.mainDisplayedValue

                Primitives.ProgressTrack {
                    id: mainProgressTrack
                    x: 0
                    y: (parent.height - root.effectiveMainTrackHeight) / 2 + Math.round(Config.volumeMainTrackOffsetY * root.presentationScale)
                    width: parent.width
                    height: root.effectiveMainTrackHeight
                    radius: Config.volumeTrackRadius
                    value: root.mainMuted && !root.mainDragging ? 0 : root.clampVolume(mainTrack.shownValue)
                    fillColor: Config.volumeFill
                    trackColor: Config.volumeTrack
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: mouse => {
                        root.mainDragging = true
                        root.setMainFromX(mouse.x)
                    }
                    onPositionChanged: mouse => {
                        if (pressed) root.setMainFromX(mouse.x)
                    }
                    onReleased: {
                        root.mainDragging = false
                        root.applyMainVolume(root.mainDragValue, true)
                    }
                    onWheel: wheel => {
                        const step = wheel.angleDelta.y > 0 ? 1 : -1
                        const next = root.clampVolume((root.mainDragging ? root.mainDragValue : root.mainDisplayedValue) + step)
                        root.mainDragging = false
                        root.applyMainVolume(next, true)
                    }
                }
            }
        }

        Item {
            id: streamListGap
            width: parent.width
            height: root.streamListGapHeight
            Behavior on height {
                NumberAnimation {
                    duration: root.streamAnimationDuration
                    easing.type: Config.animationEasingType(Config.animationVolumeMorphProfile, root.streamAnimationPhase)
                    easing.bezierCurve: Config.animationBezierCurve(Config.animationVolumeMorphProfile, root.streamAnimationPhase)
                }
            }
        }

        Item {
            id: streamListViewport
            width: parent.width
            height: root.streamsExpanded ? root.streamListViewportTargetHeight : 0
            clip: true
            enabled: root.streamsExpanded
            opacity: Config.animationVolumeStreamsVisibilityStyle === "fade" && !root.streamsExpanded ? 0 : 1

            Behavior on height {
                NumberAnimation {
                    duration: root.streamVisibilityDuration
                    easing.type: Config.animationEasingType(Config.animationVolumeStreamsVisibilityProfile, root.streamAnimationPhase)
                    easing.bezierCurve: Config.animationBezierCurve(Config.animationVolumeStreamsVisibilityProfile, root.streamAnimationPhase)
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Config.animationVolumeStreamsVisibilityStyle === "fade" ? root.streamVisibilityDuration : 0
                    easing.type: Config.animationEasingType(Config.animationVolumeStreamsVisibilityProfile, root.streamAnimationPhase)
                    easing.bezierCurve: Config.animationBezierCurve(Config.animationVolumeStreamsVisibilityProfile, root.streamAnimationPhase)
                }
            }

            Column {
                id: streamListContent
                width: parent.width
                // The stream-list gap follows the same density as the inter-row spacing.
                spacing: root.effectiveStreamListSpacing
                x: {
                    if (root.streamsExpanded) return 0
                    if (Config.animationVolumeStreamsVisibilityStyle === "slideLeft") return -width
                    if (Config.animationVolumeStreamsVisibilityStyle === "slideRight") return width
                    return 0
                }
                y: {
                    if (root.streamsExpanded) return 0
                    if (Config.animationVolumeStreamsVisibilityStyle === "slideUp") return -implicitHeight
                    if (Config.animationVolumeStreamsVisibilityStyle === "slideDown") return implicitHeight
                    return 0
                }
                Behavior on x {
                    NumberAnimation {
                        duration: Config.animationVolumeStreamsVisibilityStyle === "slideLeft" || Config.animationVolumeStreamsVisibilityStyle === "slideRight" ? root.streamVisibilityDuration : 0
                        easing.type: Config.animationEasingType(Config.animationVolumeStreamsVisibilityProfile, root.streamAnimationPhase)
                        easing.bezierCurve: Config.animationBezierCurve(Config.animationVolumeStreamsVisibilityProfile, root.streamAnimationPhase)
                    }
                }
                Behavior on y {
                    NumberAnimation {
                        duration: Config.animationVolumeStreamsVisibilityStyle === "slideUp" || Config.animationVolumeStreamsVisibilityStyle === "slideDown" ? root.streamVisibilityDuration : 0
                        easing.type: Config.animationEasingType(Config.animationVolumeStreamsVisibilityProfile, root.streamAnimationPhase)
                        easing.bezierCurve: Config.animationBezierCurve(Config.animationVolumeStreamsVisibilityProfile, root.streamAnimationPhase)
                    }
                }

                Repeater {
                    id: streamRepeater
                    model: root.monitor?.data?.volumes ?? []

                    delegate: Column {
                        id: streamColumn
                        width: streamListContent.width
                        spacing: root.effectiveStreamLabelSpacing
                        property real backendValue: Number(modelData.value ?? 0)
                        property var pendingVolume: root.streamPendingValues[String(modelData.num)] ?? null
                        property real dragValue: displayedValue
                        property bool dragging: false
                        property real displayedValue: {
                            if (dragging) return dragValue
                            if (pendingVolume && Date.now() < Number(pendingVolume.until))
                                return Number(pendingVolume.value)
                            return backendValue
                        }
                        onBackendValueChanged: root.reconcileStreamPending(modelData.num, backendValue)
                        Component.onCompleted: root.reconcileStreamPending(modelData.num, backendValue)

                        Primitives.StyledText {
                       styleId: "volumeStreamLabelFont"
                            text: modelData.name
                            color: String(Config.volumeStreamLabelColor || "").trim().length > 0 ? Config.volumeStreamLabelColor : Config.text
                            font.family: Config.resolveFontFamily(Config.volumeStreamLabelFont)
                            font.pixelSize: root.effectiveStreamLabelFontSize
                            transform: Translate { x: Config.volumeStreamLabelX; y: Config.volumeStreamLabelY }
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                            width: parent.width
                        }

                        Item {
                            id: streamTrack
                            width: parent.width
                            height: root.effectiveStreamRowHeight

                            Primitives.ProgressTrack {
                                x: 0
                                y: Math.max(0, (parent.height - root.effectiveStreamTrackHeight) / 2 + Math.round(Config.volumeStreamTrackOffsetY * root.presentationScale))
                                width: parent.width
                                height: root.effectiveStreamTrackHeight
                                radius: Config.volumeTrackRadius
                                value: root.clampVolume(streamColumn.displayedValue)
                                fillColor: Config.volumeFill
                                trackColor: Config.volumeTrack
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => {
                                    streamColumn.dragging = true
                                    streamColumn.dragValue = root.clampVolume((mouse.x / streamTrack.width) * 100)
                                }
                                onPositionChanged: mouse => {
                                    if (pressed) streamColumn.dragValue = root.clampVolume((mouse.x / streamTrack.width) * 100)
                                }
                                onReleased: {
                                    streamColumn.dragging = false
                                    root.applyStreamVolume(modelData.num, streamColumn.dragValue)
                                }
                                onWheel: wheel => {
                                    const current = streamColumn.displayedValue
                                    const next = root.clampVolume(current + (wheel.angleDelta.y > 0 ? 1 : -1))
                                    streamColumn.dragging = false
                                    streamColumn.dragValue = next
                                    root.applyStreamVolume(modelData.num, next)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

}
