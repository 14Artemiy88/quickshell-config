import QtQuick

Item {
    property int duplicateProperty: 1
    property string duplicateProperty: "second"

    signal duplicateSignal(int value)
    signal duplicateSignal(string value)

    function duplicateFunction() { return 1 }
    function duplicateFunction(value) { return value }

    onDuplicateChanged: {}
    function onDuplicateChanged() {}

    property int crossKind: 1
    function crossKind() {}
}
