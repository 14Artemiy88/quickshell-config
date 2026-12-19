import QtQuick
import "../js/mouse/MouseActions.js" as MouseActions
import "primitives" as Primitives
import ".."

Primitives.ModuleFrame {
    id: root
    moduleName: "time"
    width: 315
    height: 55
    property var clock
    readonly property real timePresentationScale: root.compactPresentation ? 0.86
        : root.widePresentation ? 1.04 : 1.0
    readonly property real datePresentationScale: root.compactPresentation ? 0.86 : 1.0
    // All placement is controlled by the individual text roles; the row has no
    // configurable outer padding or inter-column spacing.
    readonly property real availableContentWidth: Math.max(1, root.widthBudget)
    readonly property real effectiveCompactLayoutScale: {
        const required = configuredTimeMetrics.width + configuredDateMetrics.width
        return Math.max(0.25, Math.min(1, (root.availableContentWidth - 2) / Math.max(1, required)))
    }
    readonly property real effectiveDateLayoutScale: {
        const dateWidth = Math.max(1, configuredDateMetrics.width)
        const dateAvailable = root.availableContentWidth - Math.ceil(configuredTimeMetrics.width) - 2
        return Math.max(0.25, Math.min(1, dateAvailable / dateWidth))
    }
    readonly property real effectiveCompactScale: root.compactPresentation ? effectiveCompactLayoutScale : 1.0
    readonly property int effectiveTimeFontSize: Math.max(1, Math.round(
        Config.uiFontSize(Config.clockFontSize) * timePresentationScale * effectiveCompactScale))
    readonly property int effectiveDateFontSize: Math.max(1, Math.round(
        Config.uiFontSize(Config.clockDateFontSize) * datePresentationScale
            * (root.compactPresentation ? effectiveCompactScale : effectiveDateLayoutScale)))
    readonly property int effectiveWeekdayFontSize: Math.max(1, Math.round(
        Config.uiFontSize(Config.clockWeekdayFontSize) * datePresentationScale * effectiveCompactScale))
    readonly property int effectiveTimeWidth: Math.max(1, Math.ceil(
        configuredTimeMetrics.width * effectiveCompactScale) + 2)

    TextMetrics {
        id: configuredTimeMetrics
        font.family: Config.clockFont || Config.ledFont
        font.pixelSize: Math.max(1, Config.uiFontSize(Config.clockFontSize) * root.timePresentationScale)
        text: root.clock ? root.clock.time : "00:00:00"
    }

    TextMetrics {
        id: configuredDateMetrics
        font.family: Config.clockDateFont || Config.clockFont || Config.ledFont
        font.pixelSize: Math.max(1, Config.uiFontSize(Config.clockDateFontSize) * root.datePresentationScale)
        text: root.clock ? root.clock.dateText : "00.00.0000"
    }

    Row {
        anchors.fill: parent
        spacing: 0
        Primitives.StyledText {
                       styleId: "clockFont"
            id: timeText
            width: root.effectiveTimeWidth
            anchors.verticalCenter: parent.verticalCenter
            transform: Translate {
                x: Config.clockTimeOffsetX * root.timePresentationScale
                y: Config.clockTimeOffsetY * root.timePresentationScale
            }
            text: root.clock.time
            color: Config.clockTimeColor || Config.text
            font.family: Config.clockFont || Config.ledFont
            font.pixelSize: root.effectiveTimeFontSize
        }
        Column {
            width: Math.max(0, parent.width - timeText.width)
            Primitives.StyledText {
                       styleId: "clockDateFont"
                id: dateText
                width: parent.width
                horizontalAlignment: Text.AlignRight
                transform: Translate {
                    x: Config.clockDateOffsetX * root.datePresentationScale
                    y: Config.clockDateOffsetY * root.datePresentationScale
                }
                text: root.clock.dateText
                color: Config.clockDateColor || Config.text
                font.family: Config.clockDateFont || Config.clockFont || Config.ledFont
                font.pixelSize: root.effectiveDateFontSize
                elide: Text.ElideRight
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    onClicked: mouse => {
                        var button = mouse.button === Qt.LeftButton ? "left" : mouse.button === Qt.MiddleButton ? "middle" : "right"
                        var action = MouseActions.actionForButton(button, Config.clockMouseLeftAction, Config.clockMouseMiddleAction, Config.clockMouseRightAction)
                        if (action === "calendar") root.calendarRequested()
                        else if (action === "settings") root.settingsToggleRequested()
                    }
                }
            }
            Primitives.StyledText {
                       styleId: "clockWeekdayFont"
                width: parent.width
                horizontalAlignment: Text.AlignRight
                transform: Translate {
                    x: Config.clockWeekdayOffsetX * root.datePresentationScale
                    y: Config.clockWeekdayOffsetY * root.datePresentationScale
                }
                text: root.clock.weekday
                color: Config.clockWeekdayColor || Config.text
                font.family: Config.clockWeekdayFont || "Ubuntu"
                font.pixelSize: root.effectiveWeekdayFontSize
                elide: Text.ElideRight
            }
        }
    }

    signal calendarRequested()
    signal settingsToggleRequested()
}
