pragma Singleton
import QtQuick
import Quickshell
import "../js/utils/ScreenTopology.js" as ScreenTopologyUtils

// This service owns Connections and Timer objects. Item provides the QML
// default data property needed to parent those non-visual children; QtObject
// does not have a default property and would fail during singleton creation.
Item {
    id: root

    // Layer-shell surfaces are unmapped during output transitions and remapped
    // only after Quickshell exposes a stable, usable screen set. This covers
    // both Qt suspend/resume notifications and screen remove/add cycles on
    // compositors that do not report application suspension.
    property bool surfacesReady: ScreenTopologyUtils.hasUsableScreens(Quickshell.screens)
    property int topologyGeneration: 0
    property int settledGeneration: 0
    property int readinessRetryCount: 0
    property string pendingReason: ""
    property string lastSettledSignature: ""
    property var lastSettledScreens: []
    property double lastRecoveryAt: 0
    property bool applicationWasSuspended: Qt.application.state === Qt.ApplicationSuspended

    readonly property int settleInterval: 450
    readonly property int readinessRetryInterval: 250
    readonly property int maximumReadinessRetries: 40
    readonly property int recoveryCooldown: 4000

    signal topologySettled(int generation, string reason)

    Component.onCompleted: {
        if (!root.surfacesReady && Quickshell.screens.length > 0)
            root.requestRecovery("startup-screen-settle")
    }

    function isCurrentScreen(screen) {
        return ScreenTopologyUtils.containsScreen(Quickshell.screens, screen)
    }

    function firstScreen() {
        return root.surfacesReady ? ScreenTopologyUtils.firstScreen(Quickshell.screens) : null
    }

    function resolveScreen(preferredName, fallbackName) {
        return root.surfacesReady
            ? ScreenTopologyUtils.resolveScreen(Quickshell.screens, preferredName, fallbackName)
            : null
    }

    function screenStorageName(screen) {
        return root.isCurrentScreen(screen) ? ScreenTopologyUtils.storageName(screen) : ""
    }

    function requestRecovery(reason) {
        root.topologyGeneration += 1
        root.pendingReason = String(reason || "screen-change")
        root.readinessRetryCount = 0
        // Do not keep removed QScreen objects alive while waiting for the
        // replacement topology to settle.
        root.lastSettledScreens = []
        root.surfacesReady = false
        settleTimer.stop()
        if (Qt.application.state !== Qt.ApplicationSuspended && Quickshell.screens.length > 0) {
            settleTimer.interval = root.settleInterval
            settleTimer.start()
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            var signature = ScreenTopologyUtils.topologySignature(Quickshell.screens)
            var withinCooldown = root.lastRecoveryAt > 0
                && Date.now() - root.lastRecoveryAt < root.recoveryCooldown
            // A remap can itself make some compositors briefly publish the
            // same output topology again. Ignore only that exact repeat during
            // the cooldown; empty, incomplete, or genuinely changed topologies
            // still enter the normal recovery path.
            if (root.surfacesReady && withinCooldown && signature !== ""
                    && signature === root.lastSettledSignature
                    && ScreenTopologyUtils.sameScreenObjects(Quickshell.screens, root.lastSettledScreens))
                return
            root.requestRecovery("screens-changed")
        }
    }

    Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state === Qt.ApplicationSuspended) {
                root.applicationWasSuspended = true
                root.requestRecovery("suspend")
                return
            }
            if (Qt.application.state === Qt.ApplicationActive && root.applicationWasSuspended) {
                root.applicationWasSuspended = false
                root.requestRecovery("resume")
            }
        }
    }

    Timer {
        id: settleTimer
        interval: root.settleInterval
        repeat: false
        onTriggered: {
            if (Qt.application.state === Qt.ApplicationSuspended)
                return
            if (!ScreenTopologyUtils.hasUsableScreens(Quickshell.screens)) {
                if (Quickshell.screens.length > 0
                        && root.readinessRetryCount < root.maximumReadinessRetries) {
                    root.readinessRetryCount += 1
                    interval = root.readinessRetryInterval
                    restart()
                }
                return
            }

            root.lastSettledSignature = ScreenTopologyUtils.topologySignature(Quickshell.screens)
            var settledScreens = []
            for (var i = 0; i < Quickshell.screens.length; ++i)
                settledScreens.push(Quickshell.screens[i])
            root.lastSettledScreens = settledScreens
            root.lastRecoveryAt = Date.now()
            root.surfacesReady = true
            root.settledGeneration = root.topologyGeneration
            root.topologySettled(root.settledGeneration, root.pendingReason)
            interval = root.settleInterval
        }
    }
}
