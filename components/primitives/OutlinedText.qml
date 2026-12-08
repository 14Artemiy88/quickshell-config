import QtQuick
import "../.."

// Text item with a configurable outline shared with StyledText.
// QtQuick Text.Outline provides a reliable base contour; offset glyph copies
// extend it for larger user-selected thicknesses while keeping fill text crisp.
Item {
    id: root

    property string text: ""
    property color textColor: "white"
    property string fontFamily: ""
    property real fontPixelSize: 12
    property bool fontBold: false
    property bool fontItalic: false
    property int horizontalAlignment: Text.AlignLeft
    property int verticalAlignment: Text.AlignVCenter
    property int elide: Text.ElideNone
    property int wrapMode: Text.NoWrap
    property int fontSizeMode: Text.FixedSize
    property real minimumPixelSize: 1
    property int maximumLineCount: 1
    property real lineHeight: 1.0
    property int lineHeightMode: Text.ProportionalHeight
    property string styleId: ""
    property bool outlineEnabled: false
    property color outlineColor: "black"
    property int outlineWidth: 1
    readonly property var sharedOutlineEntry: {
        var all = Config.textStyleOutlineSettings || ({})
        var entry = root.styleId.length > 0 ? all[root.styleId] : null
        return entry && typeof entry === "object" ? entry : null
    }
    readonly property bool effectiveOutlineEnabled: root.sharedOutlineEntry
        ? root.sharedOutlineEntry.enabled === true : root.outlineEnabled
    readonly property color effectiveOutlineColor: root.sharedOutlineEntry && root.sharedOutlineEntry.color !== undefined
        ? root.sharedOutlineEntry.color : root.outlineColor
    readonly property int effectiveOutlineWidth: root.sharedOutlineEntry && root.sharedOutlineEntry.width !== undefined
        ? Math.max(0, Math.min(4, Math.round(Number(root.sharedOutlineEntry.width) || 0)))
        : Math.max(0, Math.min(4, Math.round(Number(root.outlineWidth) || 0)))

    readonly property bool effectiveOutlineVisible: root.effectiveOutlineEnabled && root.effectiveOutlineWidth > 0
    readonly property var outlineOffsets: {
        var offsets = []
        var thickness = root.effectiveOutlineWidth
        if (!root.effectiveOutlineVisible || thickness <= 1)
            return offsets
        var sampleCount = 16
        var radius = thickness - 1
        for (var i = 0; i < sampleCount; ++i) {
            var angle = (Math.PI * 2 * i) / sampleCount
            offsets.push({ x: Math.cos(angle) * radius, y: Math.sin(angle) * radius })
        }
        return offsets
    }

    implicitWidth: fillText.implicitWidth
    implicitHeight: fillText.implicitHeight
    width: implicitWidth
    height: implicitHeight

    Text {
        z: 0
        anchors.fill: parent
        visible: root.effectiveOutlineVisible
        text: root.text
        color: root.effectiveOutlineColor
        style: Text.Outline
        styleColor: root.effectiveOutlineColor
        font.family: root.fontFamily
        font.pixelSize: root.fontPixelSize
        font.bold: root.fontBold
        font.italic: root.fontItalic
        horizontalAlignment: root.horizontalAlignment
        verticalAlignment: root.verticalAlignment
        elide: root.elide
        wrapMode: root.wrapMode
        fontSizeMode: root.fontSizeMode
        minimumPixelSize: root.minimumPixelSize
        maximumLineCount: root.maximumLineCount
        lineHeight: root.lineHeight
        lineHeightMode: root.lineHeightMode
    }

    Repeater {
        model: root.outlineOffsets
        delegate: Text {
            z: 0
            x: modelData.x
            y: modelData.y
            width: root.width
            height: root.height
            text: root.text
            color: root.effectiveOutlineColor
            font.family: root.fontFamily
            font.pixelSize: root.fontPixelSize
            font.bold: root.fontBold
            font.italic: root.fontItalic
            horizontalAlignment: root.horizontalAlignment
            verticalAlignment: root.verticalAlignment
            elide: root.elide
            wrapMode: root.wrapMode
            fontSizeMode: root.fontSizeMode
            minimumPixelSize: root.minimumPixelSize
            maximumLineCount: root.maximumLineCount
            lineHeight: root.lineHeight
            lineHeightMode: root.lineHeightMode
        }
    }

    Text {
        id: fillText
        z: 1
        anchors.fill: parent
        text: root.text
        color: root.textColor
        font.family: root.fontFamily
        font.pixelSize: root.fontPixelSize
        font.bold: root.fontBold
        font.italic: root.fontItalic
        horizontalAlignment: root.horizontalAlignment
        verticalAlignment: root.verticalAlignment
        elide: root.elide
        wrapMode: root.wrapMode
        fontSizeMode: root.fontSizeMode
        minimumPixelSize: root.minimumPixelSize
        maximumLineCount: root.maximumLineCount
        lineHeight: root.lineHeight
        lineHeightMode: root.lineHeightMode
    }
}
