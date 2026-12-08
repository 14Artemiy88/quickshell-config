import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/mopidy/TrackArtistGapGeometry.js" as TrackArtistGapGeometry
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../../../js/settings/SettingsApplyTimerPlayer.js" as SettingsApplyTimerPlayer
import "../../../js/settings/SettingsPersistence.js" as SettingsPersistence
import "../../../js/settings/SettingsResets.js" as SettingsResets
import "../../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: configFile; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaultsFile; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: applyFile; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyTimerPlayer.js"); blockLoading: true; printErrors: false }
    FileView { id: persistenceFile; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: schemaFile; path: Qt.resolvedUrl("../../../js/settings/SettingsSchema.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsFile; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: scopesFile; path: Qt.resolvedUrl("../../../js/settings/SettingsSubTabScopes.js"); blockLoading: true; printErrors: false }
    FileView { id: settingsFile; path: Qt.resolvedUrl("../../../components/settings/sections/mopidy/SettingsMopidyTimeSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: rowFile; path: Qt.resolvedUrl("../../../components/mopidy/MopidyQueueTrackRow.qml"); blockLoading: true; printErrors: false }
    FileView { id: geometryFile; path: Qt.resolvedUrl("../../../js/mopidy/TrackArtistGapGeometry.js"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("legacy full profiles restore the built-in zero gap while sparse profiles inherit it", function() {
            var legacy = SettingsSchema.normalizeProfile({}, false)
            var sparse = SettingsSchema.normalizeProfile({}, true)
            Test.same(legacy.mopidyTrackArtistGap, 0,
                      "legacy full-profile normalization inserts the built-in zero gap")
            Test.check(!Object.prototype.hasOwnProperty.call(sparse, "mopidyTrackArtistGap"),
                       "sparse profile omits the inherited gap")
            Test.same(SettingsSchema.normalizeProfile({ mopidyTrackArtistGap: 5 }, false).mopidyTrackArtistGap, 5,
                      "explicit full-profile gap survives normalization")
            Test.same(SettingsSchema.normalizeProfile({ mopidyTrackArtistGap: "invalid" }, false).mopidyTrackArtistGap, 0,
                      "invalid legacy full-profile gap falls back to zero")
            Test.check(!Object.prototype.hasOwnProperty.call(
                           SettingsSchema.normalizeProfile({ mopidyTrackArtistGap: "invalid" }, true),
                           "mopidyTrackArtistGap"),
                       "invalid sparse gap is omitted instead of overriding the inherited baseline")
        })

        Test.runCase("Settings apply clamps values and persistence snapshots the normalized key", function() {
            var config = { mopidyTrackArtistGap: 2, mopidyTrackArtistDisplayMode: "two-lines" }
            SettingsApplyTimerPlayer.apply(config, { mopidyTrackArtistGap: 99 }, false)
            Test.same(config.mopidyTrackArtistGap, 8, "Settings apply clamps above the supported maximum")
            SettingsApplyTimerPlayer.apply(config, { mopidyTrackArtistGap: -4 }, false)
            Test.same(config.mopidyTrackArtistGap, 0, "Settings apply clamps negative gaps to zero")
            SettingsApplyTimerPlayer.apply(config, { mopidyTrackArtistGap: "invalid" }, false)
            Test.same(config.mopidyTrackArtistGap, 0, "invalid Settings input falls back to zero")
            SettingsApplyTimerPlayer.apply(config, { mopidyTrackArtistGap: 4.6 }, false)
            Test.same(config.mopidyTrackArtistGap, 5, "Settings apply rounds valid fractional input to an integer")
            var snapshot = SettingsPersistence.snapshotObject(
                        { moduleNames: [], colorNames: [], weatherToken: "" }, config)
            Test.same(snapshot.mopidyTrackArtistGap, 5,
                      "the saved Settings snapshot contains the live artist gap")
        })

        Test.runCase("production row geometry preserves the exact gap across supported row heights", function() {
            var rowHeights = [30, 38, 48, 80]
            var gaps = [0, 2, 4, 8]
            for (var rowIndex = 0; rowIndex < rowHeights.length; ++rowIndex) {
                var rowHeight = rowHeights[rowIndex]
                var baseY = TrackArtistGapGeometry.baseSplitY(rowHeight)
                for (var gapIndex = 0; gapIndex < gaps.length; ++gapIndex) {
                    var gap = gaps[gapIndex]
                    var artistY = TrackArtistGapGeometry.artistLineY(baseY, gap)
                    var titleHeight = TrackArtistGapGeometry.titleHeight(artistY, gap, 1)
                    var artistHeight = TrackArtistGapGeometry.artistLineHeight(rowHeight, baseY, gap)
                    Test.same(artistY, baseY + Math.ceil(gap / 2),
                              "artist line starts after the rounded half-gap")
                    Test.same(artistY - titleHeight, gap,
                              "title and artist rows retain the configured blank space")
                    Test.same(titleHeight + gap + artistHeight, rowHeight,
                              "title, gap and artist heights exactly fill the queue row")
                    Test.check(titleHeight >= 1 && artistHeight >= 1,
                               "both text areas remain visible at the minimum row height")
                }
            }
            Test.same(TrackArtistGapGeometry.normalizedGap(99), 8,
                      "row geometry clamps values above eight pixels")
            Test.same(TrackArtistGapGeometry.normalizedGap(-4), 0,
                      "row geometry clamps negative values to zero")
            Test.same(TrackArtistGapGeometry.normalizedGap("invalid"), 0,
                      "row geometry treats non-numeric values as zero")
            Test.same(TrackArtistGapGeometry.titleHeight(30, 8, 0), 30,
                      "collapsed artist line restores the full title height")
        })

        Test.runCase("Mopidy Reset and subtab dirty scope include the artist gap", function() {
            var saved = 0
            var owner = {
                activeProfile: "work",
                profiles: ({ work: { mopidyTrackArtistGap: 7 } }),
                save: function() { saved++ },
                resetUnavailable: function() {}
            }
            var config = { mopidyTrackArtistGap: 2 }
            SettingsResets.resetMopidySettings(owner, config)
            Test.same(config.mopidyTrackArtistGap, 7,
                      "Mopidy Reset restores the selected profile's artist gap")
            Test.same(saved, 1, "Mopidy Reset persists the restored scope")
            var scope = SettingsSubTabScopes.changeSpec("mopidy", 1)
            Test.check(scope && scope.prefixes.indexOf("mopidyTrack") >= 0,
                       "Mopidy track/artist subtab tracks the gap through its key prefix")
            Test.check(scope && scope.prefixes.indexOf("mopidyArtist") >= 0,
                       "the same subtab keeps artist typography in its dirty scope")
        })

        Test.runCase("Config, Settings controls and queue row use the shared production geometry", function() {
            var config = configFile.text()
            var defaults = defaultsFile.text()
            var apply = applyFile.text()
            var persistence = persistenceFile.text()
            var schema = schemaFile.text()
            var resets = resetsFile.text()
            var scopes = scopesFile.text()
            var settings = settingsFile.text()
            var row = rowFile.text()
            var geometry = geometryFile.text()
            Test.check(config.indexOf("property int mopidyTrackArtistGap: SettingsDefaults.value(\"mopidyTrackArtistGap\")") >= 0,
                       "runtime Config exposes the built-in gap")
            Test.check(defaults.indexOf("mopidyTrackArtistGap: 0") >= 0,
                       "Settings defaults expose the built-in gap")
            Test.check(apply.indexOf("Config.mopidyTrackArtistGap = Math.max(0, Math.min(8, Math.round(Number(o.mopidyTrackArtistGap) || 0)))") >= 0,
                       "Settings apply owns the eight-pixel clamp")
            Test.check(persistence.indexOf("mopidyTrackArtistGap: config.mopidyTrackArtistGap") >= 0,
                       "profile snapshots persist the gap")
            Test.check(schema.indexOf("p.mopidyTrackArtistGap = Math.max(0, Math.min(8, Math.round(mopidyTrackArtistGap)))") >= 0,
                       "profile schema normalizes the stored value")
            Test.check(resets.indexOf('"mopidyTrackArtistGap"') >= 0,
                       "Mopidy Reset includes the gap key")
            Test.check(scopes.indexOf('prefixes: ["mopidyTrack", "mopidyArtist"') >= 0,
                       "the visible subtab's production dirty scope includes track and artist keys")
            Test.check(settings.indexOf('targetProperty: "mopidyTrackArtistGap"') >= 0
                       && settings.indexOf("minimum: 0; maximum: 8; step: 1") >= 0,
                       "Settings exposes the bounded gap control")
            Test.check(settings.indexOf('changeKeys: ({ keys: ["mopidyArtistBold", "mopidyArtistItalic", "mopidyTrackArtistDisplayMode", "mopidyTrackArtistGap"') >= 0,
                       "the SettingsGroup dirty-state contract includes the gap")
            Test.check(settings.indexOf('visible: Config.mopidyTrackArtistDisplayMode === "two-lines"') >= 0,
                       "gap control is visible only in two-line mode")
            // The component import directive is checked against the raw source by the audio component contract suite;
            // FileView.text() is not used for import-directive inspection in this runtime.
            Test.check(row.indexOf("readonly property real artistLineY: TrackArtistGapGeometry.artistLineY(") >= 0,
                       "queue row obtains the artist-line Y coordinate from the production helper")
            Test.check(row.indexOf("readonly property real artistLineHeight: TrackArtistGapGeometry.artistLineHeight(") >= 0,
                       "queue row obtains the artist-line height from the production helper")
            Test.check(row.indexOf("TrackArtistGapGeometry.titleHeight(artistLineMorph.geometryY") >= 0,
                       "title height uses the same helper during the morph")
            Test.check(geometry.indexOf("function normalizedGap(value)") >= 0
                       && geometry.indexOf("function artistLineY(baseY, gap)") >= 0,
                       "the shared helper exports the clamp and row split functions")
        })

        Test.finish("audio-mopidy-track-artist-gap-setting", 5)
    }
}
