Item {
    property int first: 1; readonly property bool second: true
    required property list<QtObject> children
    property var callback:
        function localCallback(value) { return value }
    readonly required property QtObject target
    signal changed()
    function noArgs() {}
    function onRefreshChanged(): void {}
    onTriggered: doWork()
    Item { property int first: 2 }
}
