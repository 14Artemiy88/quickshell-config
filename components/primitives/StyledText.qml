import QtQuick
import "../.."

// Text-compatible renderer for roles edited by SettingsTextStyleEditor.
// styleId is the existing Config font-family key, so every text consumer
// reads its own outline settings from the shared per-role map automatically.
Item {
    id: root

    property string styleId: ""
    property bool outlineOnly: false
    readonly property var outlineEntry: {
        // Read the Config property directly in this binding. The editor replaces
        // the map atomically, so every renderer observes the new role entry.
        var settings = Config.textStyleOutlineSettings
        var entry = settings && root.styleId.length > 0 ? settings[root.styleId] : null
        return entry && typeof entry === "object" ? entry : null
    }
    readonly property bool outlineEnabled: !!(root.outlineEntry && root.outlineEntry.enabled === true)
    readonly property color outlineColor: root.outlineEntry && root.outlineEntry.color !== undefined
        ? root.outlineEntry.color : "#000000"
    readonly property int outlineWidth: root.outlineEntry && root.outlineEntry.width !== undefined
        ? Math.max(0, Math.min(4, Math.round(Number(root.outlineEntry.width) || 0))) : 1
    readonly property bool outlineVisible: root.outlineEnabled && root.outlineWidth > 0
    // Qt's native Text.Outline supplies a real one-pixel contour. Additional
    // copies extend it for widths 2..4; using a sub-pixel radius alone made the
    // enabled outline almost imperceptible on compact labels such as Mopidy's
    // "Пусто" status.
    readonly property var outlineOffsets: {
        var offsets = []
        if (!root.outlineVisible || root.outlineWidth <= 1)
            return offsets
        var sampleCount = 16
        var radius = root.outlineWidth - 1
        for (var i = 0; i < sampleCount; ++i) {
            var angle = (Math.PI * 2 * i) / sampleCount
            offsets.push({ x: Math.cos(angle) * radius, y: Math.sin(angle) * radius })
        }
        return offsets
    }

    property alias text: fillText.text
    property alias font: fillText.font
    property color color: Config.text
    property alias horizontalAlignment: fillText.horizontalAlignment
    property alias verticalAlignment: fillText.verticalAlignment
    property alias elide: fillText.elide
    property alias wrapMode: fillText.wrapMode
    property alias fontSizeMode: fillText.fontSizeMode
    property alias minimumPixelSize: fillText.minimumPixelSize
    property alias maximumLineCount: fillText.maximumLineCount
    property alias lineHeight: fillText.lineHeight
    property alias lineHeightMode: fillText.lineHeightMode
    property alias textFormat: fillText.textFormat
    property alias style: fillText.style
    property alias styleColor: fillText.styleColor
    property alias renderType: fillText.renderType
    property alias smooth: fillText.smooth

    // Expose the actual rendered text width to geometry consumers. The outer
    // StyledText item can be wider than its glyphs when aligned inside a fixed
    // column; using only its x coordinate misplaces adjacent icons.
    readonly property real contentWidth: fillText.contentWidth
    implicitWidth: fillText.implicitWidth
    implicitHeight: fillText.implicitHeight
    width: implicitWidth
    height: implicitHeight

    Text {
        id: outlineBase
        z: 0
        anchors.fill: parent
        visible: root.outlineVisible
        text: fillText.text
        color: root.outlineColor
        style: Text.Outline
        styleColor: root.outlineColor
        font: fillText.font
        horizontalAlignment: fillText.horizontalAlignment
        verticalAlignment: fillText.verticalAlignment
        elide: fillText.elide
        wrapMode: fillText.wrapMode
        fontSizeMode: fillText.fontSizeMode
        minimumPixelSize: fillText.minimumPixelSize
        maximumLineCount: fillText.maximumLineCount
        lineHeight: fillText.lineHeight
        lineHeightMode: fillText.lineHeightMode
        textFormat: fillText.textFormat
        renderType: fillText.renderType
        smooth: fillText.smooth
    }

    Repeater {
        z: 0
        model: root.outlineOffsets
        delegate: Text {
            x: modelData.x
            y: modelData.y
            width: root.width
            height: root.height
            text: fillText.text
            color: root.outlineColor
            font: fillText.font
            horizontalAlignment: fillText.horizontalAlignment
            verticalAlignment: fillText.verticalAlignment
            elide: fillText.elide
            wrapMode: fillText.wrapMode
            fontSizeMode: fillText.fontSizeMode
            minimumPixelSize: fillText.minimumPixelSize
            maximumLineCount: fillText.maximumLineCount
            lineHeight: fillText.lineHeight
            lineHeightMode: fillText.lineHeightMode
            textFormat: fillText.textFormat
            renderType: fillText.renderType
            smooth: fillText.smooth
        }
    }

    Text {
        id: fillText
        z: 1
        anchors.fill: parent
        color: root.outlineOnly ? "transparent" : root.color
    }
}
