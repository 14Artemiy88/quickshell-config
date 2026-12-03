import Quickshell
import QtQml
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsThemes.js" as Themes
import "../../../js/settings/SettingsThemeManager.js" as ThemeManager
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        var colorNames = ["baseColor", "accent", "text", "settingsBorder"]
        function clone(value) { return JSON.parse(JSON.stringify(value)) }
        function merged(baseValue, values) { return Object.assign(clone(baseValue), values) }
        var defaultPalette = Themes.palette("14 Theme", ({}))
        var customPalette = clone(defaultPalette)
        customPalette.baseColor = "#123456"
        customPalette.accent = "#234567"
        customPalette.text = "#345678"
        customPalette.settingsBorder = "#456789"
        var base = {
            activeTheme: "14 Theme", colors: ({}), launcherItemRadius: 10,
            geometry: { launcher: [-999999, -999999, 720, 640] },
            moduleFrames: { launcher: true }, moduleBackgrounds: { launcher: true }, moduleMonitors: ({})
        }
        for (var i = 0; i < colorNames.length; ++i) base.colors[colorNames[i]] = defaultPalette[colorNames[i]]
        function paletteColors(palette) {
            var result = ({})
            for (var i = 0; i < colorNames.length; ++i) result[colorNames[i]] = palette[colorNames[i]]
            return result
        }
        var config = paletteColors(customPalette)
        function makeOwner(customThemes, currentConfig) {
            var owner = {
                profileDefaults: clone(base), profileStorageFormat: "sparse-v1", profiles: ({}), profileList: [],
                activeProfile: "", activeTheme: "Work Palette", customThemes: clone(customThemes), colorNames: colorNames,
                themeDraft: clone(customPalette), themeDraftSource: "Work Palette", themeDraftRevision: 0,
                themeStateRevision: 0, snapshot: merged(base, { activeTheme: "Work Palette", colors: paletteColors(customPalette) }),
                config: currentConfig, saveCount: 0,
                snapshotObject: function() {
                    var result = clone(this.snapshot)
                    result.activeTheme = this.activeTheme
                    result.colors = paletteColors(this.config)
                    return result
                },
                applyObject: function(value) {
                    this.snapshot = clone(value)
                    this.activeTheme = String(value.activeTheme || "14 Theme")
                    for (var i = 0; i < colorNames.length; ++i) {
                        var key = colorNames[i]
                        if (value.colors && value.colors[key] !== undefined) this.config[key] = value.colors[key]
                    }
                },
                save: function() { this.saveCount++ },
                rebuildProfileList: function() { this.profileList = Object.keys(this.profiles).sort() },
                expandedProfileData: function(name) { return Profiles.expandedProfileByName(this, name) }
            }
            return owner
        }

        Test.runCase("repeated rename and save cycles keep profile references and palette values stable", function() {
            var currentConfig = paletteColors(customPalette)
            var owner = makeOwner({ "Work Palette": customPalette }, currentConfig)
            Test.same(Profiles.saveProfile(owner, "Visual work"), true, "initial profile save succeeds")
            Test.same(ThemeManager.renameCustomTheme(owner, Themes, currentConfig, "Work Palette", "Work Palette v2"), true, "first theme rename succeeds")
            Test.same(owner.expandedProfileData("Visual work").activeTheme, "Work Palette v2", "profile follows first rename")
            Test.deepSame(colorNames.map(function(key) { return currentConfig[key] }), colorNames.map(function(key) { return customPalette[key] }), "palette remains unchanged after first rename")
            Test.same(ThemeManager.renameCustomTheme(owner, Themes, currentConfig, "Work Palette v2", "Work Palette final"), true, "second theme rename succeeds")
            Test.same(owner.expandedProfileData("Visual work").activeTheme, "Work Palette final", "profile follows second rename")
            Test.same(Profiles.saveProfile(owner, "Visual work"), true, "profile can be saved after repeated renames")
            Test.same(ThemeManager.isCurrentThemeModified(owner, Themes, colorNames, currentConfig), false, "renamed palette remains unmodified")

            Test.same(ThemeManager.deleteCustomTheme(owner, Themes, currentConfig, "Work Palette final"), true, "active custom palette deletes")
            Test.same(owner.activeTheme, "14 Theme", "active theme falls back to default name")
            Test.deepSame(colorNames.map(function(key) { return currentConfig[key] }), colorNames.map(function(key) { return customPalette[key] }), "active custom colors survive deletion")
            Test.same(ThemeManager.isCurrentThemeModified(owner, Themes, colorNames, currentConfig), true, "fallback is marked Changed when colors do not match")
            var firstSnapshot = owner.expandedProfileData("Visual work")
            Test.same(firstSnapshot.activeTheme, "14 Theme", "saved profile reference falls back")
            Test.deepSame(colorNames.map(function(key) { return firstSnapshot.colors[key] }), colorNames.map(function(key) { return customPalette[key] }), "saved profile keeps its custom colors")

            for (var cycle = 0; cycle < 3; ++cycle) {
                Test.same(Profiles.saveProfile(owner, "Visual work"), true, "profile save cycle " + (cycle + 1))
                Test.same(ThemeManager.applyTheme(owner, Themes, currentConfig, cycle % 2 ? "Dracula" : "Nord"), true, "built-in theme switch " + (cycle + 1))
                Test.same(ThemeManager.isCurrentThemeModified(owner, Themes, colorNames, currentConfig), false, "built-in theme is clean " + (cycle + 1))
                Test.same(Profiles.loadProfile(owner, "Visual work"), true, "profile load cycle " + (cycle + 1))
                Test.same(owner.activeTheme, "14 Theme", "profile theme name remains valid " + (cycle + 1))
                Test.deepSame(colorNames.map(function(key) { return currentConfig[key] }), colorNames.map(function(key) { return customPalette[key] }), "profile colors survive cycle " + (cycle + 1))
                Test.same(ThemeManager.isCurrentThemeModified(owner, Themes, colorNames, currentConfig), true, "Changed state remains consistent " + (cycle + 1))
            }
            var stable = owner.expandedProfileData("Visual work")
            Test.same(Profiles.saveProfile(owner, "Visual work"), true, "idempotent profile save succeeds")
            Test.deepSame(owner.expandedProfileData("Visual work"), stable, "saving without changes is idempotent")
        })

        Test.runCase("deleting an exact duplicate palette resolves the live and saved theme reference", function() {
            var dracula = clone(Themes.palette("Dracula", ({})))
            var exactColors = paletteColors(dracula)
            var exactConfig = clone(exactColors)
            var exactOwner = {
                profileDefaults: clone(base), profileStorageFormat: "sparse-v1", profiles: ({}), profileList: [],
                activeProfile: "", activeTheme: "Dracula Copy", customThemes: { "Dracula Copy": dracula }, colorNames: colorNames,
                themeDraft: clone(dracula), themeDraftSource: "Dracula Copy", themeDraftRevision: 0,
                themeStateRevision: 0, snapshot: merged(base, { activeTheme: "Dracula Copy", colors: clone(exactColors) }),
                snapshotObject: function() {
                    var result = clone(this.snapshot)
                    result.activeTheme = this.activeTheme
                    result.colors = clone(exactConfig)
                    return result
                },
                applyObject: function(value) {
                    this.snapshot = clone(value)
                    this.activeTheme = String(value.activeTheme || "14 Theme")
                    for (var i = 0; i < colorNames.length; ++i) {
                        var key = colorNames[i]
                        if (value.colors && value.colors[key] !== undefined) exactConfig[key] = value.colors[key]
                    }
                },
                save: function() {},
                rebuildProfileList: function() { this.profileList = Object.keys(this.profiles).sort() }
            }
            Test.same(Profiles.saveProfile(exactOwner, "Equivalent"), true, "profile with exact duplicate palette saves")
            Test.same(ThemeManager.deleteCustomTheme(exactOwner, Themes, exactConfig, "Dracula Copy"), true, "duplicate custom palette deletes")
            Test.same(exactOwner.activeTheme, "Dracula", "exact matching built-in theme is selected")
            Test.deepSame(colorNames.map(function(key) { return exactConfig[key] }), colorNames.map(function(key) { return dracula[key] }), "matching palette colors remain unchanged")
            Test.same(ThemeManager.isCurrentThemeModified(exactOwner, Themes, colorNames, exactConfig), false, "resolved built-in theme remains clean")
            Test.same(Profiles.expandedProfileByName(exactOwner, "Equivalent").activeTheme, "Dracula", "saved profile reference follows exact match")
        })

        Test.finish("settings-profile-theme-repeated-lifecycle", 2)
    }
}
