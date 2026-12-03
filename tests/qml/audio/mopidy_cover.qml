import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/mopidy/BrowseCoverMode.js" as BrowseCoverMode
import "../../../js/utils/DragReorder.js" as DragReorder
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: browserSource; path: Qt.resolvedUrl("../../../components/mopidy/MopidyFileBrowser.qml"); blockLoading: true; printErrors: false }
    FileView { id: playlistSource; path: Qt.resolvedUrl("../../../components/mopidy/MopidyPlaylistContents.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_mopidy_browse_cover_hover_exit_option.sh.
        Test.runCase("Mopidy cover display after pointer exit", function() {
            Test.check(BrowseCoverMode.shouldDisplay("selected", "directory", true, true, false, true), "hovered directory cover is displayed")
            Test.check(!BrowseCoverMode.shouldDisplay("selected", "directory", true, false, false, true), "selected mode hides after pointer leaves by default")
            Test.check(BrowseCoverMode.shouldDisplay("selected", "directory", true, false, true, true), "keep option preserves a loaded cover")
            Test.check(!BrowseCoverMode.shouldDisplay("selected", "directory", true, false, true, false), "keep option does not display before load")
            Test.check(BrowseCoverMode.shouldDisplay("all-visible", "directory", true, false, false, true), "all-visible stays shown in viewport")
            Test.check(!BrowseCoverMode.shouldDisplay("all-visible", "directory", false, true, true, true), "all-visible hides outside viewport")
            Test.check(!BrowseCoverMode.shouldDisplay("off", "directory", true, true, true, true), "off mode hides every cover")
            Test.check(!BrowseCoverMode.shouldDisplay("selected", "track", true, true, true, true), "track rows never display folder covers")
            var browser = browserSource.text()
            Test.check(browser.indexOf("BrowseCoverMode.shouldDisplay(Config.mopidyBrowseCoverMode") >= 0,
                       "browser uses tested display contract")
        })

        // Port of test_mopidy_browse_cover_modes_lazy_loading.sh.
        Test.runCase("Mopidy cover mode loading", function() {
            Test.same(BrowseCoverMode.normalizeMode("off"), "off", "off mode remains off")
            Test.same(BrowseCoverMode.normalizeMode("selected"), "selected", "selected mode is retained")
            Test.same(BrowseCoverMode.normalizeMode("all-visible"), "all-visible", "all-visible mode is retained")
            Test.same(BrowseCoverMode.normalizeMode("broken"), "selected", "invalid mode falls back safely")
            Test.check(!BrowseCoverMode.shouldLoad("off", "directory", true, true), "off never requests covers")
            Test.check(BrowseCoverMode.shouldLoad("selected", "directory", false, true), "selected loads hovered or selected directory")
            Test.check(!BrowseCoverMode.shouldLoad("selected", "directory", true, false), "selected avoids unselected directories")
            Test.check(BrowseCoverMode.shouldLoad("all-visible", "directory", true, false), "all-visible loads visible directories")
            Test.check(!BrowseCoverMode.shouldLoad("all-visible", "directory", false, true), "all-visible skips offscreen directories")
            Test.check(!BrowseCoverMode.shouldLoad("all-visible", "track", true, true), "track rows never request covers")
            Test.check(!BrowseCoverMode.shouldLoad("all-visible", "parent", true, true), "parent row never requests a cover")
            var browser = browserSource.text()
            // The browser is staged beneath a temporary config root, so its
            // relative import may be normalized while preserving the helper
            // module and alias. Verify the import declaration rather than one
            // particular relative spelling.
            var importsBrowseCoverMode = browser.split("\n").some(function(line) {
                var declaration = line.trim()
                return declaration.indexOf("import ") === 0
                    && declaration.indexOf("BrowseCoverMode.js") >= 0
                    && declaration.indexOf(" as BrowseCoverMode") >= 0
            })
            if (!importsBrowseCoverMode) {
                var coverModeImportLines = browser.split("\n").filter(function(line) {
                    return line.indexOf("BrowseCoverMode") >= 0
                })
                console.error("QML_TEST_DIAGNOSTIC: browser BrowseCoverMode source lines: " + coverModeImportLines.join(" | "))
            }
            Test.check(importsBrowseCoverMode,
                       "browser imports the tested cover mode helper")
            Test.check(browser.indexOf("BrowseCoverMode.shouldLoad(Config.mopidyBrowseCoverMode") >= 0,
                       "browser uses tested load gating")
            Test.check(browser.indexOf("asynchronous: true") >= 0 && browser.indexOf("cache: true") >= 0,
                       "cover image loading remains asynchronous and cached")
        })

        // Port of test_mopidy_playlist_top_insertion_slot.sh.
        Test.runCase("Mopidy saved playlist top insertion slot", function() {
            var gutter = 4
            var spacing = 2
            var firstRowTop = gutter
            var center = DragReorder.insertionGapCenter(NaN, firstRowTop, spacing, "before")
            var lineY = center - 1
            Test.check(lineY >= 0 && lineY + 2 <= gutter, "top insertion marker is fully inside 4 px gutter")
            Test.same(center, 3, "first insertion slot center")
            Test.same(lineY, 2, "first insertion marker top coordinate")
            var playlist = playlistSource.text()
            Test.check(playlist.indexOf("id: playlistItemsTopInsertionGutter") >= 0, "playlist has dedicated top insertion gutter")
            Test.check(playlist.indexOf("playlistItemsTopInsertionGutter.height") >= 0, "insertion layout uses gutter height")
            Test.check(playlist.indexOf("dropIndicatorHost: playlistItemsView") >= 0, "drop indicator is hosted by playlist ListView")
        })

        Test.finish("audio-mopidy-cover", 3)
    }
}
