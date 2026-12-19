import QtQuick

Item {
    property var values: ({
        property: "object key, not a property declaration",
        signal: "object key, not a signal",
        function: "object key, not a function",
        onClicked: "object key, not a handler"
    })

    function evaluate(input) {
        const local = {
            property: input,
            signal: () => input,
            function: function onSyntheticChanged() {},
            onClicked: true
        }
        const nested = () => {
            const onNestedChanged = /onFakeChanged/.test(String(input))
            return { property: nested, signal: onNestedChanged }
        }
        return `${local.property}:${nested().signal}:${`onTextChanged`}`
    }

    property var callback:
        function localCallback(value) {
            const state = { onReadyChanged: value, property: 1 }
            return state
        }

    anchors {
        left: parent.left
        right: parent.right
    }

    // property int fakeComment: 1
    /* signal fakeSignal(); function fakeFunction() {} onFakeChanged: {} */
    property string literals: "property int fakeString: 2; onFakeChanged: {}"
}
