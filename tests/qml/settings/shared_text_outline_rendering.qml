import QtQuick
import Quickshell
import QtQml
import "../../../"
import "../../../components/primitives" as Primitives
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Primitives.StyledText {
        id: mopidyStatus
        styleId: "mopidyStatusFont"
        width: 240
        height: 36
        text: "Пусто"
        color: "#d0d0d0"
        font.pixelSize: 18
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("shared outline follows a live role-map update", function() {
            Config.textStyleOutlineSettings = ({})
            Test.same(mopidyStatus.outlineVisible, false, "empty role map has no outline")

            Config.textStyleOutlineSettings = ({
                mopidyStatusFont: { enabled: true, color: "#ff00ff", width: 1 }
            })
            Test.same(mopidyStatus.outlineEnabled, true, "Mopidy status role enables outline")
            Test.same(mopidyStatus.outlineVisible, true, "one-pixel outline becomes visible")
            Test.same(String(mopidyStatus.outlineColor), "#ff00ff", "role color reaches renderer")
            Test.same(mopidyStatus.outlineWidth, 1, "role width reaches renderer")

            Config.textStyleOutlineSettings = ({
                mopidyStatusFont: { enabled: true, color: "#00ff00", width: 4 }
            })
            Test.same(mopidyStatus.outlineWidth, 4, "updated thickness reaches existing renderer")
            Test.same(mopidyStatus.outlineOffsets.length, 16, "wide outline creates expanded contour copies")
            Test.same(String(mopidyStatus.outlineColor), "#00ff00", "updated outline color reaches existing renderer")

            Config.textStyleOutlineSettings = ({
                mopidyStatusFont: { enabled: false, color: "#00ff00", width: 4 }
            })
            Test.same(mopidyStatus.outlineVisible, false, "disabling outline hides every outline layer")
            Test.same(mopidyStatus.outlineOffsets.length, 0, "disabling outline removes expanded copies")
        })
        Test.finish("shared-text-outline-rendering", 1)
    }
}
