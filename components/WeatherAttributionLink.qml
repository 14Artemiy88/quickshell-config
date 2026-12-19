import QtQuick
import QtQuick.Controls
import ".."
import "./settings/primitives" as SettingsPrimitives

Item {
    id: root

    property bool available: false
    readonly property string creditLabel: "Weather data by Open-Meteo.com; adapted for quickshell-widgets; CC BY 4.0"
    // Keep a full 12px hit target, but render only a tiny, muted marker so
    // attribution does not compete with the weather values themselves.
    implicitWidth: available ? 12 : 0
    implicitHeight: available ? 12 : 0
    width: implicitWidth
    height: implicitHeight
    visible: available
    Accessible.role: Accessible.Link
    Accessible.name: root.creditLabel

    Text {
        anchors.centerIn: parent
        width: 9
        height: 9
        text: "ⓘ"
        color: Config.textMuted
        opacity: attributionMouse.containsMouse || attributionMouse.activeFocus ? 1.0 : 0.38
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.uiFontSize(8)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        Behavior on opacity {
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }
    }

    MouseArea {
        id: attributionMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onClicked: Qt.openUrlExternally("https://open-meteo.com/en/license")
        Accessible.role: Accessible.Link
        Accessible.name: root.creditLabel
        Accessible.description: "Атрибуция Open-Meteo и ссылка на лицензию CC BY 4.0"
        activeFocusOnTab: true
    }

    SettingsPrimitives.SettingsToolTip {
        parent: root
        visible: root.available && (attributionMouse.containsMouse || attributionMouse.activeFocus)
        delay: 450
        timeout: 6000
        text: "Погодные данные Open-Meteo.com · адаптировано для quickshell-widgets · CC BY 4.0. Нажмите, чтобы открыть лицензию."
    }
}
