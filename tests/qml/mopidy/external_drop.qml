import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/mopidy/ExternalDrop.js" as ExternalDrop
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: mainFile; path: Qt.resolvedUrl("../../../components/mopidy/Mopidy.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("local file URLs are normalized and remote paths are rejected", function() {
            Test.same(ExternalDrop.normalizeLocalFileUrl("file:///home/user/Music/song%20one.flac"),
                      "file:///home/user/Music/song%20one.flac",
                      "encoded local file URLs remain intact")
            Test.same(ExternalDrop.normalizeLocalFileUrl("file://localhost/home/user/Music/song.flac"),
                      "file:///home/user/Music/song.flac",
                      "localhost file URL is normalized to the local form")
            Test.same(ExternalDrop.normalizeLocalFileUrl("file://nas/Music/song.flac"), "",
                      "remote file authorities are rejected")
            Test.same(ExternalDrop.normalizeLocalFileUrl("https://example.org/song.flac"), "",
                      "network URLs are rejected")
            Test.same(ExternalDrop.normalizeLocalFileUrl("/home/user/Music/song.flac"), "",
                      "raw filesystem paths are not mistaken for file URLs")
            Test.same(ExternalDrop.normalizeLocalFileUrl("file:///tmp/a" + "\n" + "b.flac"), "",
                      "line breaks are rejected")
        })

        Test.runCase("external URL lists are filtered, de-duplicated and keep source order", function() {
            var urls = ExternalDrop.uniqueLocalFileUrls([
                "file:///music/first%20track.flac",
                "https://example.org/not-local.mp3",
                "file://localhost/music/second.mp3",
                "file:///music/first%20track.flac",
                "file://server/share/remote.mp3"
            ])
            Test.same(JSON.stringify(urls), JSON.stringify([
                "file:///music/first%20track.flac",
                "file:///music/second.mp3"
            ]), "only unique local file URLs remain in their original order")
            Test.same(ExternalDrop.uniqueLocalFileUrls(null).length, 0,
                      "missing URL collections return an empty list")
        })

        Test.runCase("vertical drop zones split equally and empty queues use Add only", function() {
            Test.same(ExternalDrop.targetForVerticalPosition(10, 100, false), "add",
                      "upper half selects Add")
            Test.same(ExternalDrop.targetForVerticalPosition(49.9, 100, false), "add",
                      "position before the vertical midpoint selects Add")
            Test.same(ExternalDrop.targetForVerticalPosition(50, 100, false), "replace",
                      "midpoint and lower half select Replace playlist")
            Test.same(ExternalDrop.targetForVerticalPosition(90, 100, false), "replace",
                      "bottom edge selects Replace playlist")
            Test.same(ExternalDrop.targetForVerticalPosition(90, 100, true), "add",
                      "empty queue routes every position to Add")
            Test.same(ExternalDrop.targetForVerticalPosition(Number.NaN, 0, false), "add",
                      "invalid geometry safely defaults to Add")
        })

        Test.runCase("Mopidy exposes full-height vertical drop actions over its content area", function() {
            var main = mainFile.text()
            Test.check(main.indexOf("DropArea {") >= 0,
                       "Mopidy content has a native Qt Quick DropArea")
            Test.check(main.indexOf("!drag.hasUrls || !(drag.supportedActions & Qt.CopyAction)") >= 0
                       && main.indexOf("drop.urls") >= 0
                       && main.indexOf("drop.accept(Qt.CopyAction)") >= 0
                       && main.indexOf("if (root.startExternalDrop(target, drop.urls))") >= 0,
                       "only successfully scheduled local URL drops are accepted as CopyAction; source files are never moved")
            Test.check(main.indexOf("text: Config.mopidyDropAddText") >= 0,
                       "the first drop zone uses its configurable Add caption")
            Test.check(main.indexOf("text: Config.mopidyDropReplaceText") >= 0,
                       "the second drop zone uses its configurable Replace caption")
            var dropStart = main.indexOf("DropArea {\n                id: externalFileDropArea")
            var dropEnd = main.indexOf("\n            Component {\n                id: albumHeaderComponent", dropStart)
            var dropUi = dropStart >= 0 && dropEnd > dropStart
                ? main.substring(dropStart, dropEnd) : ""
            Test.check(dropUi.indexOf("Column {") >= 0
                       && dropUi.indexOf("anchors.fill: parent\n                    anchors.margins: 8") >= 0
                       && dropUi.indexOf("spacing: root.tracks.length > 0 ? 8 : 0") >= 0,
                       "drop targets fill the content surface apart from the decorative inset and inter-zone gap")
            Test.check(dropUi.indexOf("height: root.tracks.length === 0") >= 0
                       && dropUi.indexOf("visible: root.tracks.length > 0") >= 0,
                       "an empty queue shows one full-height Add zone and hides Replace playlist")
            var halfHeightExpression = "Math.max(0, (parent.height - parent.spacing) / 2)"
            var halfHeightCount = dropUi.split(halfHeightExpression).length - 1
            Test.same(halfHeightCount, 2,
                      "non-empty queues give Add and Replace playlist the same half-height")
            Test.check(dropUi.indexOf("text: Config.mopidyDropAddText") < dropUi.indexOf("text: Config.mopidyDropReplaceText"),
                       "Add is the upper zone and Replace playlist is the lower zone")
            Test.check(main.indexOf("onTracksChanged:") >= 0
                       && main.indexOf("if (root.tracks.length === 0)\n            root.externalDropTarget = \"add\"") >= 0,
                       "an active drop highlight resets to Add when the queue becomes empty")
            Test.check(dropUi.indexOf("updateExternalDropTarget(drag.y, height)") >= 0
                       && dropUi.indexOf("targetForVerticalPosition(") >= 0,
                       "drag highlighting and drop dispatch use the vertical midpoint")
            Test.check(main.indexOf('"replace_dropped" : "add_dropped"') >= 0,
                       "the selected target invokes its matching backend operation")
            Test.check(main.indexOf("root.externalDropBusy") >= 0 && main.indexOf("root.refreshQueue()") >= 0
                       && main.indexOf("if (root.queueRefreshPending && !root.externalDropBusy") >= 0,
                       "drop mutations lock queue interactions and drain deferred queue refreshes after concurrent polling")
        })

        Test.runCase("drop captions use independent settings and keep their configured text colors", function() {
            var main = mainFile.text()
            var dropStart = main.indexOf("DropArea {\n                id: externalFileDropArea")
            var dropEnd = main.indexOf("\n            Component {\n                id: albumHeaderComponent", dropStart)
            var dropUi = dropStart >= 0 && dropEnd > dropStart
                ? main.substring(dropStart, dropEnd) : ""
            Test.check(dropUi.indexOf("text: Config.mopidyDropAddText") >= 0
                       && dropUi.indexOf("text: Config.mopidyDropReplaceText") >= 0,
                       "both drop captions use their own editable settings")
            Test.check(dropUi.indexOf("font.family: Config.mopidyDropAddFont") >= 0
                       && dropUi.indexOf("font.pixelSize: Config.uiFontSize(Config.mopidyDropAddFontSize)") >= 0
                       && dropUi.indexOf("font.family: Config.mopidyDropReplaceFont") >= 0
                       && dropUi.indexOf("font.pixelSize: Config.uiFontSize(Config.mopidyDropReplaceFontSize)") >= 0,
                       "each drop caption uses its independent configured font and size")
            Test.check(dropUi.indexOf('color: String(Config.mopidyDropAddColor || "").trim().length > 0 ? Config.mopidyDropAddColor : Config.text') >= 0
                       && dropUi.indexOf('color: String(Config.mopidyDropReplaceColor || "").trim().length > 0 ? Config.mopidyDropReplaceColor : Config.text') >= 0,
                       "each caption keeps its configured color rather than inheriting target highlight color")
            Test.check(dropUi.indexOf("Config.mopidyDropAddX") >= 0
                       && dropUi.indexOf("Config.mopidyDropAddY") >= 0
                       && dropUi.indexOf("Config.mopidyDropReplaceX") >= 0
                       && dropUi.indexOf("Config.mopidyDropReplaceY") >= 0,
                       "each caption keeps its independent X/Y adjustments")
        })

        Test.finish("mopidy-external-file-drop", 5)
    }
}
