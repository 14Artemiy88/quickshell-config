import QtQuick
import "../.."

// A compact layout slot for Bar widgets. Its primary dimension follows one
// normalized progress value: width in horizontal mode, height in vertical mode.
// The content keeps its natural size and is clipped while the slot morphs.
Item {
    id: root

    property bool shown: true
    property real contentWidth: 0
    property real contentHeight: 22
    property int duration: Config.animationDuration(180, "appearance")
    property string animationProfile: "ease-out"
    property bool interactive: false
    property bool vertical: false
    property real progress: shown ? 1 : 0
    property bool hiddenNotified: false

    readonly property real normalizedProgress: Math.max(0, Math.min(1, Number(progress) || 0))
    readonly property Item inputRegion: clickArea

    signal clicked()
    signal hidden()

    default property alias contentData: contentHost.data

    implicitWidth: Math.max(0, Number(contentWidth) || 0) * (vertical ? 1 : normalizedProgress)
    implicitHeight: Math.max(0, Number(contentHeight) || 0) * (vertical ? normalizedProgress : 1)
    width: implicitWidth
    height: implicitHeight
    visible: shown || normalizedProgress > 0.001
    clip: true

    Item {
        id: contentHost
        width: Math.max(0, Number(root.contentWidth) || 0)
        height: Math.max(0, Number(root.contentHeight) || 0)
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        opacity: root.normalizedProgress
        scale: 0.94 + 0.06 * root.normalizedProgress
        transformOrigin: Item.Center
        enabled: root.shown
    }

    MouseArea {
        id: clickArea
        anchors.fill: parent
        visible: root.interactive && root.shown
        enabled: root.interactive && root.shown
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: root.interactive ? Qt.LeftButton : Qt.NoButton
        Accessible.name: "Open Gmail"
        onClicked: root.clicked()
    }

    function notifyHiddenAfterExit() {
        if (!root.shown && root.normalizedProgress <= 0.001 && !root.hiddenNotified) {
            root.hiddenNotified = true
            root.hidden()
        }
    }

    Behavior on progress {
        NumberAnimation {
            id: progressAnimation
            duration: root.duration
            easing.type: Config.animationEasingType(root.animationProfile, root.shown ? "enter" : "exit")
            easing.bezierCurve: Config.animationBezierCurve(root.animationProfile, root.shown ? "enter" : "exit")
            onStopped: root.notifyHiddenAfterExit()
        }
    }

    onShownChanged: {
        if (root.shown)
            root.hiddenNotified = false
    }

    onProgressChanged: {
        if (root.duration <= 0)
            root.notifyHiddenAfterExit()
    }
}
