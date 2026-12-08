import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/mopidy/QueueReorderGeometry.js" as QueueReorderGeometry
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: helperFile; path: Qt.resolvedUrl("../../../js/mopidy/QueueReorderGeometry.js"); blockLoading: true; printErrors: false }
    FileView { id: mainFile; path: Qt.resolvedUrl("../../../components/mopidy/Mopidy.qml"); blockLoading: true; printErrors: false }
    FileView { id: queueFile; path: Qt.resolvedUrl("../../../components/mopidy/MopidyQueueTrackRow.qml"); blockLoading: true; printErrors: false }
    FileView { id: playlistFile; path: Qt.resolvedUrl("../../../components/mopidy/MopidyPlaylistContents.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        var queueItems = [
            { kind: "album", startIndex: 0, endIndex: 1 },
            { kind: "track", queueIndex: 0 },
            { kind: "track", queueIndex: 1 },
            { kind: "album", startIndex: 2, endIndex: 3 },
            { kind: "track", queueIndex: 2 },
            { kind: "track", queueIndex: 3 },
            { kind: "album", startIndex: 4, endIndex: 4 },
            { kind: "track", queueIndex: 4 }
        ]
        var displays = [1, 2, 4, 5, 7]

        Test.runCase("album header lookup resolves the containing visual segment", function() {
            Test.same(QueueReorderGeometry.albumHeaderDisplayIndex(queueItems, 0), 0,
                      "first track resolves the first album header")
            Test.same(QueueReorderGeometry.albumHeaderDisplayIndex(queueItems, 1), 0,
                      "last track in first segment keeps the same header")
            Test.same(QueueReorderGeometry.albumHeaderDisplayIndex(queueItems, 2), 3,
                      "first track in second segment resolves its header")
            Test.same(QueueReorderGeometry.albumHeaderDisplayIndex(queueItems, 3), 3,
                      "last track in second segment resolves its header")
            Test.same(QueueReorderGeometry.albumHeaderDisplayIndex(queueItems, 4), 6,
                      "single-track album resolves its own header")
            Test.same(QueueReorderGeometry.albumHeaderDisplayIndex(queueItems, 5), -1,
                      "track outside every album segment has no header")
            Test.same(QueueReorderGeometry.albumHeaderDisplayIndex(queueItems, -1), -1,
                      "negative source index is rejected")
            Test.same(QueueReorderGeometry.albumHeaderDisplayIndex(null, 0), -1,
                      "missing queue items are rejected safely")
        })

        Test.runCase("default insertion anchors follow track display rows", function() {
            var expected = [0, 2, 3, 5, 6]
            for (var i = 0; i < expected.length; ++i) {
                Test.same(QueueReorderGeometry.insertionAnchorDisplayIndex(queueItems, displays, i), expected[i],
                          "track " + i + " maps to its baseline display anchor")
            }
        })

        Test.runCase("invalid and source-aware insertion destinations preserve album headers", function() {
            Test.same(QueueReorderGeometry.insertionAnchorDisplayIndex(queueItems, displays, -1), -1,
                      "negative destination track index is rejected")
            Test.same(QueueReorderGeometry.insertionAnchorDisplayIndex(queueItems, displays, 5), -1,
                      "destination beyond the display map is rejected")
            Test.same(QueueReorderGeometry.insertionAnchorDisplayIndex(queueItems, [1, 2, -1, 5, 7], 2), -1,
                      "invalid target display index is rejected")
            Test.same(QueueReorderGeometry.insertionAnchorDisplayIndex(queueItems, displays, 2, 3), 4,
                      "move inside one album inserts after its shared header")
            Test.same(QueueReorderGeometry.insertionAnchorDisplayIndex(queueItems, displays, 2, 0), 3,
                      "move into another album inserts before the target album header")
            Test.same(QueueReorderGeometry.insertionAnchorDisplayIndex(queueItems, displays, 3, 4), 5,
                      "move before a non-first track targets its actual row gap")
        })

        Test.runCase("drop gap centers use half spacing and adjacent row edges", function() {
            Test.same(QueueReorderGeometry.gapCenterBefore(40, 2), 39,
                      "before-first gap uses half spacing")
            Test.same(QueueReorderGeometry.gapCenterBetween(38, 42), 40,
                      "internal gap uses actual adjacent row edges")
            Test.same(QueueReorderGeometry.gapCenterAfter(40, 2), 41,
                      "after-last gap uses half spacing")
            Test.same(QueueReorderGeometry.gapCenterBefore(Number.NaN, 2), 0,
                      "invalid next-row geometry safely falls back to zero")
            Test.same(QueueReorderGeometry.gapCenterBetween(Number.NaN, 42), 0,
                      "invalid adjacent geometry safely falls back to zero")
            Test.same(QueueReorderGeometry.gapCenterAfter(40, Number.NaN), 40,
                      "invalid spacing is treated as zero")
            Test.same(QueueReorderGeometry.gapCenterBefore(40, -2), 40,
                      "negative spacing is normalized to zero")
        })

        Test.runCase("queue and row components share the album-aware drag overlay contract", function() {
            var helper = helperFile.text()
            var main = mainFile.text()
            var queue = queueFile.text()
            Test.check(helper.indexOf("function albumHeaderDisplayIndex(queueItems, trackIndex)") >= 0,
                       "production helper exposes album segment lookup")
            Test.check(helper.indexOf("function insertionAnchorDisplayIndex(queueItems, trackDisplayIndices, trackIndex, sourceTrackIndex)") >= 0,
                       "production helper exposes source-aware insertion anchors")
            Test.check(helper.indexOf("function gapCenterBefore(nextTop, spacing)") >= 0,
                       "production helper exposes the before-first gap center")
            Test.check(helper.indexOf("function gapCenterBetween(previousBottom, nextTop)") >= 0,
                       "production helper exposes the adjacent-row gap center")
            Test.check(helper.indexOf("function gapCenterAfter(previousBottom, spacing)") >= 0,
                       "production helper exposes the after-last gap center")
            Test.check(main.indexOf("QueueReorderGeometry.insertionAnchorDisplayIndex") >= 0,
                       "Mopidy queue insertion geometry uses the production helper")
            Test.check(main.indexOf("refreshDropTargetForLayoutChange()") >= 0,
                       "queue drag refreshes its target after layout changes")
            Test.check(main.indexOf("cacheBuffer: root.queueReorderDragging ? contentHeight : height * 2") >= 0,
                       "queue keeps source delegates alive while reordering")
            Test.check(main.indexOf("interactive: !root.queueReorderDragging") >= 0,
                       "queue scrolling is locked while a reorder is active")
            Test.check(main.indexOf("property alias queueReorderHost: queueReorderOverlay") >= 0,
                       "queue exposes the dedicated drag overlay host")
            Test.check(main.indexOf("id: queueReorderOverlay") >= 0 && main.indexOf("z: 30") >= 0,
                       "drag overlay is hosted above the sticky album header")
            Test.check(main.indexOf("trackId < 0") >= 0 && main.indexOf("tlid >= 0") >= 0,
                       "queue move validates non-negative track identifiers")
            Test.check(queue.indexOf("dropIndicatorHost: controller.queueReorderHost") >= 0,
                       "queue row places its indicator in the shared overlay")
            Test.check(queue.indexOf("controller.queueActiveDragHandle === queueReorderHandle") >= 0,
                       "only the active queue row handle remains interactive during drag")
        })

        Test.runCase("playlist reorder keeps its active handle and virtualized view stable", function() {
            var playlist = playlistFile.text()
            Test.check(playlist.indexOf("controller.playlistContentActiveDragHandle === playlistContentReorderHandle") >= 0,
                       "playlist row interaction is owned by the active drag handle")
            Test.check(playlist.indexOf("Сохранение порядка…") >= 0,
                       "playlist exposes the saving-order status while a move is pending")
            Test.check(playlist.indexOf("cacheBuffer: controller.playlistContentReorderDragging ? contentHeight : height * 2") >= 0,
                       "playlist keeps source delegates alive during reorder")
            Test.check(playlist.indexOf("interactive: !controller.playlistContentReorderDragging") >= 0,
                       "playlist scrolling is locked while reorder is active")
        })

        Test.finish("audio-mopidy-queue-reorder-geometry", 6)
    }
}
