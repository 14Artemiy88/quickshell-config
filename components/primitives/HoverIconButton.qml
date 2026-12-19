import QtQuick
import ".."
import "../.."
import "." as Primitives

Item {
    id: root

    property string iconText: ""
    property int iconSize: 16
    property int iconX: 0
    property int iconY: 0
    property color baseColor: Config.textMuted
    property string hoverMode: "none"
    property color hoverColor: Config.accent
    // Optional icon-only hover override; transparent keeps the shared default behavior.
    property color hoveredIconColor: "transparent"
    property string toolTipText: ""
    property string accessibleName: ""
    property string iconFontFamily: Config.font
    property bool interactionEnabled: true
    property int cursorShape: Qt.PointingHandCursor
    property real cornerRadius: 4

    signal clicked()

    implicitWidth: 22
    implicitHeight: 22
    readonly property bool hovered: surface.hovered

    enabled: root.interactionEnabled
    activeFocusOnTab: root.interactionEnabled && root.visible
    Accessible.role: Accessible.Button
    Accessible.name: root.accessibleName.trim() !== "" ? root.accessibleName : root.toolTipText

    Keys.priority: Keys.BeforeItem
    Keys.onPressed: function(event) {
        if (!root.interactionEnabled)
            return
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            event.accepted = true
            root.clicked()
        }
    }

    Primitives.HoverButtonSurface {
        id: surface
        anchors.fill: parent
        backgroundColor: root.hoverMode === "frame" ? Config.settingsBackground : Config.transparent
        borderColor: root.hoverMode === "frame" ? Config.baseColor : Config.transparent
        borderWidth: root.hoverMode === "frame" ? 1 : 0
        hoverBackgroundEnabled: root.hoverMode === "background"
        hoverBackgroundColor: root.hoverColor
        hoverBorderEnabled: root.hoverMode === "frame"
        hoverBorderColor: root.hoverColor
        hoverBorderWidth: 1
        cornerRadius: root.cornerRadius
        interactionEnabled: root.interactionEnabled
        keyboardFocused: root.activeFocus
        cursorShape: root.cursorShape
        toolTipText: root.toolTipText
        onClicked: root.clicked()

        Text {
            anchors.fill: parent
            text: root.iconText
            color: root.hovered && root.hoveredIconColor.a > 0.001 ? root.hoveredIconColor
                : (root.hovered && root.hoverMode === "text" ? root.hoverColor : root.baseColor)
            font.family: root.iconFontFamily
            font.pixelSize: Config.uiFontSize(root.iconSize)
            y: root.iconY
            transform: Translate { x: root.iconX }
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
