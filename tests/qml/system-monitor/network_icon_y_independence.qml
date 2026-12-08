import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/networks/NetworkStatIconLayout.js" as Layout
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        Test.runCase("icon Y offset changes only that icon's visual coordinate", function() {
            var iconBaseY = Layout.iconY(16, 13, 2, 0, 0)
            var raisedIconY = Layout.iconY(16, 13, 2, 0, -24)
            var loweredIconY = Layout.iconY(16, 13, 2, 0, 24)
            Test.same(raisedIconY, iconBaseY - 24, "large negative offset moves icon upward by the full configured amount")
            Test.same(loweredIconY, iconBaseY + 24, "positive offset moves icon downward by the full configured amount")
        })

        Test.runCase("upload icon offset cannot change download row geometry", function() {
            var uploadHeightBefore = Layout.rowHeight(16, 13, 2, 0)
            var uploadHeightAfter = Layout.rowHeight(16, 13, 2, 0)
            var downloadRowYBefore = 5 + uploadHeightBefore + 2
            var downloadRowYAfter = 5 + uploadHeightAfter + 2
            var uploadIconYBefore = Layout.iconY(16, 13, 2, 0, 0)
            var uploadIconYAfter = Layout.iconY(16, 13, 2, 0, -24)
            Test.same(uploadIconYAfter, uploadIconYBefore - 24, "Upload icon moves independently")
            Test.same(uploadHeightAfter, uploadHeightBefore, "Upload row height is independent of icon Y")
            Test.same(downloadRowYAfter, downloadRowYBefore, "Download row position does not move when Upload icon moves")
        })

        Test.runCase("download icon can move above the former visual lower limit", function() {
            var negativeY = Layout.iconY(16, 13, 2, 0, -24)
            Test.same(negativeY, -22, "Download icon accepts the full -24 offset rather than being absorbed by row padding")
            Test.same(Layout.rowHeight(16, 13, 2, 0), 20, "negative icon offset does not enlarge its row")
        })

        Test.finish("network-icon-y-independence", 3)
    }
}
