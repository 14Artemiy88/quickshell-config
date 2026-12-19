import QtQuick
import QtQuick.Controls
import "../../components/primitives" as Primitives

Item {
    id: root

    anchors {
        left: parent.left
        right: parent.right
    }

    property var fallbackData: Config.value || {}
    property var nestedData: ({
        item: { value: 1, nested: { value: 2 } },
        text: "Rectangle { property string fake: 'not a scope' }"
    })

    function buildValue(input) {
        if (input) {
            const local = { child: { value: input } }
            return local
        }
        return {}
    }

    onWidthChanged: {
        const handlerState = { width: root.width }
        if (handlerState.width > 0) {
            root.opacity = 1
        }
    }

    Connections {
        target: root
        function onVisibleChanged() {
            const connectionState = { visible: root.visible }
        }
        onEnabledChanged: {
            const handlerObject = { enabled: root.enabled }
        }
    }

    Behavior on border.color {
        ColorAnimation { duration: 120 }
    }

    component InlineCard: Rectangle {
        Text { text: "inline" }
    }

    section.delegate: Rectangle {
        id: delegateRoot
        Text { text: "delegate" }
    }

    data: [
        Text { text: "first" },
        Primitives.StyledText { text: "second" },
        Rectangle { anchors { left: parent.left } }
    ]
    function typedResult(): void {
        if (root.visible) { root.opacity = 1 }
    }
}
