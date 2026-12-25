import QtQuick
import QtQuick.Controls
import "../../.."

// Click-pinned help popup shared by compact settings info markers.
Popup {
    id: root

    property string text: ""
    property real fontSize: 9
    property real maximumTextWidth: Config.settingsUiSize(340)
    property real minimumTextWidth: Config.settingsUiSize(180)
    property real edgeMargin: Config.settingsUiSize(8)

    padding: 0
    leftPadding: Config.settingsUiSize(10)
    rightPadding: Config.settingsUiSize(10)
    topPadding: Config.settingsUiSize(8)
    bottomPadding: Config.settingsUiSize(8)
    width: Math.min(root.maximumTextWidth + root.leftPadding + root.rightPadding,
        Math.max(root.minimumTextWidth + root.leftPadding + root.rightPadding,
            textMetrics.advanceWidth + root.leftPadding + root.rightPadding))
    height: contentLabel.implicitHeight + root.topPadding + root.bottomPadding
    modal: false
    focus: false
    z: 10000
    closePolicy: Popup.CloseOnEscape

    function openFor(anchorItem, hostItem) {
        if (!anchorItem || !hostItem)
            return
        root.parent = hostItem
        var availableWidth = Math.max(1, hostItem.width - root.edgeMargin * 2)
        root.width = Math.min(availableWidth,
            Math.min(root.maximumTextWidth + root.leftPadding + root.rightPadding,
                Math.max(root.minimumTextWidth + root.leftPadding + root.rightPadding,
                    textMetrics.advanceWidth + root.leftPadding + root.rightPadding)))
        Qt.callLater(function() {
            if (!anchorItem || !hostItem)
                return
            var point = anchorItem.mapToItem(hostItem, anchorItem.width / 2, 0)
            var desiredX = Math.max(root.edgeMargin,
                Math.min(point.x - root.width / 2, hostItem.width - root.width - root.edgeMargin))
            var belowY = point.y + anchorItem.height + root.edgeMargin
            var desiredY = belowY + root.height <= hostItem.height - root.edgeMargin
                ? belowY : Math.max(root.edgeMargin, point.y - root.height - root.edgeMargin)
            root.x = desiredX
            root.y = desiredY
            root.open()
        })
    }

    TextMetrics {
        id: textMetrics
        text: root.text
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(root.fontSize)
    }

    contentItem: Text {
        id: contentLabel
        width: Math.max(1, root.width - root.leftPadding - root.rightPadding)
        text: root.text
        color: Config.text
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(root.fontSize)
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
    }

    background: Rectangle {
        color: Config.settingsBackground
        border.color: Config.settingsBorder
        border.width: Math.max(1, Config.frameBorderWidth)
        radius: Config.scaledCornerRadius(6)
    }
}
