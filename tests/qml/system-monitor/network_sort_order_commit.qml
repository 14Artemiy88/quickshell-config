import Quickshell
import Quickshell.Io
import QtQuick
import QtQml
import "../../../components/settings/primitives" as SettingsPrimitives
import "../../../js/utils/DragReorder.js" as DragReorder
import "../lib/TestAssertions.js" as Test

ShellRoot {
    id: shellRoot

    property int committedFrom: -1
    property int committedTo: -1
    property bool committedUploadFirst: true
    property int commitCount: 0

    Item {
        id: overlayHost
        width: 340
        height: 120
    }

    Component {
        id: sortOrderComponent

        SettingsPrimitives.SettingsSortOrder {
            width: 300
            dropIndicatorHost: overlayHost
            items: [
                { id: "upload", label: "Upload" },
                { id: "download", label: "Download" }
            ]
            orderIds: ["upload", "download"]
            moveHandler: function(fromIndex, toIndex, nextOrderIds) {
                shellRoot.committedFrom = fromIndex
                shellRoot.committedTo = toIndex
                shellRoot.committedUploadFirst = nextOrderIds[0] === "upload"
                shellRoot.commitCount += 1
            }
        }
    }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("two-row sort commits both directions through the direct settings callback", function() {
            var sorter = sortOrderComponent.createObject(overlayHost)
            Test.check(!!sorter, "settings sort primitive instantiates")

            sorter.moveItem(0, 1)
            Test.same(shellRoot.commitCount, 1, "forward move reaches commit callback once")
            Test.same(shellRoot.committedFrom, 0, "forward move reports its source index")
            Test.same(shellRoot.committedTo, 1, "forward move reports its destination index")
            Test.same(shellRoot.committedUploadFirst, false, "forward move commits Download first")

            sorter.orderIds = ["download", "upload"]
            sorter.moveItem(1, 0)
            Test.same(shellRoot.commitCount, 2, "backward move reaches commit callback once")
            Test.same(shellRoot.committedFrom, 1, "backward move reports its source index")
            Test.same(shellRoot.committedTo, 0, "backward move reports its destination index")
            Test.same(shellRoot.committedUploadFirst, true, "backward move commits Upload first")

            sorter.destroy()
        })

        Test.runCase("compact row targets resolve through the actual release gap", function() {
            var rows = [
                { x: 8, y: 0, width: 260, height: 30 },
                { x: 8, y: 34, width: 260, height: 30 }
            ]
            var forward = DragReorder.nearestRowDropDestination(0, rows, 250, 33, 120)
            var backward = DragReorder.nearestRowDropDestination(1, rows, 250, 31, 120)
            Test.same(forward, 1, "forward pointer in narrow gap chooses Download")
            Test.same(backward, 0, "backward pointer in narrow gap chooses Upload")
            Test.deepSame(DragReorder.move(["upload", "download"], 0, forward),
                          ["download", "upload"], "forward target produces the changed order")
            Test.deepSame(DragReorder.move(["download", "upload"], 1, backward),
                          ["upload", "download"], "backward target produces the changed order")
        })

        Test.finish("network-sort-order-commit", 2)
    }
}
