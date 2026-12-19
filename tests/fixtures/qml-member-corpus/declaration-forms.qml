import QtQuick

Item {
    default property list<Item> content
    required property alias selected: content
    readonly required property QtObject controller
    property QtObject child
    property var callback: function(value) { return value }

    signal valueChanged(var value, string source)
    signal completed()

    function format(value): string { return String(value) }
    function reset() { }

    onWidthChanged: width = Math.max(0, width)
    function onVisibleChanged(): void { visible = true }

    Item {
        property int childOnly: 1
    }
}
