import Quickshell
import QtQml
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../lib/TestAssertions.js" as Test

ShellRoot {
    Component.onCompleted: {
        Test.begin()

        var defaults = {
            font: "JetBrainsMono Nerd Font", fontSize: 12,
            modules: { player: true, mopidy: false, cava: true },
            moduleFrames: { player: true, mopidy: false },
            geometry: { player: [1, 2, 300, 180], mopidy: [5, 6, 300, 200] },
            colors: { accent: "#00cccc", text: "#ffffff" }, activeTheme: "14 Theme",
            settingsNavigationOrder: {
                groupOrder: ["appearance", "modules", "dashboard", "launcher", "notifications", "general"],
                pagesByGroup: {
                    appearance: ["themes", "interface", "settingsWindow"],
                    modules: ["modules", "time", "timers", "player", "mopidy", "weather", "cava", "cpuRam", "network", "volume", "osd", "calendar"],
                    dashboard: ["dashboard"],
                    launcher: ["launcher", "launcherSearch", "launcherTabs", "launcherProjects", "launcherActions", "launcherAnimation", "launcherApplications"],
                    notifications: ["notifications", "notificationsDnd"], general: ["general", "hotkeys"]
                }
            }
        }
        var current = {
            font: defaults.font, fontSize: 15,
            modules: { player: true, mopidy: true, cava: true },
            moduleFrames: { player: false, mopidy: false },
            geometry: { player: [1, 2, 300, 180], mopidy: [10, 20, 300, 200] },
            colors: { accent: "#ff00cccc", text: "#ffffff" }, activeTheme: "14 Theme",
            settingsNavigationOrder: defaults.settingsNavigationOrder,
            weatherToken: "installation-only-token"
        }
        var profileOwner = {
            profileDefaults: defaults, profileStorageFormat: "sparse-v1",
            profiles: ({}), activeProfile: "demo", profilesRevision: 0,
            profileList: ["demo"], resetOverrides: ({}),
            snapshotObject: function() { return current },
            applyObject: function(value) { this.applied = value },
            rebuildProfileList: function() {}, save: function() {}
        }
        var profileCurrent = JSON.parse(JSON.stringify(current))
        delete profileCurrent.weatherToken
        var profileDelta = Profiles.diffValue(Profiles.profileBase(profileOwner), profileCurrent) || {}

        Test.runCase("sparse diff keeps only deliberate scalar and nested overrides", function() {
            Test.check(!Object.prototype.hasOwnProperty.call(profileDelta, "font"), "unchanged font is inherited")
            Test.same(profileDelta.fontSize, 15, "changed font size is stored")
            Test.same(profileDelta.modules.mopidy, true, "changed nested module flag is stored")
            Test.same(profileDelta.geometry.mopidy[0], 10, "changed nested geometry is stored")
            Test.same(profileDelta.colors.accent, "#ff00cccc", "changed color is stored")
        })

        Test.runCase("profile-scoped sparse data excludes installation credentials", function() {
            Test.check(!Object.prototype.hasOwnProperty.call(profileDelta, "weatherToken"), "weather token is never copied into a profile")
            Test.check(!Object.prototype.hasOwnProperty.call(Profiles.profileBase(profileOwner), "weatherToken"), "profile base excludes weather token")
            Test.check(!Object.prototype.hasOwnProperty.call(Profiles.sparseProfile(profileOwner, current), "weatherToken"), "sparse snapshot excludes weather token")
        })

        Test.runCase("object replacement marker preserves deleted baseline keys", function() {
            var replacement = Profiles.diffValue({ a: 1, b: 2 }, { b: 2 })
            Test.deepSame(Profiles.mergeValue({ a: 1, b: 2 }, replacement), { b: 2 }, "replacement removes inherited keys absent from the new object")
            Test.same(Object.keys(replacement)[0], Profiles.REPLACE_MARKER, "replacement marker is explicit and stable")
        })

        Test.runCase("expanded profile resolves sparse overrides against captured defaults", function() {
            profileOwner.profiles = { demo: profileDelta }
            var expanded = Profiles.expandedProfileByName(profileOwner, "demo")
            Test.deepSame(expanded.modules, current.modules, "module flags inherit and override at their correct paths")
            Test.deepSame(expanded.moduleFrames, current.moduleFrames, "frame settings inherit and override at their correct paths")
            Test.deepSame(expanded.geometry, current.geometry, "geometry resolves from defaults plus sparse overrides")
            Test.deepSame(expanded.colors, current.colors, "complete stored colors remain stable")
            Test.same(expanded.weatherToken, undefined, "expanded visual profile does not expose installation credentials")
        })

        Test.finish("settings-profile-sparse-overlays", 4)
    }
}
