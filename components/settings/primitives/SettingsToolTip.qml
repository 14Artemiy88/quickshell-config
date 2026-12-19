import QtQuick
import QtQuick.Controls
import "../../.."

ToolTip {
    id: root

    // Shared visual contract for Settings tooltips. Callers keep ownership of
    // hover/focus state, text, target parent and delay.
    property real maximumTextWidth: Config.settingsUiSize(320)
    property color surfaceColor: Config.settingsBackground
    property color outlineColor: Config.settingsBorder

    readonly property real measuredTextWidth: Math.max(
        Config.settingsUiSize(56), Math.min(textMetrics.advanceWidth, maximumTextWidth))

    padding: 0
    leftPadding: Config.settingsUiSize(10)
    rightPadding: Config.settingsUiSize(10)
    topPadding: Config.settingsUiSize(7)
    bottomPadding: Config.settingsUiSize(7)
    delay: 450
    timeout: -1
    // Visibility is controlled by the owning hover/focus condition. The popup
    // must not consume Escape, keyboard navigation or pointer presses.
    focus: false
    modal: false
    closePolicy: Popup.NoAutoClose
    implicitWidth: measuredTextWidth + leftPadding + rightPadding
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding

    TextMetrics {
        id: textMetrics
        text: root.text
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(9)
    }

    contentItem: Text {
        text: root.text
        width: root.measuredTextWidth
        color: Config.text
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(9)
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
    }

    background: Rectangle {
        color: root.surfaceColor
        border.color: root.outlineColor
        border.width: Math.max(1, Config.frameBorderWidth)
        radius: Config.scaledCornerRadius(6)
    }
}
