import QtQuick
import ".."
import "primitives" as Primitives
import "../js/networks/NetworkStatIconLayout.js" as NetworkStatIconLayout

// Shared upload/download row. The presentation contract changes information
// density without altering the settings-backed regular layout.
Item {
    id: root

    property string speedText: ""
    property string totalText: ""
    property string rowFont: ""
    property string rowStyleId: ""
    property int rowFontSize: 13
    property int iconSize: 16
    property color rowTextColor: "white"
    property real textOffsetX: 0
    property real textOffsetY: 0
    property string presentationMode: "regular"

    readonly property bool compactPresentation: root.presentationMode === "compact"
    readonly property bool widePresentation: root.presentationMode === "wide"
    readonly property real presentationSizeFactor: root.compactPresentation ? 0.9
        : root.widePresentation ? 1.05 : 1
    readonly property int iconPixelSize: Math.round(Config.uiFontSize(root.iconSize) * root.presentationSizeFactor)
    readonly property int rowPixelSize: Math.round(Config.uiFontSize(root.rowFontSize) * root.presentationSizeFactor)
    readonly property int effectiveTextX: Math.round(root.textOffsetX * root.presentationSizeFactor)
    readonly property int effectiveTextY: Math.round(root.textOffsetY * root.presentationSizeFactor)
    readonly property string rowFontFamily: Config.resolveFontFamily(root.rowFont)
    readonly property int effectiveIconLeftPadding: root.compactPresentation
        ? Math.round(Config.networkIconLeftPadding * 0.75) : Config.networkIconLeftPadding
    readonly property int effectiveRightPadding: root.compactPresentation
        ? Math.round(Config.networkRightPadding * 0.75) : Config.networkRightPadding
    readonly property int effectiveNetworkSpacing: root.compactPresentation
        ? Math.max(1, Math.round(Config.networkSpacing * 0.75))
        : root.widePresentation ? Math.max(1, Math.round(Config.networkSpacing * 1.25))
        : Config.networkSpacing
    // The icon is rendered in NetworkStat's unclipped overlay; this row keeps
    // only the stable text/icon-column geometry inside the visibility morph.
    readonly property int iconColumnWidth: effectiveIconLeftPadding + iconPixelSize + 2

    width: parent ? parent.width : 313
    height: NetworkStatIconLayout.rowHeight(root.iconPixelSize, root.rowPixelSize,
                                             root.effectiveNetworkSpacing, root.effectiveTextY)

    // Both values are one semantic text field: live speed followed by the
    // accumulated total. Presentation density changes only scale, not content.
    Primitives.StyledText {
        id: combinedValueText
        styleId: root.rowStyleId
        anchors.left: parent.left
        anchors.leftMargin: root.iconColumnWidth
        anchors.right: parent.right
        anchors.rightMargin: root.effectiveRightPadding
        anchors.top: parent.top
        text: root.speedText + " / " + root.totalText
        color: root.rowTextColor
        transform: Translate { x: root.effectiveTextX; y: root.effectiveTextY }
        horizontalAlignment: Text.AlignRight
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideMiddle
        font.family: root.rowFontFamily
        font.pixelSize: root.rowPixelSize
    }

}
