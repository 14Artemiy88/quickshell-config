import Quickshell
import QtQml
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../../../js/settings/SettingsThemes.js" as Themes
import "../../../js/settings/SettingsThemeManager.js" as ThemeManager
import "../../../js/settings/SettingsResets.js" as Resets
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        var colorNames = ["baseColor", "accent", "text", "settingsBorder"]
        function clone(value) { return JSON.parse(JSON.stringify(value)) }
        function merged(base, values) { return Object.assign(clone(base), values) }
        var builtin = Themes.palette("14 Theme", ({}))
        function fullColors(palette) {
            var result = ({})
            for (var i = 0; i < colorNames.length; ++i) {
                var key = colorNames[i]
                result[key] = String(palette[key])
            }
            return result
        }
        function makeOwner(customThemes) {
            var base = {
                activeTheme: "14 Theme", colors: fullColors(builtin),
                launcherEnabled: true, launcherWidth: 720, launcherHeight: 640,
                launcherItemHeight: 52, launcherItemRadius: 11, launcherRadius: 16,
                launcherBackdropOpacity: 0.55, launcherTitleY: 0,
                launcherTitleColor: "#ffffff", launcherBackground: "#e6000000",
                launcherCrossSearchProjects: true, launcherCrossSearchRunHistory: true,
                launcherProjects: [], geometry: { launcher: [-999999, -999999, 720, 640] },
                moduleFrames: { launcher: true }, moduleBackgrounds: { launcher: true }, moduleMonitors: ({})
            }
            var config = fullColors(builtin)
            var owner = {
                profileDefaults: clone(base), profileStorageFormat: "sparse-v1",
                profiles: ({}), profileList: [], activeProfile: "", activeTheme: "14 Theme",
                customThemes: clone(customThemes || ({})), colorNames: colorNames,
                themeDraft: ({}), themeDraftSource: "14 Theme", themeDraftRevision: 0,
                themeStateRevision: 0, snapshot: clone(base), saveCount: 0, config: config,
                geometry: clone(base.geometry), moduleFrames: clone(base.moduleFrames),
                moduleBackgrounds: clone(base.moduleBackgrounds), moduleMonitors: ({}),
                defaultGeometry: { launcher: [-999999, -999999, 720, 640] },
                resetUnavailable: function() {},
                snapshotObject: function() { return clone(this.snapshot) },
                applyObject: function(value) {
                    this.snapshot = clone(value)
                    this.activeTheme = String(value.activeTheme || "14 Theme")
                    if (value.colors) {
                        for (var i = 0; i < colorNames.length; ++i) {
                            var key = colorNames[i]
                            if (value.colors[key] !== undefined) this.config[key] = value.colors[key]
                        }
                    }
                },
                save: function() { this.saveCount++ },
                rebuildProfileList: function() { this.profileList = Object.keys(this.profiles).sort() },
                expandedProfileData: function(name) { return Profiles.expandedProfileByName(this, name) }
            }
            return owner
        }

        Test.runCase("profile round-trip preserves launcher appearance and module state", function() {
            var owner = makeOwner(({}))
            owner.snapshot = merged(owner.snapshot, {
                activeTheme: "Dracula", colors: fullColors(Themes.palette("Dracula", ({}))),
                launcherEnabled: false, launcherWidth: 913, launcherHeight: 777, launcherItemHeight: 61,
                launcherItemRadius: 27, launcherRadius: 23, launcherBackdropOpacity: 0.72,
                launcherTitleY: -17, launcherTitleColor: "#123456", launcherBackground: "#aa112233",
                launcherCrossSearchProjects: false, launcherCrossSearchRunHistory: false,
                launcherProjects: [{ name: "orders", path: "/tmp/orders", ide: "code" }],
                geometry: { launcher: [234, 156, 913, 777] },
                moduleFrames: { launcher: false }, moduleBackgrounds: { launcher: false },
                moduleMonitors: { launcher: "DP-1" }
            })
            Test.same(Profiles.saveProfile(owner, "Profile A"), true, "profile save succeeds")
            owner.snapshot = clone(owner.profileDefaults)
            owner.snapshot.launcherItemRadius = 2
            Test.same(Profiles.loadProfile(owner, "Profile A"), true, "profile load succeeds")
            var loaded = owner.snapshot
            var expanded = owner.expandedProfileData("Profile A")
            var keys = ["launcherEnabled", "launcherWidth", "launcherHeight", "launcherItemHeight", "launcherItemRadius",
                        "launcherRadius", "launcherBackdropOpacity", "launcherTitleY", "launcherTitleColor",
                        "launcherBackground", "launcherCrossSearchProjects", "launcherCrossSearchRunHistory"]
            for (var i = 0; i < keys.length; ++i)
                Test.same(loaded[keys[i]], expanded[keys[i]], keys[i] + " survives profile round-trip")
            Test.same(loaded.launcherItemRadius, 27, "item radius is restored")
            Test.same(loaded.launcherTitleY, -17, "title position is restored")
            Test.same(loaded.launcherTitleColor, "#123456", "title color is restored")
            Test.deepSame(loaded.geometry.launcher, [234, 156, 913, 777], "launcher geometry is restored")
            Test.same(loaded.moduleFrames.launcher, false, "launcher frame flag is restored")
            Test.same(loaded.moduleBackgrounds.launcher, false, "launcher background flag is restored")
            Test.same(loaded.moduleMonitors.launcher, "DP-1", "launcher monitor is restored")
            Test.deepSame(loaded.launcherProjects, [{ name: "orders", path: "/tmp/orders", ide: "code" }], "launcher projects are restored")
        })

        Test.runCase("launcher reset reapplies the complete saved profile surface", function() {
            var owner = makeOwner(({}))
            owner.snapshot = merged(owner.profileDefaults, { launcherEnabled: false, launcherWidth: 913, launcherHeight: 777,
                launcherItemHeight: 61, launcherItemRadius: 27, launcherRadius: 23, launcherBackdropOpacity: 0.72,
                launcherTitleY: -17, launcherTitleColor: "#123456", launcherBackground: "#aa112233",
                launcherCrossSearchProjects: false, launcherCrossSearchRunHistory: false,
                geometry: { launcher: [234, 156, 913, 777] },
                moduleFrames: { launcher: false }, moduleBackgrounds: { launcher: false },
                moduleMonitors: { launcher: "DP-1" }
            })
            Test.same(Profiles.saveProfile(owner, "Profile A"), true, "profile containing launcher settings saves")
            var resetConfig = {
                launcherEnabled: true, launcherWidth: 500, launcherHeight: 400, launcherItemHeight: 36,
                launcherItemRadius: 0, launcherRadius: 0, launcherBackdropOpacity: 0,
                launcherTitleY: 0, launcherTitleColor: "#ffffff", launcherBackground: "#00000000",
                launcherCrossSearchProjects: true, launcherCrossSearchRunHistory: true,
                launcherProjects: [], launcherTitleText: "OTHER", launcherTitleFont: "", launcherTitleFontSize: 10,
                launcherTitleLetterSpacing: 0, launcherTitleBold: false, launcherSearchFont: "",
                launcherSearchFontSize: 10, launcherSearchHeight: 36, launcherSearchRadius: 0,
                launcherSearchBackground: "#00000000", launcherSearchPlaceholder: "Other", launcherDefaultMode: 0,
                launcherShowResultCount: false, launcherTabOrder: [], launcherTabVisible: []
            }
            Resets.resetLauncherSettings(owner, resetConfig)
            Test.same(resetConfig.launcherItemRadius, 27, "reset restores saved item radius")
            Test.same(resetConfig.launcherTitleY, -17, "reset restores saved title position")
            Test.same(resetConfig.launcherTitleColor, "#123456", "reset restores saved title color")
            Test.same(resetConfig.launcherWidth, 913, "reset restores saved width")
            Test.deepSame(owner.geometry.launcher, [234, 156, 913, 777], "reset restores launcher geometry")
            Test.same(owner.moduleFrames.launcher, false, "reset restores frame state")
            Test.same(owner.moduleBackgrounds.launcher, false, "reset restores background state")
            Test.same(owner.moduleMonitors.launcher, "DP-1", "reset restores monitor assignment")
        })

        Test.runCase("renaming a custom theme rewrites saved profile references without changing colors", function() {
            var originalPalette = clone(builtin)
            originalPalette.accent = "#234567"
            originalPalette.text = "#abcdef"
            var owner = makeOwner({ "Work Palette": originalPalette })
            owner.activeTheme = "Work Palette"
            owner.snapshot = merged(owner.profileDefaults, { activeTheme: "Work Palette", colors: fullColors(originalPalette), launcherItemRadius: 24, launcherTitleY: 6 })
            Test.same(Profiles.saveProfile(owner, "Work"), true, "profile referencing custom theme saves")
            var config = fullColors(originalPalette)
            Test.same(ThemeManager.renameCustomTheme(owner, Themes, config, "Work Palette", "Renamed Palette"), true, "custom theme rename succeeds")
            var profile = owner.expandedProfileData("Work")
            Test.same(profile.activeTheme, "Renamed Palette", "saved profile follows renamed theme")
            Test.same(profile.launcherItemRadius, 24, "launcher item radius remains in profile")
            Test.same(profile.launcherTitleY, 6, "launcher title position remains in profile")
            Test.deepSame(profile.colors, fullColors(originalPalette), "profile colors remain unchanged")
            Test.same(owner.customThemes["Renamed Palette"].accent, "#234567", "renamed catalog entry retains custom accent")
        })

        Test.runCase("deleting a referenced custom theme resolves exact palettes and preserves modified colors", function() {
            var gonePalette = clone(builtin)
            gonePalette.accent = "#101010"
            gonePalette.text = "#eeeeee"
            var owner = makeOwner({ "Gone Palette": gonePalette })
            var matching = merged(owner.profileDefaults, { activeTheme: "Gone Palette", colors: fullColors(Themes.palette("Dracula", ({}))), launcherItemRadius: 21, launcherTitleY: -9 })
            var customColors = fullColors(gonePalette)
            customColors.accent = "#987654"
            var modified = merged(owner.profileDefaults, { activeTheme: "Gone Palette", colors: customColors, launcherItemRadius: 19, launcherTitleY: 12 })
            owner.snapshot = matching
            Test.same(Profiles.saveProfile(owner, "Matching"), true, "matching palette profile saves")
            owner.snapshot = modified
            Test.same(Profiles.saveProfile(owner, "Modified"), true, "modified palette profile saves")
            var config = fullColors(builtin)
            Test.same(ThemeManager.deleteCustomTheme(owner, Themes, config, "Gone Palette"), true, "referenced custom theme deletes")
            var matchingProfile = owner.expandedProfileData("Matching")
            var modifiedProfile = owner.expandedProfileData("Modified")
            Test.same(matchingProfile.activeTheme, "Dracula", "exact palette match resolves to Dracula")
            Test.same(modifiedProfile.activeTheme, "14 Theme", "modified palette falls back to default theme")
            Test.deepSame(modifiedProfile.colors, customColors, "modified profile colors are preserved")
            Test.same(modifiedProfile.launcherItemRadius, 19, "launcher radius survives fallback")
            Test.same(modifiedProfile.launcherTitleY, 12, "launcher title position survives fallback")
            Test.same(Profiles.loadProfile(owner, "Modified"), true, "modified profile can load after deletion")
            Test.same(owner.activeTheme, "14 Theme", "loaded profile uses a valid fallback name")
            Test.deepSame(owner.snapshot.colors, customColors, "loading preserves custom profile colors")
            Test.same(owner.snapshot.launcherItemRadius, 19, "loading preserves launcher settings")
        })

        Test.finish("settings-profile-theme-reference-lifecycle", 4)
    }
}
