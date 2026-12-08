import QtQuick

// Shared renderer for compact horizontal strips of percentage bars.
// direction "up" anchors bar bottoms; "down" anchors bar tops.
Item {
    id: root

    // A shared ListModel lets CAVA update only bars whose samples changed.
    property var valuesModel: null
    property int barCount: valuesModel ? valuesModel.count : 0
    property int spacing: 0
    // Set slotWidth > 0 for fixed-width slots; otherwise slots share available width.
    property real slotWidth: 0
    // barWidthRatio > 0 opts into a proportional width; otherwise use barWidth.
    property real barWidth: 2
    property real barWidthRatio: 0
    property string direction: "up"
    // When enabled, zero/invalid samples do not render a 1px minimum bar.
    property bool hideZeroBars: false
    property color barColor: "white"
    property color barBorderColor: barColor
    property int barBorderWidth: 0

    function barHeightFor(value, availableHeight) {
        var percent = Number(value)
        if (!isFinite(percent)) percent = 0
        if (root.hideZeroBars && percent <= 0) return 0
        return Math.max(1, Math.min(availableHeight, percent * availableHeight / 100))
    }

    Row {
        id: barRow
        anchors.fill: parent
        spacing: root.spacing

        Repeater {
            model: root.valuesModel

            delegate: Item {
                required property real value
                width: root.slotWidth > 0
                    ? root.slotWidth
                    : (root.barCount > 0
                        ? (barRow.width - (root.barCount - 1) * root.spacing) / root.barCount
                        : 0)
                height: barRow.height

                // Keep the fill at its full calculated size. Rectangle borders
                // are painted inside their own bounds, so the outline gets a
                // separate, expanded rectangle whose inner edge meets the fill.
                readonly property real renderedBarWidth: root.barWidthRatio > 0
                    ? Math.max(1, Math.round(width * root.barWidthRatio))
                    : root.barWidth
                readonly property real renderedBarHeight: root.barHeightFor(value, parent.height)
                readonly property real renderedBarX: (width - renderedBarWidth) / 2
                readonly property real renderedBarY: root.direction === "up"
                    ? height - renderedBarHeight : 0
                readonly property real outlineExpansion: Math.max(0, root.barBorderWidth)
                readonly property bool renderedBarVisible: !root.hideZeroBars || renderedBarHeight > 0

                Rectangle {
                    id: barFill
                    x: parent.renderedBarX
                    y: parent.renderedBarY
                    width: parent.renderedBarWidth
                    height: parent.renderedBarHeight
                    visible: parent.renderedBarVisible
                    color: root.barColor
                }

                Rectangle {
                    id: barOutline
                    x: parent.renderedBarX - parent.outlineExpansion
                    y: parent.renderedBarY - parent.outlineExpansion
                    width: parent.renderedBarWidth + parent.outlineExpansion * 2
                    height: parent.renderedBarHeight + parent.outlineExpansion * 2
                    visible: parent.renderedBarVisible && parent.outlineExpansion > 0
                    color: "transparent"
                    border.color: root.barBorderColor
                    border.width: parent.outlineExpansion
                    z: 1
                }
            }
        }
    }
}
