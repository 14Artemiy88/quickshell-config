pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../js/bar/BarModel.js" as BarModel

Item {
    id: root

    property string keyboardState: "idle"
    property string keyboardCode: ""
    property string keyboardLayout: ""
    property string keyboardName: ""
    property string keyboardVariant: ""
    property string keyboardLayoutKey: ""
    property var keyboardLayouts: []

    property string updatesState: "idle"
    property string updatesProvider: ""
    property int updatesCount: 0
    property double updatesCheckedAt: 0

    property var gmail: ({ state: "not_configured", connected: false, unreadCount: null, stale: false })

    property bool keyboardSignalMonitorReady: false
    property int keyboardSignalMonitorRecoveryAttempt: 0
    property bool applicationWasSuspended: Qt.application.state === Qt.ApplicationSuspended

    function optionEnabled(name) {
        var options = Settings.barSettings && typeof Settings.barSettings === "object"
            ? Settings.barSettings : ({})
        return options[String(name || "")] !== false
    }

    function parseObject(raw) {
        var source = String(raw || "").trim()
        if (!source) return null
        try {
            var parsed = JSON.parse(source)
            return parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : null
        } catch (error) {
            return null
        }
    }

    function acceptKeyboard(raw) {
        var value = parseObject(raw)
        if (!value || value.state !== "available" || !String(value.layout || "").trim()) {
            keyboardState = value && value.state ? String(value.state) : "unavailable"
            keyboardCode = ""
            keyboardLayout = ""
            keyboardName = ""
            keyboardVariant = ""
            keyboardLayoutKey = ""
            // Keep the last successfully discovered layout catalog so the
            // settings editor does not lose its rows during a temporary D-Bus outage.
            return
        }
        keyboardState = "available"
        keyboardCode = String(value.code || "")
        keyboardLayout = String(value.layout || "")
        keyboardName = String(value.name || "")
        keyboardVariant = String(value.variant || "")
        keyboardLayoutKey = String(value.key || keyboardCode)
        if (Array.isArray(value.layouts)) keyboardLayouts = value.layouts
    }

    function acceptUpdates(raw) {
        var value = parseObject(raw)
        if (!value || typeof value.state !== "string") {
            updatesState = "error"
            updatesProvider = ""
            updatesCount = 0
            return
        }
        updatesState = value.state
        updatesProvider = String(value.provider || "")
        var count = Number(value.count)
        updatesCount = Number.isFinite(count) && count >= 0 ? Math.floor(count) : 0
        updatesCheckedAt = Number(value.checkedAt) || 0
    }

    function acceptGmail(raw) {
        var value = parseObject(raw)
        if (value) gmail = value
    }

    function refreshKeyboard() {
        if (!Settings.loaded || !Settings.bar || !root.optionEnabled("showKeyboardLayout") || keyboardProc.running) return
        keyboardProc.running = true
    }

    function refreshUpdates() {
        if (!Settings.loaded || !Settings.bar || !root.optionEnabled("showUpdates") || updatesProc.running) return
        updatesProc.running = true
    }

    function refreshGmail() {
        if (!Settings.loaded || !Settings.bar || !root.optionEnabled("showGmail")
                || gmailStatusProc.running || gmailPollProc.running) return
        gmailStatusProc.requestPolling = true
        gmailStatusProc.running = true
    }

    function refreshAll() {
        refreshKeyboard()
        refreshUpdates()
        refreshGmail()
    }

    function startKeyboardSignalMonitor() {
        if (!Settings.loaded || !Settings.bar || !root.optionEnabled("showKeyboardLayout")
                || keyboardSignalMonitor.running) return
        keyboardSignalMonitorRecoveryTimer.stop()
        keyboardSignalMonitor.running = true
    }

    function stopKeyboardSignalMonitor() {
        keyboardSignalMonitorRecoveryTimer.stop()
        keyboardSignalMonitorHealthyTimer.stop()
        keyboardSignalMonitorReady = false
        keyboardSignalMonitorRecoveryAttempt = 0
        if (keyboardSignalMonitor.running) keyboardSignalMonitor.running = false
    }

    function scheduleKeyboardSignalMonitorRecovery() {
        if (!Settings.loaded || !Settings.bar || !root.optionEnabled("showKeyboardLayout")
                || keyboardSignalMonitorRecoveryTimer.running) return
        var delays = [1000, 2000, 5000, 10000, 30000]
        keyboardSignalMonitorRecoveryAttempt = Math.min(
            keyboardSignalMonitorRecoveryAttempt + 1, delays.length)
        keyboardSignalMonitorRecoveryTimer.interval = delays[keyboardSignalMonitorRecoveryAttempt - 1]
        keyboardSignalMonitorRecoveryTimer.restart()
    }

    function consumeKeyboardSignalLine(line) {
        if (BarModel.isKeyboardLayoutSignalLine(line)) root.refreshKeyboard()
    }

    function refreshAfterResume() {
        if (!Settings.loaded || !Settings.bar) return
        var now = Math.floor(Date.now() / 1000)
        if (root.optionEnabled("showKeyboardLayout")) root.refreshKeyboard()
        if (root.optionEnabled("showUpdates") && root.updatesState !== "unsupported"
                && (root.updatesState === "idle" || root.updatesState === "error"
                    || BarModel.shouldRefreshAfterResume(root.updatesCheckedAt, now, 3600)))
            root.refreshUpdates()
        var gmailState = String(root.gmail.state || "")
        if (root.optionEnabled("showGmail") && gmailState !== "not_configured"
                && (gmailState !== "connected" || root.gmail.stale === true
                    || BarModel.shouldRefreshAfterResume(root.gmail.lastCheckedAt, now, 300)))
            root.refreshGmail()
        root.startKeyboardSignalMonitor()
    }

    Process {
        id: keyboardProc
        command: [Quickshell.shellDir + "/scripts/bar_keyboard_layout"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: root.acceptKeyboard(this.text)
        }
        onExited: function(exitCode) {
            if (exitCode !== 0 && root.keyboardState === "idle")
                root.keyboardState = "unavailable"
        }
    }

    Process {
        id: updatesProc
        command: [Quickshell.shellDir + "/scripts/bar_updates"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: root.acceptUpdates(this.text)
        }
        onExited: function(exitCode) {
            if (exitCode !== 0 && root.updatesState === "idle")
                root.updatesState = "error"
        }
    }

    Process {
        id: gmailStatusProc
        command: [Quickshell.shellDir + "/scripts/gmail", "status"]
        running: false
        property bool shouldPollAfterStatus: false
        property bool requestPolling: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.acceptGmail(this.text)
                var value = root.parseObject(this.text)
                gmailStatusProc.shouldPollAfterStatus = gmailStatusProc.requestPolling && !!value && value.state !== "not_configured"
            }
        }
        onExited: function(exitCode) {
            var shouldPoll = gmailStatusProc.shouldPollAfterStatus
            gmailStatusProc.shouldPollAfterStatus = false
            gmailStatusProc.requestPolling = false
            if (shouldPoll && Settings.loaded && Settings.bar) {
                gmailPollProc.hasPayload = false
                gmailPollProc.running = true
            }
        }
    }

    Process {
        id: gmailPollProc
        command: [Quickshell.shellDir + "/scripts/gmail", "poll"]
        running: false
        property bool hasPayload: false
        stdout: StdioCollector {
            onStreamFinished: {
                var value = root.parseObject(this.text)
                if (value) {
                    root.acceptGmail(this.text)
                    gmailPollProc.hasPayload = true
                }
            }
        }
        onExited: function(exitCode) {
            // A successful poll writes its fresh JSON snapshot to stdout. On
            // errors, the CLI only updates its cache; read status then so the
            // last-good count and its stale/error state remain available.
            if (!gmailPollProc.hasPayload && Settings.loaded && Settings.bar && !gmailStatusProc.running) {
                gmailStatusProc.requestPolling = false
                gmailStatusProc.running = true
            }
        }
    }

    Process {
        id: keyboardSignalMonitor
        command: ["dbus-monitor", "--session",
            "type='signal',path='/Layouts',interface='org.kde.KeyboardLayouts'"]
        running: false
        onStarted: {
            root.keyboardSignalMonitorReady = true
            keyboardSignalMonitorRecoveryTimer.stop()
            keyboardSignalMonitorHealthyTimer.restart()
        }
        onRunningChanged: {
            if (!running && Settings.loaded && Settings.bar) {
                keyboardSignalMonitorHealthyTimer.stop()
                root.keyboardSignalMonitorReady = false
                root.scheduleKeyboardSignalMonitorRecovery()
            }
        }
        onExited: {
            if (Settings.loaded && Settings.bar) {
                root.keyboardSignalMonitorReady = false
                root.scheduleKeyboardSignalMonitorRecovery()
            }
        }
        stdout: SplitParser {
            onRead: line => root.consumeKeyboardSignalLine(line)
        }
        // D-Bus monitor diagnostics are drained but never exposed in the Bar.
        stderr: StdioCollector {}
    }

    Timer {
        id: keyboardSignalMonitorRecoveryTimer
        interval: 1000
        repeat: false
        onTriggered: root.startKeyboardSignalMonitor()
    }

    Timer {
        id: keyboardSignalMonitorHealthyTimer
        interval: 60000
        repeat: false
        onTriggered: root.keyboardSignalMonitorRecoveryAttempt = 0
    }

    // Poll slowly only when the event stream is unavailable. In the normal KDE
    // session, keyboard changes arrive immediately through the D-Bus signal.
    Timer {
        interval: 15000
        repeat: true
        running: Settings.loaded && Settings.bar && root.optionEnabled("showKeyboardLayout") && !root.keyboardSignalMonitorReady
        onTriggered: root.refreshKeyboard()
    }

    // Package updates are checked against the local provider state, so a
    // two-minute cadence keeps post-install indicator changes responsive
    // without polling package managers excessively.
    Timer {
        interval: 120000
        repeat: true
        running: Settings.loaded && Settings.bar && root.optionEnabled("showUpdates")
        onTriggered: root.refreshUpdates()
    }

    Timer {
        interval: 300000
        repeat: true
        running: Settings.loaded && Settings.bar && root.optionEnabled("showGmail")
        onTriggered: root.refreshGmail()
    }

    Timer {
        id: resumeRefreshTimer
        interval: 1200
        repeat: false
        onTriggered: root.refreshAfterResume()
    }

    Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state === Qt.ApplicationSuspended) {
                root.applicationWasSuspended = true
                return
            }
            if (Qt.application.state === Qt.ApplicationActive && root.applicationWasSuspended) {
                root.applicationWasSuspended = false
                resumeRefreshTimer.restart()
            }
        }
    }

    Connections {
        target: Settings
        function onLoadedChanged() {
            if (Settings.loaded && Settings.bar) {
                root.refreshAll()
                root.startKeyboardSignalMonitor()
            } else {
                root.stopKeyboardSignalMonitor()
                resumeRefreshTimer.stop()
            }
        }
        function onBarChanged() {
            if (Settings.loaded && Settings.bar) {
                root.refreshAll()
                root.startKeyboardSignalMonitor()
            } else {
                root.stopKeyboardSignalMonitor()
                resumeRefreshTimer.stop()
            }
        }
        function onBarSettingsChanged() {
            if (!Settings.loaded || !Settings.bar) return
            if (root.optionEnabled("showKeyboardLayout")) {
                root.refreshKeyboard()
                root.startKeyboardSignalMonitor()
            } else {
                root.stopKeyboardSignalMonitor()
            }
            if (root.optionEnabled("showUpdates")) root.refreshUpdates()
            if (root.optionEnabled("showGmail")) root.refreshGmail()
        }
    }

    Component.onCompleted: {
        if (Settings.loaded && Settings.bar) {
            root.refreshAll()
            root.startKeyboardSignalMonitor()
        }
    }
}
