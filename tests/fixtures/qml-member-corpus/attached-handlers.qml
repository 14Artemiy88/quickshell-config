import QtQuick

Item {
    Component.onCompleted: initialize()
    Component.onCompleted: initializeAgain()
    Component.onDestruction: cleanup()
    Keys.onPressed: function(event) { event.accepted = true }
    Accessible.onPressAction: activate()

    Item {
        Component.onCompleted: childReady()
        Accessible.onPressAction: childActivate()
    }

    property var javascriptLookalike: ({
        Component: { onFakeChanged: function() {} },
        Keys: { onPressed: function() {} }
    })

    function onFunctionForm() {}
}
