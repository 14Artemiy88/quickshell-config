import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/mopidy/MopidyPosition.js" as Position
import "../../../js/mopidy/MopidyPresentation.js" as Presentation
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: mopidy; path: Qt.resolvedUrl("../../../components/mopidy/Mopidy.qml"); blockLoading: true; printErrors: false }
    FileView { id: tracklist; path: Qt.resolvedUrl("../../../scripts/mopidy/tracklist.sh"); blockLoading: true; printErrors: false }
    FileView { id: row; path: Qt.resolvedUrl("../../../components/mopidy/MopidyQueueTrackRow.qml"); blockLoading: true; printErrors: false }
    FileView { id: libraryView; path: Qt.resolvedUrl("../../../components/mopidy/MopidyLibraryView.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // test_mopidy_position_poll_fast_path.sh
        Test.runCase("Mopidy position snapshots refresh the full queue only on structural changes", function() {
            var normal = { queueAvailable: true, currentTlid: 7, currentPositionMs: 1000, tracklistVersion: 42, queueReorderDragging: false }
            Test.same(Position.applyPlaybackPositionSnapshot(normal, { ok: true, current_tlid: 7, position_ms: 14000, tracklist_version: 42 }), false, "normal position tick avoids full queue request")
            Test.same(normal.currentPositionMs, 14000, "position advances from lightweight snapshot")
            var version = { queueAvailable: true, currentTlid: 7, currentPositionMs: 1000, tracklistVersion: 42, queueReorderDragging: false }
            Test.same(Position.applyPlaybackPositionSnapshot(version, { ok: true, current_tlid: 7, position_ms: 15000, tracklist_version: 43 }), true, "tracklist version change requests queue refresh")
            Test.same(version.tracklistVersion, 43, "new tracklist version is committed")
            var track = { queueAvailable: true, currentTlid: 7, currentPositionMs: 1000, tracklistVersion: 42, queueReorderDragging: false }
            Test.same(Position.applyPlaybackPositionSnapshot(track, { ok: true, current_tlid: 8, position_ms: 0, tracklist_version: 42 }), true, "current track change requests queue refresh")
            Test.same(track.currentTlid, 8, "new track ID is committed")
            var offline = { queueAvailable: false, currentTlid: -1, currentPositionMs: 0, tracklistVersion: -1, queueReorderDragging: false }
            Test.same(Position.applyPlaybackPositionSnapshot(offline, { ok: true, current_tlid: -1, position_ms: 0, tracklist_version: 42 }), true, "offline-to-online transition requests full queue")
            var invalid = { queueAvailable: true, currentTlid: 7, currentPositionMs: 1000, tracklistVersion: 42, queueReorderDragging: false }
            Test.same(Position.applyPlaybackPositionSnapshot(invalid, { ok: false, current_tlid: null, position_ms: 0, tracklist_version: null }), false, "invalid poll is ignored")
            Test.same(invalid.currentPositionMs, 1000, "invalid poll preserves last good position")
            var dragging = { queueAvailable: true, currentTlid: 7, currentPositionMs: 1000, tracklistVersion: 42, queueReorderDragging: true, queueRefreshPending: false }
            Test.same(Position.applyPlaybackPositionSnapshot(dragging, { ok: true, current_tlid: 7, position_ms: 16000, tracklist_version: 43 }), false, "version change is deferred while reorder drag is active")
            Test.same(dragging.tracklistVersion, 42, "drag lock preserves current revision")
            Test.same(dragging.queueRefreshPending, true, "deferred refresh is recorded")
            Test.same(mopidy.text().indexOf("MopidyPosition.applyPlaybackPositionSnapshot(root, data)") >= 0, true, "production QML delegates to the tested pure helper")
            var source = tracklist.text()
            var start = source.indexOf("get_position_state() {")
            var end = start >= 0 ? source.indexOf("\nplay_track() {", start) : -1
            Test.check(start >= 0 && end > start, "lightweight position shell function is present")
            if (start >= 0 && end > start) {
                var fastPath = source.substring(start, end)
                Test.same(fastPath.indexOf("core.tracklist.get_tl_tracks"), -1, "position path does not fetch the full tracklist")
                Test.check(fastPath.indexOf("core.tracklist.get_version") >= 0, "position path captures the tracklist version")
                Test.check(fastPath.indexOf("core.playback.get_current_tl_track") >= 0, "position path captures the current track")
            }
        })

        // test_mopidy_adaptive_presentation.sh
        Test.runCase("Mopidy presentation modes keep regular baseline and bounded adaptive sizes", function() {
            Test.same(Presentation.fontScale("regular"), 1, "regular font scale is neutral")
            Test.same(Presentation.fontSize("regular", 12), 12, "regular font is unchanged")
            Test.same(Presentation.trackRowHeight("regular", 38), 38, "regular track row is unchanged")
            Test.same(Presentation.albumHeaderHeight("regular", 10), 26, "regular album header baseline is retained")
            Test.same(Presentation.queueSpacing("regular"), 2, "regular spacing baseline is retained")
            Test.same(Presentation.fontScale("compact"), 0.92, "compact scale saves vertical space")
            Test.same(Presentation.trackRowHeight("compact", 20), 27, "compact rows retain minimum height")
            Test.same(Presentation.queueSpacing("compact"), 1, "compact spacing reduces gaps")
            Test.same(Presentation.trackRowHeight("wide", 38), 40, "wide mode uses available width moderately")
            Test.same(Presentation.queueSpacing("wide"), 3, "wide mode expands queue spacing")
            Test.same(row.text().indexOf("effectiveTrackRowHeight") >= 0, true, "track row consumes shared adaptive height")
        })

        Test.runCase("Mopidy falls back to the local parent folder when album tags are missing", function() {
            Test.same(Presentation.trackAlbumName("Tagged album", "file:///music/Folder/song.flac"), "Tagged album", "real album metadata keeps priority")
            Test.same(Presentation.trackAlbumName("", "file:///music/Artist/Album%20One/song.flac"), "Album One", "local parent folder is decoded and used as album")
            Test.same(Presentation.trackAlbumName("   ", "file://localhost/music/Artist/Album/song.flac"), "Album", "localhost file URI resolves folder")
            Test.same(Presentation.trackAlbumName("", "file:///song.flac"), "", "root-level file has no fabricated parent folder")
            Test.same(Presentation.trackAlbumName("", "https://music.example/Album/song.flac"), "", "remote URL does not become a folder label")
            Test.check(mopidy.text().indexOf("MopidyPresentation.trackAlbumName(track.album, track.uri)") >= 0, "queue grouping uses the tested album fallback")
            Test.check(libraryView.text().indexOf("MopidyPresentation.trackAlbumName(modelData.album, modelData.uri)") >= 0, "library search metadata uses the same fallback")
        })

        Test.finish("audio-mopidy-position", 3)
    }
}
