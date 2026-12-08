import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/volumes/VolumeLayout.js" as VolumeLayout
import "../../../js/AnimationCurves.js" as AnimationCurves
import "../../../js/settings/SettingsApplyBehaviour.js" as SettingsApplyBehaviour
import "../../../js/settings/SettingsApplySystemVisual.js" as SettingsApplySystemVisual
import "../../../js/settings/SettingsApplyTimerPlayer.js" as SettingsApplyTimerPlayer
import "../../../js/settings/SettingsProfiles.js" as SettingsProfiles
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: volumeWidget; path: Qt.resolvedUrl("../../../components/Volumes.qml"); blockLoading: true; printErrors: false }
    FileView { id: volumeSettings; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsVolumeSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerWidget; path: Qt.resolvedUrl("../../../components/Player.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerSettings; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsPlayerSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: persistence; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_volume_adaptive_presentation.sh.
        Test.runCase("Volume adaptive presentation derives compact regular and wide values", function() {
            Test.same(VolumeLayout.presentationScale("compact"), 0.9, "compact type scale")
            Test.same(VolumeLayout.presentationScale("regular"), 1, "regular type scale")
            Test.same(VolumeLayout.presentationScale("wide"), 1.12, "wide type scale")
            Test.same(VolumeLayout.verticalPadding("compact", 12), 9, "compact vertical padding")
            Test.same(VolumeLayout.verticalPadding("regular", 12), 12, "regular vertical padding")
            Test.same(VolumeLayout.verticalPadding("compact", 0), 0, "zero padding remains zero")
            Test.same(VolumeLayout.mainTrackWidth("regular", 275, 12, 25, 220), 220, "regular default track width")
            Test.same(VolumeLayout.mainTrackWidth("compact", 260, 12, 25, 220), 211, "compact available width")
            Test.same(VolumeLayout.mainTrackWidth("compact", 220, 12, 25, 220), 171, "narrow compact width")
            Test.same(VolumeLayout.mainTrackWidth("regular", 419, 12, 25, 220), 220, "regular boundary")
            Test.same(VolumeLayout.mainTrackWidth("wide", 420, 12, 25, 220), 220, "wide growth begins continuously")
            Test.same(VolumeLayout.mainTrackWidth("wide", 600, 12, 25, 220), 283, "wide growth after breakpoint")
            Test.same(VolumeLayout.trackHeight("compact", 8), 7, "compact track height")
            Test.same(VolumeLayout.trackHeight("regular", 8), 8, "regular track height")
            Test.same(VolumeLayout.trackHeight("wide", 8), 9, "wide track height")
            Test.same(VolumeLayout.streamRowHeight("compact", 20, 7), 19, "compact stream row")
            Test.same(VolumeLayout.streamRowHeight("regular", 20, 8), 20, "regular stream row")
            Test.same(VolumeLayout.streamRowHeight("wide", 20, 9), 22, "wide stream row")
            Test.same(VolumeLayout.streamListSpacing("compact"), 5, "compact list spacing")
            Test.same(VolumeLayout.streamListSpacing("regular"), 7, "regular list spacing")
            Test.same(VolumeLayout.streamListSpacing("wide"), 9, "wide list spacing")
            var qml = volumeWidget.text()
            Test.check(qml.indexOf("VolumeLayout.presentationScale(root.presentationMode)") >= 0 && qml.indexOf("VolumeLayout.mainTrackWidth(") >= 0,
                       "widget uses shared adaptive layout calculations")
            var savedKeys = ["volumeHorizontalPadding", "volumeVerticalPadding", "volumeMainTrackWidth", "volumeMainTrackHeight", "volumeStreamTrackHeight", "volumeStreamLabelFontSize", "volumeStreamLabelX", "volumeStreamLabelY"]
            for (var i = 0; i < savedKeys.length; ++i)
                Test.check(qml.indexOf("Config." + savedKeys[i] + " =") < 0,
                           "derived responsive value does not write saved preference " + savedKeys[i])
        })

        // Port of test_volume_streams_hidden_compact_height.sh.
        Test.runCase("collapsed or empty Volume streams do not reserve list height", function() {
            Test.same(VolumeLayout.adaptiveHeight(false, 3, 34, 8, 80, 120, 300), 34,
                      "collapsed list keeps only main control height")
            Test.same(VolumeLayout.adaptiveHeight(true, 0, 34, 8, 80, 120, 300), 34,
                      "expanded state with no streams keeps compact height")
            Test.same(VolumeLayout.adaptiveHeight(true, 3, 34, 8, 80, 120, 300), 122,
                      "visible streams include gap and content height")
            Test.same(VolumeLayout.adaptiveHeight(true, 3, 34, 8, 80, 160, 300), 160,
                      "visible stream list honors minimum height")
            Test.same(VolumeLayout.adaptiveHeight(true, 3, 34, 8, 180, 120, 100), 100,
                      "expanded layout respects maximum height")
            Test.check(volumeWidget.text().indexOf("VolumeLayout.adaptiveHeight(") >= 0,
                       "Volumes binds the shared height model")
        })

        // Port of test_volume_animation_settings.sh.
        Test.runCase("Volume animation legacy and current profile values remain independent", function() {
            var legacyConfig = { normalizeAnimationProfile: AnimationCurves.normalizeProfile }
            SettingsApplyBehaviour.apply(legacyConfig, { animationVolumeStreamsVisibilityStyle: "none" })
            Test.same(legacyConfig.animationVolumeMorphProfile, "none", "legacy none migrates to morph profile")
            Test.same(legacyConfig.animationVolumeStreamsVisibilityStyle, "fade", "directional style remains valid")
            var currentConfig = { normalizeAnimationProfile: AnimationCurves.normalizeProfile }
            SettingsApplyBehaviour.apply(currentConfig, { animationVolumeStreamsVisibilityStyle: "slideLeft", animationVolumeMorphProfile: "spatial" })
            Test.same(currentConfig.animationVolumeMorphProfile, "ease-out", "current custom profile normalizes")
            Test.same(currentConfig.animationVolumeStreamsVisibilityStyle, "slideLeft", "current directional value survives")
            Test.check(volumeSettings.text().indexOf("Config.animationVolumeMorphProfile") >= 0,
                       "Volume animation editor exposes the independent morph profile")
            Test.check(volumeWidget.text().indexOf("Config.animationBezierCurve(Config.animationVolumeMorphProfile") >= 0,
                       "Volume transition uses the saved morph curve")
        })

        // Port of test_volume_stream_font_override.sh.
        Test.runCase("Volume stream label font is normalized and integrated", function() {
            var config = {}
            SettingsApplySystemVisual.apply(config, { volumeStreamLabelFont: "  Stream\nLabel\tFont  " })
            Test.same(config.volumeStreamLabelFont, "Stream Label Font", "font family flattens control whitespace")
            SettingsApplySystemVisual.apply(config, { volumeStreamLabelFont: "x".repeat(200) })
            Test.same(config.volumeStreamLabelFont.length, 128, "font family is bounded")
            SettingsApplySystemVisual.apply(config, { volumeStreamLabelFont: null })
            Test.same(config.volumeStreamLabelFont, "", "invalid font override restores inherited family")
            SettingsApplySystemVisual.apply(config, { volumeStreamLabelColor: "#AABBCC", volumeStreamLabelX: 12, volumeStreamLabelY: -4 })
            Test.same(config.volumeStreamLabelColor, "#AABBCC", "optional text color override restores")
            Test.same(config.volumeStreamLabelX, 12, "text X offset restores")
            Test.same(config.volumeStreamLabelY, -4, "text Y offset restores")
            Test.same(SettingsProfiles.profileSavePathMatches({}, "volume", null, ["volumeStreamLabelFont"]), true,
                      "font participates in Volume page Save scope")
            Test.same(SettingsProfiles.modulePathMatches(["volumeStreamLabelFont"], "volumes"), true,
                      "font participates in Volume module reset scope")
            Test.check(volumeWidget.text().indexOf("Config.resolveFontFamily(Config.volumeStreamLabelFont)") >= 0,
                       "stream labels use the optional font override")
            Test.check(volumeSettings.text().indexOf('fontFamilyProperty: "volumeStreamLabelFont"') >= 0
                       && volumeSettings.text().indexOf('fontSizeProperty: "volumeStreamLabelFontSize"') >= 0
                       && volumeSettings.text().indexOf('colorProperty: "volumeStreamLabelColor"') >= 0
                       && volumeSettings.text().indexOf('offsetXProperty: "volumeStreamLabelX"') >= 0
                       && volumeSettings.text().indexOf('offsetYProperty: "volumeStreamLabelY"') >= 0,
                       "Settings exposes all five shared stream label fields")
        })

        // Port of test_player_time_font_persistence_roundtrip.sh.
        Test.runCase("Player time font restores without empty legacy values erasing it", function() {
            var config = { playerTimeFont: "Ubuntu Mono Nerd Font", playerTimeFontSize: 11 }
            SettingsApplyTimerPlayer.apply(config, { playerTimeFont: "Inter", playerTimeFontSize: 17 }, false)
            Test.same(config.playerTimeFont, "Inter", "persisted font restores")
            Test.same(config.playerTimeFontSize, 17, "numeric time settings restore")
            SettingsApplyTimerPlayer.apply(config, { playerTimeFont: "  Noto Sans Mono  " }, false)
            Test.same(config.playerTimeFont, "Noto Sans Mono", "font is trimmed")
            SettingsApplyTimerPlayer.apply(config, { playerTimeFont: "   " }, false)
            Test.same(config.playerTimeFont, "Noto Sans Mono", "empty legacy font preserves current value")
            Test.same(SettingsProfiles.modulePathMatches(["playerTimeFont"], "player"), true,
                      "Player module scope includes time font")
            Test.check(persistence.text().indexOf("playerTimeFont: config.playerTimeFont") >= 0,
                       "Player time font is persisted")
            Test.check(playerSettings.text().indexOf('targetProperty: "playerTimeFont"') >= 0,
                       "Player Settings exposes its time font")
        })

        Test.finish("audio-volume-adaptive-presentation", 5)
    }
}
