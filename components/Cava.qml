import QtQuick
import "primitives" as Primitives
import ".."
import "../js/cava/GraphValuesModel.js" as CavaGraphValuesModel
import Quickshell
import Quickshell.Io

Primitives.ModuleFrame {
    id: root
    moduleName: "cava"
    width: 300
    height: 80
    // Keep the latest raw snapshot for signal detection, while graph delegates
    // consume one shared ListModel with per-row change notifications.
    property var values: []
    property bool soundActive: true
    readonly property bool graphShouldBeVisible: !Config.cavaHideWhenSilent || root.soundActive
    property real graphVisibilityProgress: graphShouldBeVisible ? 1 : 0
    // Coalesce config/profile changes into one restart after the old process exits.
    property bool cavaRestartPending: false
    property int cavaRestartGeneration: 0
    property bool cavaWaitingForExit: false

    Behavior on graphVisibilityProgress {
        NumberAnimation {
            duration: Config.animationDurationForProfile(true, Config.animationCavaMorphProfile, Config.animationCavaMorphDuration, "appearance")
            easing.type: Config.animationEasingType(Config.animationCavaMorphProfile, root.graphShouldBeVisible ? "enter" : "exit")
            easing.bezierCurve: Config.animationBezierCurve(Config.animationCavaMorphProfile, root.graphShouldBeVisible ? "enter" : "exit")
        }
    }

    signal playbackToggleRequested()
    signal mopidyToggleRequested()

    // Keep the last visible bars briefly through short gaps in the signal.
    Timer {
        id: silenceTimer
        interval: 450
        repeat: false
        onTriggered: {
            if (Config.cavaHideWhenSilent) root.soundActive = false
        }
    }

    ListModel { id: cavaValuesModel }

    Component.onCompleted: {
        root.syncGraphValues([])
        root.syncCavaProcess()
    }

    Process {
        id: cavaProc
        command: [Quickshell.shellDir + "/scripts/cava", String(Config.cavaBars), String(Config.cavaFramerate)]
        running: false
        stdout: SplitParser {
            onRead: line => {
                // Ignore buffered audio frames while settings are being applied
                // or after the module has been disabled.
                if (!Settings.loaded || Settings.applying || !Settings.cava)
                    return
                try {
                    var sample = JSON.parse(line.trim())
                    var update = root.syncGraphValues(sample)
                    root.values = sample
                    root.updateSignalState(sample, update.peak)
                } catch(e) {}
            }
        }
        onExited: {
            root.cavaWaitingForExit = false
            if (root.cavaRestartPending)
                root.scheduleCavaRestart()
            else if (Settings.loaded && !Settings.applying && Settings.cava)
                root.syncCavaProcess()
        }
    }

    // Update a stable model in place. ListModel emits dataChanged only for a
    // row whose value actually changed, so unchanged bars do not re-evaluate
    // their height/visibility bindings on every audio frame. Both mirrored
    // graph regions share this model rather than maintaining duplicate arrays.
    function syncGraphValues(samples) {
        return CavaGraphValuesModel.sync(cavaValuesModel, samples, Config.cavaBars)
    }

    function updateSignalState(samples, knownPeak) {
        if (!Config.cavaHideWhenSilent) {
            silenceTimer.stop()
            soundActive = true
            return
        }

        var peak = typeof knownPeak === "number" && isFinite(knownPeak) ? knownPeak : 0
        if (knownPeak === undefined && samples && samples.length) {
            for (var i = 0; i < samples.length; ++i) {
                var value = Number(samples[i])
                if (isFinite(value) && value > peak) peak = value
            }
        }

        // Ignore tiny noise-floor values; show bars only for a real signal.
        if (peak > 1.0) {
            silenceTimer.stop()
            soundActive = true
        } else if (soundActive && !silenceTimer.running) {
            silenceTimer.start()
        }
    }

    function scheduleCavaRestart() {
        if (!root.cavaRestartPending || Settings.applying)
            return
        if (!Settings.loaded || !Settings.cava) {
            root.cavaRestartPending = false
            return
        }
        if (cavaProc.running || root.cavaWaitingForExit)
            return

        var generation = ++root.cavaRestartGeneration
        Qt.callLater(function() {
            if (generation !== root.cavaRestartGeneration || !root.cavaRestartPending)
                return
            if (Settings.applying)
                return
            if (!Settings.loaded || !Settings.cava) {
                root.cavaRestartPending = false
                return
            }
            if (cavaProc.running || root.cavaWaitingForExit)
                return
            root.cavaRestartPending = false
            cavaProc.running = true
        })
    }

    function stopCavaProcess() {
        if (!cavaProc.running)
            return
        root.cavaWaitingForExit = true
        cavaProc.running = false
    }

    function syncCavaProcess() {
        if (!Settings.loaded || !Settings.cava) {
            root.cavaRestartPending = false
            root.cavaRestartGeneration++
            root.stopCavaProcess()
            return
        }
        if (Settings.applying) {
            root.cavaRestartPending = true
            root.cavaRestartGeneration++
            root.stopCavaProcess()
            return
        }
        if (root.cavaRestartPending || root.cavaWaitingForExit) {
            root.cavaRestartPending = true
            root.scheduleCavaRestart()
            return
        }
        if (!cavaProc.running)
            cavaProc.running = true
    }

    function restartCava() {
        root.values = []
        root.syncGraphValues([])
        if (!Settings.loaded || !Settings.cava) {
            root.cavaRestartPending = false
            root.cavaRestartGeneration++
            root.stopCavaProcess()
            return
        }
        root.cavaRestartPending = true
        root.cavaRestartGeneration++
        root.stopCavaProcess()
        if (!root.cavaWaitingForExit)
            root.scheduleCavaRestart()
    }

    Connections {
        target: Settings
        function onLoadedChanged() { root.syncCavaProcess() }
        function onCavaChanged() { root.syncCavaProcess() }
        function onApplyingChanged() {
            if (!Settings.applying)
                root.syncCavaProcess()
        }
    }

    Connections {
        target: Config
        function onCavaBarsChanged() { root.restartCava() }
        function onCavaFramerateChanged() { root.restartCava() }
        function onCavaHideWhenSilentChanged() { root.updateSignalState(root.values) }
    }

    Primitives.MorphGeometry {
        id: cavaGraphMorph
        fromGeometry: Qt.rect(0, 0, parent.width, parent.height)
        toGeometry: fromGeometry
        progress: root.graphVisibilityProgress
        visible: root.graphShouldBeVisible || normalizedProgress > 0.001

        Item {
            anchors.fill: parent
            opacity: cavaGraphMorph.normalizedProgress
            scale: 0.96 + 0.04 * cavaGraphMorph.normalizedProgress
            transformOrigin: Item.Center

            // Keep graph delegates alive through the complete exit transition,
            // then release them to preserve the silent-state allocation savings.
            Loader {
                anchors.fill: parent
                active: root.graphShouldBeVisible || cavaGraphMorph.normalizedProgress > 0.001
                sourceComponent: Config.cavaMode === "both" ? bothModeComponent
                    : Config.cavaMode === "top" ? topModeComponent
                    : Config.cavaMode === "bottom" ? bottomModeComponent
                    : bothModeComponent
            }
        }
    }

    Component {
        id: bothModeComponent

        // Mirrored mode: preserve the original CAVA layout.
        Item {
            anchors.fill: parent

            Item {
                width: parent.width
                height: parent.height / 2
                Primitives.SegmentBarGraph {
                    anchors.fill: parent
                    valuesModel: cavaValuesModel
                    barCount: Config.cavaBars
                    spacing: Config.cavaRowSpacing
                    barWidthRatio: Config.cavaBarWidthRatio
                    hideZeroBars: Config.cavaHideWhenSilent && Config.cavaHideZeroBars
                    barColor: Config.cavaBarColor !== "" ? Config.cavaBarColor : Config.baseColor
                    barBorderColor: Config.cavaBarOutlineColor
                    barBorderWidth: Config.cavaBarOutlineWidth
                    direction: "up"
                }
            }

            Item {
                y: parent.height / 2
                width: parent.width
                height: parent.height / 2
                Primitives.SegmentBarGraph {
                    anchors.fill: parent
                    valuesModel: cavaValuesModel
                    barCount: Config.cavaBars
                    spacing: Config.cavaRowSpacing
                    barWidthRatio: Config.cavaBarWidthRatio
                    hideZeroBars: Config.cavaHideWhenSilent && Config.cavaHideZeroBars
                    barColor: Config.cavaBarColor !== "" ? Config.cavaBarColor : Config.baseColor
                    barBorderColor: Config.cavaBarOutlineColor
                    barBorderWidth: Config.cavaBarOutlineWidth
                    direction: "down"
                }
            }
        }
    }

    Component {
        id: topModeComponent

        // Upper-only mode: bars use full widget height and grow upward.
        Primitives.SegmentBarGraph {
            anchors.fill: parent
            valuesModel: cavaValuesModel
            barCount: Config.cavaBars
            spacing: Config.cavaRowSpacing
            barWidthRatio: Config.cavaBarWidthRatio
            hideZeroBars: Config.cavaHideWhenSilent && Config.cavaHideZeroBars
            barColor: Config.cavaBarColor !== "" ? Config.cavaBarColor : Config.baseColor
            barBorderColor: Config.cavaBarOutlineColor
            barBorderWidth: Config.cavaBarOutlineWidth
            direction: "up"
        }
    }

    Component {
        id: bottomModeComponent

        // Lower-only mode: bars use full widget height and grow downward.
        Primitives.SegmentBarGraph {
            anchors.fill: parent
            valuesModel: cavaValuesModel
            barCount: Config.cavaBars
            spacing: Config.cavaRowSpacing
            barWidthRatio: Config.cavaBarWidthRatio
            hideZeroBars: Config.cavaHideWhenSilent && Config.cavaHideZeroBars
            barColor: Config.cavaBarColor !== "" ? Config.cavaBarColor : Config.baseColor
            barBorderColor: Config.cavaBarOutlineColor
            barBorderWidth: Config.cavaBarOutlineWidth
            direction: "down"
        }
    }

    // Match Player interaction: left-click toggles the active backend,
    // right-click toggles Mopidy when that behavior is enabled.
    MouseArea {
        id: cavaClickArea
        anchors.fill: parent
        z: 1000
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton)
                root.playbackToggleRequested()
            else if (mouse.button === Qt.RightButton)
                root.mopidyToggleRequested()
        }
    }

}
