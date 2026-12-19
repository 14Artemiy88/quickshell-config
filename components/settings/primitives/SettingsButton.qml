import QtQuick
import QtQuick.Controls
import "../../.."

Item {
    id: root
    // Disabled actions are omitted from the interface rather than rendered as inert controls.
    visible: enabled

    property string text: ""
    property string iconText: ""
    property string iconFontFamily: "Symbols Nerd Font Mono"
    property bool emphasized: false
    property bool fillOnHover: false
    property bool borderOnHover: true
    property color accentColor: Config.accent
    property color outlineColor: Config.baseColor
    property color backgroundColor: "transparent"
    property color hoverBackgroundColor: root.accentColor
    property color textColor: Config.text
    property color hoverTextColor: Config.black
    property color disabledTextColor: Config.textMuted
    property color disabledBorderColor: Config.baseColor
    property real radius: Config.radius
    property real borderWidth: Math.max(1, Config.frameBorderWidth)
    // Allows compact icon-only controls to stay visually borderless, including
    // after receiving keyboard focus, without changing the global button style.
    property bool borderEnabled: true
    property real fontSize: 10
    property bool fontBold: false
    property alias hovered: mouse.containsMouse
    property alias mouseArea: mouse
    property int cursorShape: Qt.PointingHandCursor
    property string tooltip: ""
    property int tooltipDelay: 500

    activeFocusOnTab: root.enabled
    Accessible.role: Accessible.Button
    Accessible.name: root.text.length > 0 ? root.text : (root.tooltip.length > 0 ? root.tooltip : "Действие")
    Accessible.description: root.tooltip
    Accessible.onPressAction: root.clicked()

    signal clicked()

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.clicked()
            event.accepted = true
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Config.scaledCornerRadius(root.radius)
        color: !root.enabled
            ? root.backgroundColor
            : (root.fillOnHover && mouse.containsMouse
                ? root.hoverBackgroundColor
                : root.backgroundColor)
        border.color: !root.enabled
            ? root.disabledBorderColor
            : (root.activeFocus || root.emphasized || (root.borderOnHover && mouse.containsMouse)
                ? root.accentColor
                : root.outlineColor)
        border.width: !root.borderEnabled ? 0
            : (root.activeFocus
                ? Math.max(2, root.borderWidth)
                : (Config.buttonBordersEnabled ? root.borderWidth : 0))

        Text {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            visible: root.iconText.length === 0
            text: root.text
            color: !root.enabled
                ? root.disabledTextColor
                : (root.fillOnHover && mouse.containsMouse
                    ? root.hoverTextColor
                    : (root.emphasized ? root.accentColor : root.textColor))
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(root.fontSize)
            font.bold: root.fontBold || root.emphasized
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        Row {
            visible: root.iconText.length > 0
            anchors.centerIn: parent
            spacing: 5
            Text {
                text: root.iconText
                color: !root.enabled ? root.disabledTextColor
                    : (root.fillOnHover && mouse.containsMouse ? root.hoverTextColor
                       : (root.emphasized ? root.accentColor : root.textColor))
                font.family: root.iconFontFamily
                font.pixelSize: Config.settingsUiSize(root.fontSize + 1)
                verticalAlignment: Text.AlignVCenter
            }
            Text {
                text: root.text
                color: !root.enabled ? root.disabledTextColor
                    : (root.fillOnHover && mouse.containsMouse ? root.hoverTextColor
                       : (root.emphasized ? root.accentColor : root.textColor))
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(root.fontSize)
                font.bold: root.fontBold || root.emphasized
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: root.cursorShape
        onClicked: {
            root.forceActiveFocus(Qt.MouseFocusReason)
            root.clicked()
        }
    }

    SettingsToolTip {
        parent: root
        visible: root.tooltip.length > 0 && mouse.containsMouse
        text: root.tooltip
        delay: root.tooltipDelay
    }
}
