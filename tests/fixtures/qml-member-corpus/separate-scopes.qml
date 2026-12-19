import QtQuick

Item {
    property int sharedName: 1
    function refresh() {}
    signal activated()

    Item {
        property string sharedName: "child A"
        function refresh() {}
        signal activated()
    }

    Rectangle {
        property bool sharedName: true
        function refresh() {}
        signal activated()
    }

    component InlineCard: Item {
        property real sharedName: 2.5
        function refresh() {}
        signal activated()
    }

    Connections {
        target: parent
        property string sharedName: "connection scope"
        function refresh() {}
        signal activated()
    }

    Behavior on opacity {
        property int sharedName: 100
        function refresh() {}
    }
}
