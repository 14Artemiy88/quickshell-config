import QtQuick
import "../js/mouse/MouseActions.js" as MouseActions
import "primitives" as Primitives
import "../js/player/PlayerImage.js" as PlayerImage
import ".."
import QtQuick.Controls
import Quickshell
import Quickshell.Io

Primitives.ModuleFrame {
    id: root
    moduleName: "player"
    signal mopidyToggleRequested()
    signal mediaTrackChanged(var snapshot)
    // Keep slowly-changing presentation data separate from the 1 Hz playback
    // clock. Replacing the whole object on every poll invalidates every binding
    // that reads root.player, even when only position/time-left changed.
    property var player: ({})
    property string playerPosition: ""
    property string playerDuration: ""
    property string playerTimeleft: ""
    readonly property var currentPlayerSnapshot: {
        var source = root.player && typeof root.player === "object" ? root.player : ({})
        // The Dashboard consumes the live playback clock only while its Media
        // card is visible. When the Dashboard is closed (or that card is
        // hidden), keep the stable presentation object instead of allocating
        // and publishing a fresh snapshot on every Player poll.
        if (!root.dashboardMediaActive)
            return source
        var snapshot = ({})
        for (var key in source)
            snapshot[key] = source[key]
        snapshot.position = root.playerPosition
        snapshot.duration = root.playerDuration
        snapshot.timeleft = root.playerTimeleft
        return snapshot
    }
    property bool mediaOsdSnapshotInitialized: false
    property string mediaOsdTrackSignature: ""

    function mediaOsdSignature(snapshot) {
        var data = snapshot && typeof snapshot === "object" ? snapshot : ({})
        var backend = String(data.player || "").trim().toLowerCase()
        if (!backend)
            return ""
        var title = backend === "deadbeef"
            ? String(data.third_line || data.first_line || "")
            : String(data.first_line || "")
        if (!title.trim())
            return ""
        var artist = (backend === "deadbeef" || backend === "mopidy")
            ? String(data.text || "") : String(data.second_line || "")
        var album = (backend === "deadbeef" || backend === "mopidy")
            ? String(data.second_line || "") : ""
        return [backend, title, artist, album].join("\u001f")
    }

    function playerPresentationMatches(previous, next) {
        var fields = ["first_line", "second_line", "third_line", "status", "image", "text", "player", "artist", "title_class"]
        var before = previous && typeof previous === "object" ? previous : ({})
        var after = next && typeof next === "object" ? next : ({})
        for (var i = 0; i < fields.length; ++i) {
            var key = fields[i]
            var left = before[key] === undefined || before[key] === null ? "" : String(before[key])
            var right = after[key] === undefined || after[key] === null ? "" : String(after[key])
            if (left !== right)
                return false
        }
        return true
    }

    function acceptPlayerSnapshot(snapshot) {
        var data = snapshot && typeof snapshot === "object" ? snapshot : ({})
        var previousSignature = root.mediaOsdTrackSignature
        var nextSignature = root.mediaOsdSignature(data)
        var wasInitialized = root.mediaOsdSnapshotInitialized

        // These values drive only the time label and progress control. Updating
        // them independently avoids invalidating metadata, cover-art and layout
        // bindings on every playback-position poll.
        root.playerPosition = data.position === undefined || data.position === null ? "" : String(data.position)
        root.playerDuration = data.duration === undefined || data.duration === null ? "" : String(data.duration)
        root.playerTimeleft = data.timeleft === undefined || data.timeleft === null ? "" : String(data.timeleft)

        // Replace the presentation object only when something actually shown
        // outside the progress/time controls changed (track, backend, artwork,
        // status, or visible metadata).
        if (!root.playerPresentationMatches(root.player, data))
            root.player = data

        root.mediaOsdSnapshotInitialized = true
        if (!nextSignature)
            return
        root.mediaOsdTrackSignature = nextSignature
        if (wasInitialized && nextSignature !== previousSignature)
            root.mediaTrackChanged(data)
    }
    property string imagePath: PlayerImage.isCoverEnabled(root.player.player, Config.playerPriority) ? (root.player.image || "") : ""

    // Preserve the configured 315 px regular composition. Compact surfaces
    // scale the visual metrics down to fit; wide surfaces use spare width for
    // slightly larger typography and controls without changing backend state
    // or the user's saved geometry values.
    readonly property real playerPresentationScale: root.compactPresentation
        ? Math.max(0.72, Math.min(1, Number(root.width) / 315))
        : root.widePresentation ? Math.min(1.16, Math.max(1, Number(root.width) / 420)) : 1

    function scaledPlayerSize(value, minimumValue) {
        var raw = Number(value)
        if (!isFinite(raw) || raw <= 0)
            return isFinite(raw) ? raw : 0
        var minimum = minimumValue === undefined ? 1 : Number(minimumValue)
        return Math.max(minimum, Math.round(raw * root.playerPresentationScale))
    }

    function scaledPlayerOffset(value) {
        var raw = Number(value)
        return isFinite(raw) ? Math.round(raw * root.playerPresentationScale) : 0
    }

    readonly property int effectivePlayerSilenceFontSize: root.scaledPlayerSize(Config.playerSilenceFontSize, 8)
    readonly property int effectivePlayerSilenceX: root.scaledPlayerOffset(Config.playerSilenceX)
    readonly property int effectivePlayerSilenceY: root.scaledPlayerOffset(Config.playerSilenceY)
    readonly property int effectivePlayerSilenceLongFontSize: root.scaledPlayerSize(Config.playerSilenceLongFontSize, 8)
    readonly property int effectivePlayerSilenceLineSpacing: Math.max(0, Math.round(root.scaledPlayerOffset(Config.playerSilenceLineSpacing) * Config.uiFontSize(12) / 12))
    readonly property real silenceTextLineHeight: 1 + root.effectivePlayerSilenceLineSpacing / Math.max(1, Config.uiFontSize(root.effectivePlayerSilenceLongFontSize))
    readonly property int effectivePlayerMetaFontSize: root.scaledPlayerSize(Config.playerMetaFontSize, 8)
    readonly property int effectivePlayerMetaX: root.scaledPlayerOffset(Config.playerMetaX)
    readonly property int effectivePlayerMetaY: root.scaledPlayerOffset(Config.playerMetaY)
    readonly property int effectivePlayerMetaSecondaryFontSize: root.scaledPlayerSize(Config.playerMetaSecondaryFontSize, 8)
    readonly property int effectivePlayerMetaLineSpacing: root.scaledPlayerSize(Config.playerMetaLineSpacing, 1)
    readonly property int effectivePlayerPlayingIconSize: root.scaledPlayerSize(Config.playerPlayingIconSize, 8)
    readonly property int effectivePlayerPausedIconSize: root.scaledPlayerSize(Config.playerPausedIconSize, 8)
    readonly property int effectivePlayerNextIconSize: root.scaledPlayerSize(Config.playerNextIconSize, 8)
    readonly property int effectivePlayerPlayingIconX: root.scaledPlayerOffset(Config.playerPlayingIconX)
    readonly property int effectivePlayerPausedIconX: root.scaledPlayerOffset(Config.playerPausedIconX)
    readonly property int effectivePlayerNextIconX: root.scaledPlayerOffset(Config.playerNextIconX)
    readonly property int effectivePlayerTimeFontSize: root.scaledPlayerSize(Config.playerTimeFontSize, 8)
    readonly property int effectivePlayerTimeX: root.scaledPlayerOffset(Config.playerTimeX)
    readonly property int effectivePlayerMetadataXPadding: root.scaledPlayerSize(Config.playerMetadataXPadding, 0)
    readonly property int effectivePlayerMetadataY: root.scaledPlayerOffset(Config.playerMetadataY)
    readonly property int effectivePlayerProgressY: root.scaledPlayerOffset(Config.playerProgressY)
    readonly property int effectivePlayerProgressTrackHeight: root.scaledPlayerSize(Config.playerProgressTrackHeight, 1)
    readonly property int effectivePlayerProgressTrackOffsetY: root.scaledPlayerOffset(Config.playerProgressTrackOffsetY)
    readonly property int effectivePlayerControlTopMargin: root.scaledPlayerOffset(Config.playerControlTopMargin)
    readonly property int effectivePlayerControlGap: root.scaledPlayerSize(Config.playerControlGap, 0)
    readonly property int effectivePlayerTimeY: root.scaledPlayerOffset(Config.playerTimeY)
    readonly property int effectivePlayerPlayingIconY: root.scaledPlayerOffset(Config.playerPlayingIconY)
    readonly property int effectivePlayerPausedIconY: root.scaledPlayerOffset(Config.playerPausedIconY)
    readonly property int effectivePlayerNextIconY: root.scaledPlayerOffset(Config.playerNextIconY)
    readonly property bool playerNextControlVisible: root.playerNextSupported && Config.playerNextIconEnabled
    readonly property int effectivePlayerSilenceWidth: {
        var configured = root.scaledPlayerSize(Config.playerSilenceWidth, 1)
        return root.compactPresentation ? Math.min(configured, Math.max(1, root.width - 12)) : configured
    }

    // The Dashboard can inspect every currently usable backend while it is
    // open and select one independently of the main Player widget's priority.
    property bool dashboardActive: false
    // The secondary all-backends poll exists only for the Dashboard media card.
    // Do not spawn it while the Dashboard is open with that card hidden.
    readonly property bool dashboardMediaActive: root.dashboardActive
        && Array.isArray(Config.dashboardVisibleCards)
        && Config.dashboardVisibleCards.indexOf("media") >= 0
    // An idle Player has no active backend snapshot. Avoid launching the full
    // backend-priority scan every configured tick while nothing is playing;
    // cap idle discovery at 2 seconds so newly started media is still noticed
    // promptly. Playing/paused sources retain the user's configured cadence.
    readonly property int effectivePlayerPollInterval: {
        var configured = Number(Config.playerUpdateInterval || 1000)
        if (!isFinite(configured) || configured < 1)
            configured = 1000
        var hasActiveBackend = root.player && String(root.player.player || "").trim().length > 0
        return hasActiveBackend ? configured : Math.max(configured, Math.min(2000, configured * 2))
    }
    property var dashboardPlayers: []
    property string dashboardSelectedBackend: ""
    property var dashboardSelectedSnapshot: null
    property int dashboardSelectedMissingPolls: 0
    // The primary snapshot and Dashboard source scan share the same backends.
    // Keep them mutually exclusive while retaining independent poll intervals.
    property bool playerPollPending: false
    property bool dashboardPollPending: false
    property bool dashboardPollFirstWhenContended: false
    // Reject snapshots produced by a poll that outlived its module activation.
    property int playerPollGeneration: 0
    property int dashboardPollGeneration: 0
    // A stopped Process is not reusable until its stdout stream has closed.
    // Keep the shared scheduler gated during that short cancellation window.
    property bool playerPollStopPending: false
    property bool dashboardPollStopPending: false
    property bool shuttingDown: false

    function finishPlayerPollStop() {
        if (!root.playerPollStopPending)
            return
        root.playerPollStopPending = false
        root.schedulePlayerPolls()
    }

    function finishDashboardPollStop() {
        if (!root.dashboardPollStopPending)
            return
        root.dashboardPollStopPending = false
        root.schedulePlayerPolls()
    }

    function schedulePlayerPolls() {
        if (root.shuttingDown)
            return false
        if (proc.running || dashboardPlayersProc.running
                || root.playerPollStopPending || root.dashboardPollStopPending)
            return false
        if (!Settings.loaded || !Settings.player) {
            root.playerPollPending = false
            root.dashboardPollPending = false
            return false
        }

        // Alternate when both requests accumulated while another poll was
        // running. This keeps the fast primary snapshot responsive without
        // starving the slower Dashboard source-discovery scan.
        if (root.playerPollPending && root.dashboardPollPending) {
            if (root.dashboardPollFirstWhenContended) {
                root.dashboardPollFirstWhenContended = false
                root.dashboardPollPending = false
                dashboardPlayersProc.requestGeneration = root.dashboardPollGeneration
                dashboardPlayersProc.running = true
            } else {
                root.dashboardPollFirstWhenContended = true
                root.playerPollPending = false
                proc.requestGeneration = root.playerPollGeneration
                proc.running = true
            }
            return true
        }

        if (root.playerPollPending) {
            root.playerPollPending = false
            root.dashboardPollFirstWhenContended = true
            proc.requestGeneration = root.playerPollGeneration
            proc.running = true
            return true
        }
        if (root.dashboardPollPending && root.dashboardMediaActive) {
            root.dashboardPollPending = false
            root.dashboardPollFirstWhenContended = false
            dashboardPlayersProc.requestGeneration = root.dashboardPollGeneration
            dashboardPlayersProc.running = true
            return true
        }
        root.dashboardPollPending = false
        return false
    }
    readonly property var dashboardPlayer: {
        var sources = Array.isArray(root.dashboardPlayers) ? root.dashboardPlayers : []
        var wanted = String(root.dashboardSelectedBackend || "").trim().toLowerCase()
        var current = String(root.player.player || "").trim().toLowerCase()
        for (var i = 0; i < sources.length; ++i) {
            var id = String(sources[i] && sources[i].player || "").trim().toLowerCase()
            if (wanted !== "" && id === wanted)
                return sources[i]
        }
        if (wanted === "") {
            for (var j = 0; j < sources.length; ++j) {
                var sourceId = String(sources[j] && sources[j].player || "").trim().toLowerCase()
                if (current !== "" && sourceId === current)
                    return sources[j]
            }
            if (sources.length > 0)
                return sources[0]
            return root.player
        }
        return root.player
    }
    readonly property int dashboardPlayerCount: Array.isArray(root.dashboardPlayers)
        ? root.dashboardPlayers.length : 0

    function setDashboardPlayers(value) {
        var incoming = Array.isArray(value) ? value : []
        var cleaned = []
        var seen = ({})
        for (var i = 0; i < incoming.length; ++i) {
            var item = incoming[i]
            var backend = String(item && item.player || "").trim().toLowerCase()
            if (!item || backend === "" || seen[backend])
                continue
            seen[backend] = true
            cleaned.push(item)
        }
        var selected = String(root.dashboardSelectedBackend || "").trim().toLowerCase()
        if (selected !== "" && seen[selected]) {
            for (var j = 0; j < cleaned.length; ++j) {
                if (String(cleaned[j].player || "").trim().toLowerCase() === selected) {
                    root.dashboardSelectedSnapshot = cleaned[j]
                    break
                }
            }
            root.dashboardSelectedMissingPolls = 0
        } else if (selected !== "" && root.dashboardSelectedSnapshot) {
            // A single backend probe can fail transiently (e.g. playerctl or
            // a CLI request races a track transition). Keep the last selected
            // payload for one scan so the selector and transport controls do
            // not disappear immediately after a successful switch.
            root.dashboardSelectedMissingPolls += 1
            if (root.dashboardSelectedMissingPolls <= 1) {
                cleaned.push(root.dashboardSelectedSnapshot)
                seen[selected] = true
            } else {
                root.dashboardSelectedBackend = ""
                root.dashboardSelectedSnapshot = null
                root.dashboardSelectedMissingPolls = 0
            }
        }
        root.dashboardPlayers = cleaned
    }

    function selectDashboardPlayer(backendValue) {
        var target = String(backendValue || "").trim().toLowerCase()
        if (target === "")
            return false
        for (var i = 0; i < root.dashboardPlayers.length; ++i) {
            if (String(root.dashboardPlayers[i].player || "").trim().toLowerCase() === target) {
                root.dashboardSelectedBackend = target
                root.dashboardSelectedSnapshot = root.dashboardPlayers[i]
                root.dashboardSelectedMissingPolls = 0
                return true
            }
        }
        return false
    }

    // Share the exact local-path/URL normalization used by Dashboard artwork.
    function imageSourceForPath(value) {
        return PlayerImage.imageSourceForPath(value, Quickshell.shellDir)
    }

    // Expose the same selected-backend play/pause action to Dashboard without
    // duplicating backend routing or bypassing this shared Player source.
    function togglePlayback() {
        return root.togglePlaybackForBackend(root.player.player)
    }

    function togglePlaybackForBackend(backendValue) {
        var backend = String(backendValue || "").trim().toLowerCase()
        if (backend === "")
            return false
        Quickshell.execDetached([
            Quickshell.shellDir + "/scripts/player_pausing",
            "pause",
            backend
        ])
        return true
    }

    function seekToPercentForBackend(backendValue, percent, durationValue) {
        var backend = String(backendValue || "").trim().toLowerCase()
        var target = Number(percent)
        var duration = Number(durationValue)
        if (backend === "" || !isFinite(target) || !isFinite(duration) || duration <= 0)
            return false
        target = Math.max(0, Math.min(100, target))
        // Retain the established optimistic seek path when the Dashboard is
        // controlling the same source as the main Player widget. Other active
        // sources are addressed explicitly and refreshed by the Dashboard scan.
        if (backend === String(root.player.player || "").trim().toLowerCase())
            return root.seekToPercent(target)
        Quickshell.execDetached([
            Quickshell.shellDir + "/scripts/player_pausing",
            "position",
            String(Math.round(target)),
            backend,
            String(duration)
        ])
        return true
    }

    Process {
        id: proc
        property int requestGeneration: -1
        command: {
            var args = [Quickshell.shellDir + "/scripts/player", "--priority"]
            var priority = Config.playerPriority || []
            for (var i = 0; i < priority.length; ++i) {
                var item = priority[i]
                if (!item || item.enabled === false)
                    continue
                var backendId = String(item.id || "")
                if (backendId !== "")
                    args.push(backendId)
            }
            return args
        }
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.shuttingDown) {
                    proc.running = false
                    return
                }
                if (proc.requestGeneration === root.playerPollGeneration && Settings.loaded && Settings.player) {
                    try { root.acceptPlayerSnapshot(JSON.parse(this.text)) } catch(e) {}
                }
                proc.running = false
                root.finishPlayerPollStop()
                root.schedulePlayerPolls()
            }
        }
    }
    Timer {
        interval: root.effectivePlayerPollInterval
        running: !root.shuttingDown && Settings.loaded && Settings.player
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.shuttingDown && Settings.loaded && Settings.player) {
                root.playerPollPending = true
                root.schedulePlayerPolls()
            }
        }
    }

    Process {
        id: dashboardPlayersProc
        property int requestGeneration: -1
        command: {
            var args = [Quickshell.shellDir + "/scripts/player", "--all", "--priority"]
            var priority = Config.playerPriority || []
            for (var i = 0; i < priority.length; ++i) {
                var item = priority[i]
                if (!item || item.enabled === false)
                    continue
                var backendId = String(item.id || "")
                if (backendId !== "")
                    args.push(backendId)
            }
            return args
        }
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.shuttingDown) {
                    dashboardPlayersProc.running = false
                    return
                }
                try {
                    if (dashboardPlayersProc.requestGeneration === root.dashboardPollGeneration
                            && root.dashboardMediaActive && Settings.loaded && Settings.player)
                        root.setDashboardPlayers(JSON.parse(this.text))
                } catch (e) {
                    // Retain the previous usable snapshot if a backend emits
                    // malformed output during a transient service transition.
                }
                dashboardPlayersProc.running = false
                root.finishDashboardPollStop()
                root.schedulePlayerPolls()
            }
        }
    }
    Timer {
        interval: Math.max(1600, Number(Config.playerUpdateInterval || 1000) * 2)
        running: !root.shuttingDown && Settings.loaded && Settings.player && root.dashboardMediaActive
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.shuttingDown && Settings.loaded && Settings.player && root.dashboardMediaActive) {
                root.dashboardPollPending = true
                root.schedulePlayerPolls()
            }
        }
    }
    onDashboardMediaActiveChanged: {
        if (root.shuttingDown)
            return
        if (!root.dashboardMediaActive) {
            root.dashboardPollGeneration += 1
            root.dashboardPollPending = false
            if (dashboardPlayersProc.running) {
                root.dashboardPollStopPending = true
                dashboardPlayersProc.running = false
            }
            root.dashboardPlayers = []
            root.dashboardSelectedBackend = ""
            root.dashboardSelectedSnapshot = null
            root.dashboardSelectedMissingPolls = 0
        } else if (Settings.loaded && Settings.player) {
            root.dashboardPollPending = true
            root.schedulePlayerPolls()
        }
    }

    Connections {
        target: Settings
        function onPlayerChanged() {
            if (root.shuttingDown)
                return
            if (!Settings.player) {
                root.playerPollGeneration += 1
                root.dashboardPollGeneration += 1
                root.playerPollPending = false
                root.dashboardPollPending = false
                if (proc.running) {
                    root.playerPollStopPending = true
                    proc.running = false
                }
                if (dashboardPlayersProc.running) {
                    root.dashboardPollStopPending = true
                    dashboardPlayersProc.running = false
                }
                root.mediaOsdSnapshotInitialized = false
                root.mediaOsdTrackSignature = ""
                root.dashboardPlayers = []
                root.dashboardSelectedBackend = ""
                root.dashboardSelectedSnapshot = null
                root.dashboardSelectedMissingPolls = 0
            } else if (Settings.loaded) {
                root.playerPollPending = true
                if (root.dashboardMediaActive)
                    root.dashboardPollPending = true
                root.schedulePlayerPolls()
            }
        }
        function onLoadedChanged() {
            if (root.shuttingDown)
                return
            if (!Settings.loaded) {
                root.playerPollGeneration += 1
                root.dashboardPollGeneration += 1
                root.playerPollPending = false
                root.dashboardPollPending = false
                if (proc.running) {
                    root.playerPollStopPending = true
                    proc.running = false
                }
                if (dashboardPlayersProc.running) {
                    root.dashboardPollStopPending = true
                    dashboardPlayersProc.running = false
                }
                return
            }
            if (Settings.player) {
                root.playerPollPending = true
                if (root.dashboardMediaActive)
                    root.dashboardPollPending = true
                root.schedulePlayerPolls()
            }
        }
    }

    Component.onDestruction: {
        root.shuttingDown = true
        root.playerPollGeneration += 1
        root.dashboardPollGeneration += 1
        root.playerPollPending = false
        root.dashboardPollPending = false
        root.playerPollStopPending = false
        root.dashboardPollStopPending = false
        if (proc.running)
            proc.running = false
        if (dashboardPlayersProc.running)
            dashboardPlayersProc.running = false
    }

    Image {
        id: coverImage
        anchors.fill: parent
        cache: true
        asynchronous: true
        source: root.imageSourceForPath(root.imagePath)
        fillMode: Image.PreserveAspectFit
        opacity: Config.playerCoverOpacity
    }

    Rectangle {
        anchors.fill: parent
        color: Config.playerOverlay
        opacity: Config.playerCoverOpacity
    }

    // Measure fallback labels at the smallest supported size. Short labels
    // keep their one-line HorizontalFit behavior; labels that still exceed the
    // configured width switch to a small, bounded multiline layout.
    TextMetrics {
        id: silenceMetrics
        font.family: Config.playerFont
        font.pixelSize: Config.uiFontSize(root.effectivePlayerSilenceLongFontSize)
        text: silenceText.text
    }

    // Give the player fallback/status label an independently configurable
    // outline. Render small offset copies behind the fill so the stroke width
    // is controllable (QtQuick Text.Outline does not expose a stroke width).
    readonly property var silenceOutlineOffsets: {
        var offsets = []
        var thickness = Math.max(0, Math.min(4, Math.round(Number(Config.playerSilenceOutlineWidth) || 0)))
        if (thickness <= 0)
            return offsets
        var radius = thickness * 0.5
        var sampleCount = 8
        for (var i = 0; i < sampleCount; ++i) {
            var angle = (Math.PI * 2 * i) / sampleCount
            offsets.push({ x: Math.cos(angle) * radius, y: Math.sin(angle) * radius })
        }
        return offsets
    }

    Repeater {
        model: (Config.textStyleOutlineSettings || ({})).playerFont ? [] : root.silenceOutlineOffsets
        delegate: Text {
            z: 0
            x: silenceText.x + modelData.x
            y: silenceText.y + modelData.y
            width: silenceText.width
            height: silenceText.height
            text: silenceText.text
            color: Config.playerSilenceOutlineColor
            font.family: Config.playerFont
            font.pixelSize: Config.uiFontSize(silenceText.needsMultiline ? root.effectivePlayerSilenceLongFontSize : root.effectivePlayerSilenceFontSize)
            fontSizeMode: silenceText.needsMultiline ? Text.FixedSize : Text.HorizontalFit
            minimumPixelSize: root.effectivePlayerSilenceLongFontSize
            maximumLineCount: silenceText.needsMultiline ? 3 : 1
            lineHeight: silenceText.needsMultiline ? root.silenceTextLineHeight : 1
            lineHeightMode: Text.ProportionalHeight
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: silenceText.needsMultiline ? Text.Wrap : Text.NoWrap
            elide: Text.ElideRight
        }
    }

    // With no cover/track information, keep "silence" exactly in the
    // center of the player rather than inheriting the metadata layout.
    Primitives.StyledText {
                       styleId: "playerFont"
        id: silenceText
        property bool needsMultiline: text.length > 0 && silenceMetrics.advanceWidth > width
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenterOffset: root.effectivePlayerSilenceX
        anchors.verticalCenterOffset: root.effectivePlayerSilenceY
        width: root.effectivePlayerSilenceWidth
        maximumLineCount: needsMultiline ? 3 : 1
        lineHeight: needsMultiline ? root.silenceTextLineHeight : 1
        lineHeightMode: Text.ProportionalHeight
        // A stale/unreadable path used to suppress the fallback text even when
        // QtQuick could not load the cover. Use the actual Image status too.
        text: (!root.imagePath || root.imagePath.endsWith("/assets/1px.png") || root.imagePath.endsWith("/album_cover.png") || coverImage.status === Image.Error || coverImage.status === Image.Null)
              ? (root.player.player ? (root.player.text || Config.playerSilenceText) : Config.playerSilenceText) : ""
        color: String(Config.playerSilenceColor || "").trim().length > 0 ? Config.playerSilenceColor : Config.text
        font.family: Config.playerFont
        font.pixelSize: Config.uiFontSize(needsMultiline ? root.effectivePlayerSilenceLongFontSize : root.effectivePlayerSilenceFontSize)
        fontSizeMode: needsMultiline ? Text.FixedSize : Text.HorizontalFit
        minimumPixelSize: root.effectivePlayerSilenceLongFontSize
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        wrapMode: needsMultiline ? Text.Wrap : Text.NoWrap
        elide: Text.ElideRight
        style: Text.Normal
    }

    // Metadata grows upward from a fixed bottom edge. The progress value is the
    // desired content height divided by the maximum three-line height, so changes
    // between one, two and three lines share the same geometry animation.
    readonly property real playerMetadataSpacing: Math.max(0, root.effectivePlayerMetaLineSpacing - root.effectivePlayerMetaSecondaryFontSize)
    readonly property int playerMetadataLineCount: (root.player.first_line ? 1 : 0)
                                                   + (root.player.second_line ? 1 : 0)
                                                   + (root.player.third_line ? 1 : 0)
    readonly property real playerMetadataTargetHeight: (root.player.first_line ? Math.max(0, root.effectivePlayerMetaFontSize) : 0)
                                                      + ((root.player.second_line ? 1 : 0) + (root.player.third_line ? 1 : 0)) * Math.max(0, root.effectivePlayerMetaSecondaryFontSize)
                                                      + Math.max(0, playerMetadataLineCount - 1) * playerMetadataSpacing
    readonly property real playerMetadataMaxHeight: Math.max(0, root.effectivePlayerMetaFontSize)
                                                    + 2 * Math.max(0, root.effectivePlayerMetaSecondaryFontSize)
                                                    + 2 * playerMetadataSpacing
    // Text glyphs and configurable outline copies can paint a few pixels
    // below their nominal item height. Keep a small trailing clip buffer
    // so the last metadata row is not cut while preserving its original baseline.
    readonly property real playerMetadataClipSafety: 3
    property bool playerMetadataExpanding: true
    property real playerMetadataPreviousTargetHeight: playerMetadataTargetHeight
    onPlayerMetadataTargetHeightChanged: {
        playerMetadataExpanding = playerMetadataTargetHeight >= playerMetadataPreviousTargetHeight
        playerMetadataPreviousTargetHeight = playerMetadataTargetHeight
    }

    Primitives.MorphGeometry {
        id: playerMetadataMorph
        clip: true
        visible: root.playerMetadataTargetHeight > 0 || normalizedProgress > 0.001
        fromGeometry: Qt.rect(
            root.effectivePlayerMetadataXPadding + root.effectivePlayerMetaX,
            parent.height - root.effectivePlayerMetadataY + root.effectivePlayerMetaY,
            Math.max(0, parent.width - root.effectivePlayerMetadataXPadding * 2),
            0)
        toGeometry: Qt.rect(
            root.effectivePlayerMetadataXPadding + root.effectivePlayerMetaX,
            parent.height - root.effectivePlayerMetadataY + root.effectivePlayerMetaY - root.playerMetadataMaxHeight,
            Math.max(0, parent.width - root.effectivePlayerMetadataXPadding * 2),
            root.playerMetadataMaxHeight + root.playerMetadataClipSafety)
        progress: root.playerMetadataMaxHeight > 0 ? root.playerMetadataTargetHeight / root.playerMetadataMaxHeight : 0
        animationDuration: Config.animationDurationForProfile(Config.animationPlayerMorphEnabled, Config.animationPlayerMorphProfile, Config.animationPlayerMorphDuration, "appearance")
        animationProfile: Config.animationPlayerMorphProfile
        animationPhase: root.playerMetadataExpanding ? "enter" : "exit"
        animationEasing: Config.animationEasingType(Config.animationPlayerMorphProfile, root.playerMetadataExpanding ? "enter" : "exit")

        Column {
            anchors.fill: parent
            spacing: root.playerMetadataSpacing

            Primitives.OutlinedText {
                styleId: "playerMetaFont"
                visible: !!root.player.first_line
                width: parent.width
                height: root.effectivePlayerMetaFontSize
                text: root.player.first_line || ""
                textColor: String(Config.playerMetaColor || "").trim().length > 0 ? Config.playerMetaColor : Config.text
                fontFamily: Config.playerMetaFont
                fontPixelSize: Config.uiFontSize(root.effectivePlayerMetaFontSize)
                fontBold: Config.playerBoldArtist || !!root.player.first_line
                elide: Text.ElideRight
                outlineEnabled: Config.playerTextOutlineEnabled
                outlineColor: Config.playerTextOutlineColor
                outlineWidth: Config.playerTextOutlineWidth
            }
            Primitives.OutlinedText {
                styleId: "playerMetaFont"
                visible: !!root.player.second_line
                width: parent.width
                height: root.effectivePlayerMetaSecondaryFontSize
                text: root.player.second_line || ""
                textColor: String(Config.playerMetaColor || "").trim().length > 0 ? Config.playerMetaColor : Config.text
                fontFamily: Config.playerMetaFont
                fontPixelSize: Config.uiFontSize(root.effectivePlayerMetaSecondaryFontSize)
                elide: Text.ElideRight
                outlineEnabled: Config.playerTextOutlineEnabled
                outlineColor: Config.playerTextOutlineColor
                outlineWidth: Config.playerTextOutlineWidth
            }
            Primitives.OutlinedText {
                styleId: "playerMetaFont"
                visible: !!root.player.third_line
                width: parent.width
                height: root.effectivePlayerMetaSecondaryFontSize
                text: root.player.third_line || ""
                textColor: String(Config.playerMetaColor || "").trim().length > 0 ? Config.playerMetaColor : Config.text
                fontFamily: Config.playerMetaFont
                fontPixelSize: Config.uiFontSize(root.effectivePlayerMetaSecondaryFontSize)
                elide: Text.ElideRight
                outlineEnabled: Config.playerTextOutlineEnabled
                outlineColor: Config.playerTextOutlineColor
                outlineWidth: Config.playerTextOutlineWidth
            }
        }
    }
    Text {
        id: pauseButton
        readonly property bool showingPlayingIcon: root.player.status === "\uF04C"
        readonly property bool showingPausedIcon: root.player.status === "\uF04B"
        x: root.effectivePlayerControlTopMargin + (showingPlayingIcon ? root.effectivePlayerPlayingIconX : (showingPausedIcon ? root.effectivePlayerPausedIconX : 0))
        y: root.effectivePlayerControlTopMargin + (showingPlayingIcon ? root.effectivePlayerPlayingIconY : root.effectivePlayerPausedIconY)
        width: (showingPlayingIcon ? root.effectivePlayerPlayingIconSize : root.effectivePlayerPausedIconSize) + 2
        height: width
        visible: showingPlayingIcon ? Config.playerPlayingIconEnabled
            : showingPausedIcon ? Config.playerPausedIconEnabled : true
        text: showingPlayingIcon ? Config.playerPlayingIcon : (showingPausedIcon ? Config.playerPausedIcon : (root.player.status || ""))
        color: showingPlayingIcon
            ? (String(Config.playerPlayingIconColor || "").trim().length > 0 ? Config.playerPlayingIconColor : Config.text)
            : showingPausedIcon
                ? (String(Config.playerPausedIconColor || "").trim().length > 0 ? Config.playerPausedIconColor : Config.text)
                : Config.text
        font.pixelSize: Config.uiFontSize(showingPlayingIcon ? root.effectivePlayerPlayingIconSize : root.effectivePlayerPausedIconSize)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    Primitives.OutlinedText {
        styleId: "playerTimeFont"
        x: 0; y: root.effectivePlayerControlTopMargin + root.effectivePlayerTimeY
        width: parent.width
        horizontalAlignment: Text.AlignRight
        text: root.playerTimeleft || ""
        textColor: String(Config.playerTimeColor || "").trim().length > 0 ? Config.playerTimeColor : Config.text
        transform: Translate { x: root.effectivePlayerTimeX }
        fontFamily: Config.playerTimeFont
        fontPixelSize: Config.uiFontSize(root.effectivePlayerTimeFontSize)
        outlineEnabled: Config.playerTextOutlineEnabled
        outlineColor: Config.playerTextOutlineColor
        outlineWidth: Config.playerTextOutlineWidth
    }

    MouseArea {
        id: playbackToggleMouse
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        // Keep this as the background click target: the Next button and progress
        // slider remain independent while plain metadata and cover areas are configurable.
        onClicked: function(mouse) {
            var button = mouse.button === Qt.LeftButton ? "left"
                : mouse.button === Qt.MiddleButton ? "middle" : "right"
            var action = MouseActions.actionForButton(button,
                Config.playerMouseLeftAction, Config.playerMouseMiddleAction, Config.playerMouseRightAction)
            if (action === "playback_toggle") root.togglePlayback()
            else if (action === "mopidy_toggle") root.mopidyToggleRequested()
            else mouse.accepted = false
        }
    }
    readonly property bool playerNextSupported: ["deadbeef", "mopidy", "spotify", "playerctl"].indexOf(String(root.player.player || "").toLowerCase()) !== -1
    property bool playerNextMorphInitialized: false
    property real playerNextMorphProgress: 0

    onPlayerNextControlVisibleChanged: {
        if (playerNextMorphInitialized)
            playerNextMorphProgress = playerNextControlVisible ? 1 : 0
    }

    Component.onCompleted: Qt.callLater(function() {
        root.playerNextMorphInitialized = true
        root.playerNextMorphProgress = root.playerNextControlVisible ? 1 : 0
    })

    Primitives.MorphGeometry {
        id: playerNextMorph
        fromGeometry: Qt.rect(
            root.effectivePlayerControlTopMargin + Math.max(root.effectivePlayerPlayingIconSize, root.effectivePlayerPausedIconSize) + root.effectivePlayerControlGap + root.effectivePlayerNextIconX + 1,
            root.effectivePlayerControlTopMargin + root.effectivePlayerNextIconY + 1,
            Math.max(0, root.effectivePlayerNextIconSize),
            Math.max(0, root.effectivePlayerNextIconSize))
        toGeometry: Qt.rect(
            root.effectivePlayerControlTopMargin + Math.max(root.effectivePlayerPlayingIconSize, root.effectivePlayerPausedIconSize) + root.effectivePlayerControlGap + root.effectivePlayerNextIconX,
            root.effectivePlayerControlTopMargin + root.effectivePlayerNextIconY,
            root.effectivePlayerNextIconSize + 2,
            root.effectivePlayerNextIconSize + 2)
        progress: root.playerNextMorphProgress
        visible: root.playerNextControlVisible || normalizedProgress > 0.001
        animationDuration: Config.animationDurationForProfile(Config.animationPlayerMorphEnabled, Config.animationPlayerMorphProfile, Config.animationPlayerMorphDuration, "appearance")
        animationProfile: Config.animationPlayerMorphProfile
        animationPhase: root.playerNextControlVisible ? "enter" : "exit"
        animationEasing: Config.animationEasingType(Config.animationPlayerMorphProfile, root.playerNextControlVisible ? "enter" : "exit")

        Primitives.HoverIconButton {
            anchors.fill: parent
            opacity: playerNextMorph.normalizedProgress
            scale: 0.96 + 0.04 * playerNextMorph.normalizedProgress
            transformOrigin: Item.Center
            iconText: Config.playerNextIcon
            accessibleName: "Следующий трек"
            iconSize: root.effectivePlayerNextIconSize
            baseColor: String(Config.playerNextIconColor || "").trim().length > 0 ? Config.playerNextIconColor : Config.text
            iconFontFamily: Config.font
            hoverMode: "none"
            cursorShape: Qt.PointingHandCursor
            interactionEnabled: root.playerNextControlVisible
            // Next is supported only by backends with an implemented next action.
            onClicked: Quickshell.execDetached([Quickshell.shellDir + "/scripts/player_pausing", "next", root.player.player || ""])
        }
    }
    property real pendingSeekPercent: -1
    property real pendingSeekDuration: -1
    property string pendingSeekPlayer: ""

    Timer {
        id: pendingSeekTimeout
        interval: 1000
        repeat: false
        onTriggered: root.clearPendingSeek()
    }

    function clearPendingSeek() {
        root.pendingSeekPercent = -1
        root.pendingSeekDuration = -1
        root.pendingSeekPlayer = ""
        pendingSeekTimeout.stop()
    }

    function validatePendingSeek() {
        var pending = Number(root.pendingSeekPercent)
        if (pending < 0)
            return

        var current = Number(root.playerPosition || 0)
        var duration = Number(root.playerDuration || 0)
        var player = root.player.player || ""
        if (player !== root.pendingSeekPlayer || duration !== root.pendingSeekDuration
                || Math.abs(current - pending) <= 0.5)
            root.clearPendingSeek()
    }

    Connections {
        target: root
        function onPlayerChanged() { root.validatePendingSeek() }
        function onPlayerPositionChanged() { root.validatePendingSeek() }
        function onPlayerDurationChanged() { root.validatePendingSeek() }
    }

    // Public seek entry point shared with Dashboard. Keep all optimistic
    // position state and backend routing inside the owning Player module.
    function seekToPercent(percent) {
        var duration = Number(root.playerDuration || 0)
        var backend = String(root.player.player || "").trim()
        var target = Number(percent)
        if (backend === "" || !isFinite(duration) || duration <= 0 || !isFinite(target))
            return false
        root.requestSeek(Math.max(0, Math.min(100, target)))
        return true
    }

    function requestSeek(percent) {
        var target = Math.max(0, Math.min(100, Number(percent)))
        root.pendingSeekPercent = target
        root.pendingSeekDuration = Number(root.playerDuration || 0)
        root.pendingSeekPlayer = root.player.player || ""
        pendingSeekTimeout.restart()
        // Do not assign to progress.value here: it has a declarative binding
        // to the live backend position. Assigning it imperatively destroys that
        // binding, leaving the bar stuck at the last seek target until QS restarts.
        // pendingSeekPercent already drives the optimistic value through the binding.

        Quickshell.execDetached([
            Quickshell.shellDir + "/scripts/player_pausing",
            "position",
            String(Math.round(target)),
            root.pendingSeekPlayer,
            String(root.pendingSeekDuration || "")
        ])
    }

    readonly property real playerProgressHeight: root.effectivePlayerProgressTrackHeight
    Primitives.MorphGeometry {
        id: playerProgressMorph
        // The outer slot remains fixed; only the live slider content scales and
        // fades with the shared transition progress, so the player layout never shifts.
        z: 1
        fromGeometry: Qt.rect(0, root.height - root.effectivePlayerProgressY - root.playerProgressHeight, root.width, root.playerProgressHeight)
        toGeometry: fromGeometry
        progress: Config.playerShowProgress ? 1 : 0
        visible: Config.playerShowProgress || normalizedProgress > 0.001
        enabled: Config.playerShowProgress
        animationDuration: Config.animationDurationForProfile(Config.animationPlayerMorphEnabled, Config.animationPlayerMorphProfile, Config.animationPlayerMorphDuration, "appearance")
        animationProfile: Config.animationPlayerMorphProfile
        animationPhase: Config.playerShowProgress ? "enter" : "exit"
        animationEasing: Config.animationEasingType(Config.animationPlayerMorphProfile, Config.playerShowProgress ? "enter" : "exit")

        Item {
            anchors.fill: parent
            opacity: playerProgressMorph.normalizedProgress
            scale: 0.96 + 0.04 * playerProgressMorph.normalizedProgress
            transformOrigin: Item.Center

            Slider {
                id: progress
                anchors.fill: parent
                from: 0; to: 100
                value: {
                    var current = Number(root.playerPosition || 0)
                    var duration = Number(root.playerDuration || 0)
                    var player = root.player.player || ""
                    var pending = Number(root.pendingSeekPercent)

                    if (
                        pending >= 0 &&
                        root.pendingSeekPlayer === player &&
                        root.pendingSeekDuration === duration
                    ) {
                        return pending
                    }

                    return current
                }
                background: Rectangle {
                    x: 0
                    y: root.effectivePlayerProgressTrackOffsetY
                    width: parent.width
                    height: root.effectivePlayerProgressTrackHeight
                    color: Config.playerProgressTrack
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(100, progress.value)) / 100
                        height: parent.height
                        color: Config.playerProgressFill
                    }
                }
                handle: Item { implicitWidth: 0; implicitHeight: 0 }
                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: function(eventPoint) {
                        var ratio = Math.max(0, Math.min(1, eventPoint.position.x / progress.width))
                        var target = progress.from + (progress.to - progress.from) * ratio
                        root.requestSeek(target)
                    }
                }
                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                }
                onMoved: root.requestSeek(value)
            }
        }
    }


}
