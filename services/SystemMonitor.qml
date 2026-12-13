import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Item {
    id: root
    readonly property bool enabled: Settings.loaded && !Settings.applying && (Settings.topAppsCpu || Settings.topAppsRam || Settings.networkStat || Settings.volumes || Settings.networks)

    // A completed collector may deliver its final stdout while the module is
    // being disabled. Generation checks keep that stale snapshot out of the UI.
    property int pollGeneration: 0
    property bool stopPending: false

    property var data: ({
        top_apps: { cpu: [], mem: [] },
        net_stat: { down: "0 B", up: "0 B", speed_down: "0 B/s", speed_up: "0 B/s", sample_ready: false, speed_ready: false },
        volumes: [],
        network: []
    })

    Process {
        id: proc
        property int requestGeneration: -1
        command: [
            "bash",
            Quickshell.shellDir + "/scripts/system_monitor",
            (Settings.topAppsCpu || Settings.topAppsRam) ? "1" : "0",
            Settings.networkStat ? "1" : "0",
            Settings.volumes ? "1" : "0",
            Settings.networks ? "1" : "0",
            Settings.topAppsCpu ? "1" : "0",
            Settings.topAppsRam ? "1" : "0",
            Config.topAppsShowSystemRemainder ? "1" : "0",
            Config.topAppsSystemRemainderLabel,
            Config.networkPersistTotalsAcrossReboots ? "1" : "0",
            String(Config.systemMonitorInterval)
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                if (proc.requestGeneration === root.pollGeneration && root.enabled) {
                    try { root.data = JSON.parse(this.text) } catch (e) { console.warn("system_monitor:", e) }
                }
                proc.running = false
                root.finishStoppedProcess()
            }
        }
    }

    Timer {
        interval: Config.systemMonitorInterval
        running: root.enabled
        triggeredOnStart: true
        repeat: true
        onTriggered: root.startProcess()
    }

    Connections {
        target: Settings
        function onTopAppsCpuChanged() { root.syncProcess() }
        function onTopAppsRamChanged() { root.syncProcess() }
        function onNetworkStatChanged() { root.syncProcess() }
        function onVolumesChanged() { root.syncProcess() }
        function onNetworksChanged() { root.syncProcess() }
        function onLoadedChanged() { root.syncProcess() }
        function onApplyingChanged() { root.syncProcess() }
    }

    Connections {
        target: Config
        function onTopAppsShowSystemRemainderChanged() { root.syncProcess() }
        function onTopAppsSystemRemainderLabelChanged() { root.syncProcess() }
        function onNetworkPersistTotalsAcrossRebootsChanged() { root.syncProcess() }
    }

    function startProcess() {
        if (!root.enabled || proc.running || root.stopPending)
            return
        root.pollGeneration += 1
        proc.requestGeneration = root.pollGeneration
        proc.running = true
    }

    function finishStoppedProcess() {
        if (!root.stopPending)
            return
        root.stopPending = false
        if (root.enabled) root.startProcess()
    }

    function syncProcess() {
        if (root.enabled) {
            root.startProcess()
        } else {
            root.pollGeneration += 1
            if (proc.running) {
                root.stopPending = true
                proc.running = false
            }
        }
    }
}
