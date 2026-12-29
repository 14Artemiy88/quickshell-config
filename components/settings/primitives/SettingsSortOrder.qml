import QtQuick
import "../../.."
import "../../primitives" as Primitives

Item {
    id: root

    // Items are stable { id, label } records; orderIds stores their current order.
    // This keeps the UI primitive independent from a particular Config schema.
    property var items: []
    property var orderIds: []
    // Optional synchronous commit callback. Index arguments mirror DragReorderHandle's
    // native contract and avoid relying on cross-component array signal conversion.
    property var moveHandler: null
    property var removeHandler: null
    property bool interactionEnabled: true
    // Use the containing SettingsGroup as the drag overlay host, matching the
    // other settings reorder lists. This keeps delegate geometry in the same
    // stable coordinate space as the insertion indicator.
    property Item dropIndicatorHost: null
    property bool settingsSearchable: true
    // Lets nested reorder controls route search results to their owning subtab.
    property int settingsSearchSubTabIndex: -1
    property bool settingsSearchHighlighted: false
    property bool settingsSearchCurrentMatch: false
    property string settingsSearchMatchHint: ""
    property string settingsSearchId: ""
    property string settingsSearchLabel: ""
    property string settingsSearchKeywords: ""

    signal reordered(var nextOrderIds)

    function itemId(item) {
        return item && item.id !== undefined ? String(item.id) : ""
    }

    function normalizedOrderIds() {
        var source = Array.isArray(root.items) ? root.items : []
        var requested = Array.isArray(root.orderIds) ? root.orderIds : []
        var result = []

        for (var i = 0; i < requested.length; ++i) {
            var candidate = String(requested[i] === undefined || requested[i] === null ? "" : requested[i])
            if (candidate.length === 0 || result.indexOf(candidate) >= 0)
                continue
            for (var j = 0; j < source.length; ++j) {
                if (root.itemId(source[j]) === candidate) {
                    result.push(candidate)
                    break
                }
            }
        }

        for (var k = 0; k < source.length; ++k) {
            var sourceId = root.itemId(source[k])
            if (sourceId.length > 0 && result.indexOf(sourceId) < 0)
                result.push(sourceId)
        }
        return result
    }

    function orderedItems() {
        var source = Array.isArray(root.items) ? root.items : []
        var ids = root.normalizedOrderIds()
        var result = []
        for (var i = 0; i < ids.length; ++i) {
            for (var j = 0; j < source.length; ++j) {
                if (root.itemId(source[j]) === ids[i]) {
                    result.push(source[j])
                    break
                }
            }
        }
        return result
    }

    function moveItem(fromIndex, toIndex) {
        var next = root.normalizedOrderIds()
        var from = Number(fromIndex)
        var to = Number(toIndex)
        if (!isFinite(from) || !isFinite(to)
                || Math.floor(from) !== from || Math.floor(to) !== to
                || from < 0 || from >= next.length || to < 0 || to >= next.length
                || from === to)
            return

        var moved = next.splice(from, 1)[0]
        next.splice(to, 0, moved)
        if (typeof root.moveHandler === "function")
            root.moveHandler(from, to, next.slice(0))
        root.reordered(next)
    }

    width: parent ? parent.width : implicitWidth
    implicitWidth: 240
    implicitHeight: orderColumn.implicitHeight
    height: implicitHeight

    Column {
        id: orderColumn
        width: parent.width
        spacing: 4

        Repeater {
            id: orderRepeater
            model: root.orderedItems()

            delegate: Row {
                id: orderRow
                required property var modelData
                required property int index
                property Item reorderTargetItem: orderRow
                property bool itemEnabled: !modelData || modelData.enabled !== false

                // Disabled modules remain reorderable, but their entire row is
                // muted so the saved stacking order is easy to scan.
                opacity: itemEnabled ? 1 : 0.48
                width: orderColumn.width
                height: 30
                spacing: 6

                Text {
                    width: 22
                    height: 30
                    text: String(orderRow.index + 1) + "."
                    color: Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    horizontalAlignment: Text.AlignRight
                    verticalAlignment: Text.AlignVCenter
                }

                Text {
                    width: Math.max(0, orderRow.width - 22 - 26 - (String(orderRow.modelData.id || "").indexOf("separator-") === 0 ? 42 : 12))
                    height: 30
                    text: String(orderRow.modelData.label || orderRow.modelData.id || "")
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(11)
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }

                SettingsButton {
                    width: 24
                    height: 26
                    visible: String(orderRow.modelData.id || "").indexOf("separator-") === 0
                    text: "×"
                    tooltip: "Удалить разделитель"
                    onClicked: {
                        if (typeof root.removeHandler === "function")
                            root.removeHandler(String(orderRow.modelData.id))
                    }
                }

                Primitives.DragReorderHandle {
                    width: 26
                    height: 26
                    listRepeater: orderRepeater
                    dropOnRowTarget: true
                    dropIndicatorHost: root.dropIndicatorHost ? root.dropIndicatorHost : root
                    itemIndex: orderRow.index
                    accessibleLabel: String(orderRow.modelData.label || orderRow.modelData.id || "элемент")
                    interactionEnabled: root.interactionEnabled
                    onReorderRequested: function(fromIndex, toIndex) {
                        root.moveItem(fromIndex, toIndex)
                    }
                }
            }
        }
    }

    SettingsSearchHighlight {
        anchors.fill: parent
        highlighted: root.settingsSearchHighlighted
        currentMatch: root.settingsSearchCurrentMatch
        matchHint: root.settingsSearchMatchHint
        cornerRadius: 5
        overlayZ: 20
    }
}
