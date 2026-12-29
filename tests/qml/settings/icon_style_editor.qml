import QtQuick
import Quickshell
import QtQml
import "../../../"
import "../../../components/settings/groups" as SettingsGroups
import "../lib/TestAssertions.js" as Test

ShellRoot {
    id: root
    property int resetSaveCount: 0
    property var resetProfileValues: ({
        testIcon: "profile-glyph",
        testIconSize: 29,
        testIconColor: "#a6e3a1",
        testIconX: -73,
        testIconY: 91,
        testIconEnabled: false
    })
    property var resetTarget: ({
        testIcon: "custom-glyph",
        testIconSize: 14,
        testIconColor: "#f38ba8",
        testIconX: 12,
        testIconY: -12,
        testIconEnabled: true
    })
    property var resetSettings: ({
        activeProfile: "Test",
        profiles: ({ Test: ({}) }),
        profileDefaults: ({}),
        expandedProfileData: function(name) { return name === "Test" ? root.resetProfileValues : null },
        save: function() { root.resetSaveCount += 1 }
    })

    SettingsGroups.SettingsIconStyleEditor {
        id: resetIconEditor
        x: 0
        y: 108
        width: 520
        sectionLabel: "Reset test"
        targetObject: root.resetTarget
        settingsObject: root.resetSettings
        iconProperty: "testIcon"
        sizeProperty: "testIconSize"
        colorProperty: "testIconColor"
        offsetXProperty: "testIconX"
        offsetYProperty: "testIconY"
        enabledProperty: "testIconEnabled"
        showResetButton: true
        saveOnEdit: true
    }

    SettingsGroups.SettingsIconStyleEditor {
        id: iconEditor
        width: 520
        sectionLabel: "Stop"
        targetObject: Config
        settingsObject: Settings
        iconProperty: "mopidyStopIcon"
        sizeProperty: "mopidyStopIconSize"
        colorProperty: "mopidyControlIconColor"
        offsetXProperty: "mopidyStopIconX"
        offsetYProperty: "mopidyStopIconY"
        enabledProperty: "mopidyShowStopIcon"
        saveOnEdit: false
    }

    SettingsGroups.SettingsIconStyleEditor {
        id: volumeIconEditor
        x: 0
        y: 36
        width: 520
        sectionLabel: "Громкость"
        targetObject: Config
        settingsObject: Settings
        iconProperty: "volumeIcon"
        sizeProperty: "volumeIconSize"
        colorProperty: "volumeIconColor"
        offsetXProperty: "volumeIconX"
        offsetYProperty: "volumeIconY"
        enabledProperty: "volumeIconEnabled"
        saveOnEdit: false
    }

    SettingsGroups.SettingsIconStyleEditor {
        id: volumeMutedIconEditor
        x: 0
        y: 72
        width: 520
        sectionLabel: "Без звука"
        targetObject: Config
        settingsObject: Settings
        iconProperty: "volumeMutedIcon"
        sizeProperty: "volumeMutedIconSize"
        colorProperty: "volumeMutedIconColor"
        offsetXProperty: "volumeMutedIconX"
        offsetYProperty: "volumeMutedIconY"
        enabledProperty: "volumeMutedIconEnabled"
        saveOnEdit: false
    }

    Component.onCompleted: {
        Test.begin()
        Test.runCase("shared icon editor reads role-specific Config values", function() {
            Test.same(String(iconEditor.currentValue("mopidyStopIcon", "")), String(Config.mopidyStopIcon), "glyph reads existing Config key")
            Test.same(Number(iconEditor.currentValue("mopidyStopIconSize", 0)), Number(Config.mopidyStopIconSize), "size reads existing Config key")
            Test.same(String(iconEditor.currentValue("mopidyControlIconColor", "")), String(Config.mopidyControlIconColor), "color reads existing Config key")
            Test.same(iconEditor.currentValue("mopidyShowStopIcon", false), Config.mopidyShowStopIcon, "visibility reads existing Config key")
        })
        Test.runCase("shared icon editor normalizes and writes glyphs", function() {
            Test.same(iconEditor.normalizedIcon("a\nb\tc"), "a b c", "control characters are normalized")
            Test.same(iconEditor.normalizedIcon(""), "", "empty glyph uses the configured fallback")
            Test.same(iconEditor.writeValue("mopidyStopIcon", "test-icon"), true, "write succeeds for a configured property")
            Test.same(Config.mopidyStopIcon, "test-icon", "write updates the existing Config key")
            Test.same(iconEditor.writeValue("", "ignored"), false, "missing optional property is a no-op")
        })
        Test.runCase("shared icon editor refreshes after profile/reset revisions", function() {
            var previous = Settings.textStyleResetRevision
            Config.mopidyStopIcon = "profile-icon"
            Settings.textStyleResetRevision = previous + 1
            Test.same(String(iconEditor.currentValue("mopidyStopIcon", "")), "profile-icon", "current value is refreshed after Reset/profile revision")
            Test.check(iconEditor.externalValueRevision.indexOf(String(previous + 1)) >= 0, "external revision token changed")
        })
        Test.runCase("signed icon offsets preserve negative values and exact zero", function() {
            var previousSize = Config.fontSize
            var previousScale = Config.fontScale
            Config.fontSize = 12
            Config.fontScale = 100
            Test.same(Config.uiFontOffset(-73), -73, "negative offset remains negative and is not clamped")
            Test.same(Config.uiFontOffset(91), 91, "positive offset remains positive and is not clamped")
            Test.same(Config.uiFontOffset(0), 0, "zero offset does not fall back to a positive font size")
            Config.fontSize = previousSize
            Config.fontScale = previousScale
        })
        Test.runCase("one icon Reset restores only that icon to active-profile values", function() {
            Test.same(resetIconEditor.canResetStyle, true, "Reset is available when an active profile exists")
            Test.same(resetIconEditor.resetIconStyle(), true, "per-icon Reset succeeds")
            Test.same(resetTarget.testIcon, "profile-glyph", "Glyph returns to active-profile value")
            Test.same(resetTarget.testIconSize, 29, "size returns to active-profile value")
            Test.same(resetTarget.testIconColor, "#a6e3a1", "color returns to active-profile value")
            Test.same(resetTarget.testIconX, -73, "negative X returns without clamping")
            Test.same(resetTarget.testIconY, 91, "positive Y returns without clamping")
            Test.same(resetTarget.testIconEnabled, false, "visibility returns to active-profile value")
            Test.same(root.resetSaveCount, 1, "the active profile is saved once after the reset")
        })
        Test.runCase("Volume normal and muted icon styles expose all independent fields", function() {
            var normal = ["volumeIcon", "volumeIconSize", "volumeIconColor", "volumeIconX", "volumeIconY", "volumeIconEnabled"]
            var muted = ["volumeMutedIcon", "volumeMutedIconSize", "volumeMutedIconColor", "volumeMutedIconX", "volumeMutedIconY", "volumeMutedIconEnabled"]
            for (var i = 0; i < normal.length; ++i)
                Test.same(volumeIconEditor.currentValue(normal[i], null), Config[normal[i]], "normal icon field " + normal[i] + " is bound")
            for (var j = 0; j < muted.length; ++j)
                Test.same(volumeMutedIconEditor.currentValue(muted[j], null), Config[muted[j]], "muted icon field " + muted[j] + " is bound")
        })
        Test.finish("settings-icon-style-editor", 6)
    }
}
