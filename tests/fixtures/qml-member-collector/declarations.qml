import QtQuick

Item {
    id: root
    readonly property string title: "hello"
    required property alias model: root.data
    default property list<Item> content
    property QtObject nested

    signal activated(var value, string label)
    signal resized(int width, int height)

    function format(value): string {
        const local = {
            property: "not a declaration",
            signal: 1,
            function: 2,
            onClicked: "not a handler"
        }
        function inner() { return local }
        return String(value)
    }

    onWidthChanged: {
        const state = { onEnabledChanged: true, property: 1 }
        root.opacity = state.property
    }

    Connections {
        target: root
        function onVisibleChanged() {
            const local = { property: 1 }
        }
        onEnabledChanged: root.enabled = true
    }

    Behavior on opacity {
        property bool activeAnimation: true
        function reset() {}
        NumberAnimation { property int customDuration: 100 }
    }

    component InlineCard: Rectangle {
        property int repeated: 1
        signal chosen()
        function renderCard() {}
        onVisibleChanged: opacity = 1
    }

    Rectangle {
        property int repeated: 2
    }

    anchors {
        left: parent.left
        right: parent.right
    }
}
