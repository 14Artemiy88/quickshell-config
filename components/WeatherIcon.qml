import QtQuick
import QtQuick.Effects
import Quickshell
import ".."
import "../js/dashboard/DashboardCards.js" as DashboardCards

Item {
    id: root

    property string iconCode: ""
    property string weatherDescription: ""
    property color tintColor: String(Config.weatherIconColor || "").trim() !== "" ? Config.weatherIconColor : Config.accent

    readonly property string normalizedIconCode: DashboardCards.normalizeWeatherIconCode(root.iconCode)
    readonly property string iconSource: DashboardCards.weatherIconSvgSource(
        root.normalizedIconCode, Quickshell.shellDir, root.weatherDescription)
    readonly property bool hasIcon: root.iconSource !== ""

    visible: root.hasIcon
    clip: false

    Image {
        id: iconMask
        anchors.fill: parent
        source: root.iconSource
        sourceSize.width: Math.max(48, Math.round(root.width * 2))
        sourceSize.height: Math.max(48, Math.round(root.height * 2))
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: true
        smooth: true
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: iconMask
        colorization: 1.0
        colorizationColor: root.tintColor
        autoPaddingEnabled: false
        visible: root.hasIcon && iconMask.status === Image.Ready
    }
}
