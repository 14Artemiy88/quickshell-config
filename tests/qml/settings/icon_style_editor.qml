import QtQuick
import Quickshell
import QtQml
import "../../../"
import "../../../components/settings/groups" as SettingsGroups
import "../lib/TestAssertions.js" as Test

ShellRoot {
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
        Test.runCase("Volume normal and muted icon styles expose all independent fields", function() {
            var normal = ["volumeIcon", "volumeIconSize", "volumeIconColor", "volumeIconX", "volumeIconY", "volumeIconEnabled"]
            var muted = ["volumeMutedIcon", "volumeMutedIconSize", "volumeMutedIconColor", "volumeMutedIconX", "volumeMutedIconY", "volumeMutedIconEnabled"]
            for (var i = 0; i < normal.length; ++i)
                Test.same(volumeIconEditor.currentValue(normal[i], null), Config[normal[i]], "normal icon field " + normal[i] + " is bound")
            for (var j = 0; j < muted.length; ++j)
                Test.same(volumeMutedIconEditor.currentValue(muted[j], null), Config[muted[j]], "muted icon field " + muted[j] + " is bound")
        })
        Test.finish("settings-icon-style-editor", 4)
    }
}
