import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/launcher/LauncherWallpaperPicker.js" as Wallpaper
import "../../../js/settings/SettingsDefaults.js" as Defaults
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../../../js/settings/SettingsApplySystemVisual.js" as ApplyVisual
import "../../../js/settings/SettingsResets.js" as Resets
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsSectionSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }

    function score(text, query) { return String(text).toLowerCase().indexOf(String(query).toLowerCase()) >= 0 ? 100 : -1 }
    function firstForScreen(items, path, screenName) {
        for (var i = 0; i < items.length; ++i)
            if (items[i].path === path && items[i].screenName === screenName) return items[i]
        return null
    }

    Component.onCompleted: {
        Test.begin()

        // Port of test_launcher_wallpaper_preferences.sh.
        Test.runCase("Wallpaper preferences normalize safely, isolate favorites and per-monitor recents, merge async mutations and restore applied images", function() {
            Test.same(Wallpaper.shouldRestoreAppliedWallpapers("KDE", "", "true", "6"), false,
                      "Plasma does not replay persistent wallpapers when Launcher opens")
            Test.same(Wallpaper.shouldRestoreAppliedWallpapers("KDE:Plasma", "", "true", "6"), false,
                      "composite KDE desktop identifiers are recognized")
            Test.same(Wallpaper.shouldRestoreAppliedWallpapers("", "plasma", "", ""), false,
                      "session desktop fallback recognizes Plasma")
            Test.same(Wallpaper.shouldRestoreAppliedWallpapers("", "", "true", "6"), false,
                      "KDE session variables identify Plasma when desktop identifiers are absent")
            Test.same(Wallpaper.shouldRestoreAppliedWallpapers("niri", "plasma", "true", "6"), true,
                      "explicit non-Plasma desktop remains authoritative over inherited KDE variables")
            Test.same(Wallpaper.shouldRestoreAppliedWallpapers("GNOME", "", "", ""), true,
                      "ephemeral wallpaper backends retain startup restoration")

            var screenA = { name: "DP-2", model: "Dell U2720Q" }
            var screenB = { name: "HDMI-A-1", model: "Dell U2720Q" }
            Test.same(Wallpaper.screenName(screenA, 0), "DP-2",
                      "wallpaper target identity uses the actual output connector")
            Test.same(Wallpaper.screenName({ name: "", model: "Dell U2720Q" }, 1), "",
                      "a monitor model is never promoted to a backend output identifier")
            Test.same(Wallpaper.screenName(null, 2), "",
                      "missing screen objects never receive synthetic target identifiers")
            Test.same(Wallpaper.screenLabel({ name: "", model: "Dell U2720Q" }, 1),
                      "Dell U2720Q · экран 2 · выход не определён",
                      "unnamed outputs remain identifiable in the picker without becoming actionable")
            Test.same(Wallpaper.screenLabel({}, 2), "Экран 3 · выход не определён",
                      "screens without model data receive a positional display label only")
            Test.same(Wallpaper.screenIndex([screenA, screenB], "HDMI-A-1"), 1,
                      "output connector resolves to its current Quickshell screen")
            Test.same(Wallpaper.screenIndex([screenB, screenA], "HDMI-A-1"), 0,
                      "connector identity remains correct when Quickshell screen order changes")
            Test.same(Wallpaper.screenIndex([screenA, { name: "DP-2" }], "DP-2"), -1,
                      "duplicate connector names are rejected as ambiguous")
            Test.same(Wallpaper.screenIndex([screenA, screenB], "Dell U2720Q"), -1,
                      "screen model names cannot resolve a wallpaper target")
            Test.deepSame(Wallpaper.emptyData(), { version: 1, favorites: [], usage: [], applied: [] }, "new wallpaper store has explicit schema and empty collections")
            Test.deepSame(Wallpaper.parseData("{invalid"), Wallpaper.emptyData(), "corrupt JSON safely resets to empty data")

            var data = Wallpaper.toggleFavorite(Wallpaper.emptyData(), "/wallpapers/blue.png")
            Test.same(Wallpaper.isFavorite(data, "/wallpapers/blue.png"), true, "favorite toggle adds an image")
            data = Wallpaper.toggleFavorite(data, "/wallpapers/amber.jpg")
            Test.deepSame(data.favorites, ["/wallpapers/amber.jpg", "/wallpapers/blue.png"], "new favorite is placed first")
            data = Wallpaper.toggleFavorite(data, "/wallpapers/blue.png")
            Test.same(Wallpaper.isFavorite(data, "/wallpapers/blue.png"), false, "favorite toggle removes an existing entry")
            Test.deepSame(Wallpaper.toggleFavorite(data, "/wallpapers/"), data, "directory paths are ignored")

            var usage = Wallpaper.recordUsage(data, "/wallpapers/amber.jpg", "DP-1", 1000)
            usage = Wallpaper.recordUsage(usage, "/wallpapers/blue.png", "DP-1", 2000)
            usage = Wallpaper.recordUsage(usage, "/wallpapers/amber.jpg", "DP-1", 3000)
            usage = Wallpaper.recordUsage(usage, "/wallpapers/forest.webp", "HDMI-A-1", 4000)
            var amber = firstForScreen(usage.usage, "/wallpapers/amber.jpg", "DP-1")
            Test.same(amber.count, 2, "repeated apply increments count for the same output")
            Test.same(amber.lastUsed, 3000, "repeated apply updates last-used timestamp")
            Test.deepSame(Wallpaper.recentUsageForScreen(usage, "DP-1").map(function(item) { return item.path }),
                          ["/wallpapers/amber.jpg", "/wallpapers/blue.png"], "recent history is isolated by monitor")
            Test.deepSame(Wallpaper.recentUsageForScreen(usage, "hdmi-a-1").map(function(item) { return item.path }),
                          ["/wallpapers/forest.webp"], "output matching is case-insensitive")
            Test.deepSame(Wallpaper.recentUsageForScreen(usage, "DP-2"), [], "other outputs do not inherit history")
            var capped = Wallpaper.emptyData()
            for (var i = 0; i < 20; ++i)
                capped = Wallpaper.recordUsage(capped, "/wallpapers/recent-" + i + ".jpg", "DP-1", 10000 + i)
            Test.same(Wallpaper.recentUsageForScreen(capped, "DP-1").length, Wallpaper.MAX_RECENT_WALLPAPERS,
                      "recent list is capped at the latest twelve per output")
            Test.check(capped.usage.length <= Wallpaper.MAX_WALLPAPER_USAGE, "persistent usage data remains bounded")

            var merged = Wallpaper.applyMutations(usage, [
                { type: "toggleFavorite", path: "/wallpapers/sunrise.jpg" },
                { type: "recordUsage", path: "/wallpapers/night.png", screenName: "DP-2", timestamp: 5000 }
            ])
            Test.same(Wallpaper.isFavorite(merged, "/wallpapers/sunrise.jpg"), true, "early favorite mutation survives async load")
            Test.same(Wallpaper.recentUsageForScreen(merged, "DP-2")[0].path, "/wallpapers/night.png",
                      "early usage mutation survives async load")
            Test.deepSame(Wallpaper.parseData(Wallpaper.serializeData(merged)), merged, "preferences round-trip through JSON")
            var filtered = Wallpaper.parseData(JSON.stringify({ version: 1, favorites: ["/wallpapers/x.jpg", "/", "relative.png"],
                usage: [{ path: "/wallpapers/y.png", screenName: "DP-1", count: 1, lastUsed: 123 }] }))
            Test.deepSame(filtered.favorites, ["/wallpapers/x.jpg"], "legacy and corrupted favorite paths are filtered")
            Test.same(filtered.usage.length, 1, "valid history survives normalization")

            var legacy = Wallpaper.parseData(JSON.stringify({ version: 1, favorites: [], usage: [
                { path: "/wallpapers/old-dp1.jpg", screenName: "DP-1", count: 2, lastUsed: 1000 },
                { path: "/wallpapers/current-dp1.jpg", screenName: "DP-1", count: 1, lastUsed: 2000 },
                { path: "/wallpapers/current-hdmi.jpg", screenName: "HDMI-A-1", count: 1, lastUsed: 3000 }
            ] }))
            Test.deepSame(Wallpaper.appliedWallpapers(legacy), [
                { path: "/wallpapers/current-hdmi.jpg", screenName: "HDMI-A-1", lastApplied: 3000 },
                { path: "/wallpapers/current-dp1.jpg", screenName: "DP-1", lastApplied: 2000 }
            ], "legacy usage history migrates to last applied wallpaper per monitor")
            var applied = Wallpaper.recordSuccessfulApply(Wallpaper.emptyData(), "/wallpapers/new.jpg", "DP-1", 9000)
            Test.deepSame(Wallpaper.appliedWallpapers(applied), [
                { path: "/wallpapers/new.jpg", screenName: "DP-1", lastApplied: 9000 }
            ], "successful apply records a per-screen restore target")
            applied = Wallpaper.recordSuccessfulApply(applied, "/wallpapers/other.jpg", "HDMI-A-1", 10000)
            applied = Wallpaper.recordSuccessfulApply(applied, "/wallpapers/replacement.jpg", "dp-1", 11000)
            Test.deepSame(Wallpaper.appliedWallpapers(applied).map(function(item) { return [item.path, item.screenName] }), [
                ["/wallpapers/replacement.jpg", "dp-1"], ["/wallpapers/other.jpg", "HDMI-A-1"]
            ], "latest successful apply replaces only the matching output")
            var queued = Wallpaper.applyMutations(Wallpaper.emptyData(), [
                { type: "recordSuccessfulApply", path: "/wallpapers/queued.jpg", screenName: "DP-2", timestamp: 12000 }
            ])
            Test.same(Wallpaper.appliedWallpapers(queued)[0].path, "/wallpapers/queued.jpg",
                      "startup mutation retains successful apply before disk load completes")
            var normalizedApplied = Wallpaper.normalizeData({ version: 1, favorites: [], usage: [], applied: [
                { path: "/wallpapers/valid.jpg", screenName: "DP-1", lastApplied: 10 },
                { path: "../invalid.jpg", screenName: "DP-2", lastApplied: 20 },
                { path: "/wallpapers/valid2.jpg", screenName: "DP-1", lastApplied: 30 }
            ] })
            Test.same(Wallpaper.appliedWallpapers(normalizedApplied).length, 1,
                      "restore state rejects invalid paths and deduplicates monitor names")
            Test.check(Wallpaper.appliedWallpapers(applied).length <= Wallpaper.MAX_APPLIED_WALLPAPERS,
                       "per-monitor restore list remains bounded")

            var entries = [
                { path: "/wallpapers/amber.jpg", name: "amber.jpg" }, { path: "/wallpapers/blue.png", name: "blue.png" },
                { path: "/wallpapers/forest.webp", name: "forest.webp" }, { path: "/wallpapers/night.png", name: "night.png" },
                { path: "/wallpapers/sunrise.jpg", name: "sunrise.jpg" }
            ]
            var favoriteData = Wallpaper.toggleFavorite(Wallpaper.emptyData(), "/wallpapers/forest.webp")
            var ranked = Wallpaper.recordUsage(favoriteData, "/wallpapers/blue.png", "DP-1", 2000)
            ranked = Wallpaper.recordUsage(ranked, "/wallpapers/amber.jpg", "DP-1", 3000)
            ranked = Wallpaper.recordUsage(ranked, "/wallpapers/night.png", "HDMI-A-1", 4000)
            var all = Wallpaper.buildResults("", entries, score, 200, ranked, "all", "DP-1")
            Test.deepSame(all.slice(0, 3).map(function(item) { return item.path }),
                          ["/wallpapers/forest.webp", "/wallpapers/amber.jpg", "/wallpapers/blue.png"],
                          "all view orders favorites, selected-output recents and remaining catalogue")
            Test.same(all[0].isFavorite, true, "catalog exposes favorite state for star overlay")
            Test.same(all[1].usageCount, 1, "catalog exposes usage metadata")
            Test.deepSame(Wallpaper.buildResults("", entries, score, 200, ranked, "favorites", "DP-1").map(function(item) { return item.path }),
                          ["/wallpapers/forest.webp"], "favorite scope filters to images present in folder")
            Test.deepSame(Wallpaper.buildResults("", entries, score, 200, ranked, "recent", "DP-1").map(function(item) { return item.path }),
                          ["/wallpapers/amber.jpg", "/wallpapers/blue.png"], "recent scope uses selected monitor")
            Test.deepSame(Wallpaper.buildResults("blue", entries, score, 200, ranked, "recent", "DP-1").map(function(item) { return item.path }),
                          ["/wallpapers/blue.png"], "search filters within recent scope")
            Test.deepSame(Wallpaper.buildResults("", entries, score, 200, ranked, "recent", "HDMI-A-1").map(function(item) { return item.path }),
                          ["/wallpapers/night.png"], "changing output changes recent subset only")
            Test.same(Wallpaper.buildResults("sunrise", entries, score, 200, ranked, "favorites", "DP-1").length, 0,
                      "favorites search does not leak unrelated images")
            Test.check(Wallpaper.emptyStateMessage(false, "", "/wallpapers", 5, "", "favorites").toLowerCase().indexOf("избранных") >= 0,
                       "favorite scope has a dedicated empty state")
            Test.check(Wallpaper.emptyStateMessage(false, "", "/wallpapers", 5, "", "recent", "DP-2").indexOf("DP-2") >= 0,
                       "recent empty state identifies selected output")
            Test.same(Wallpaper.parseQuery("wallpaper").scope, "all", "base picker opens all scope")
            Test.deepSame({ scope: Wallpaper.parseQuery("wallpaper favorites sunset").scope,
                            query: Wallpaper.parseQuery("wallpaper favorites sunset").query },
                          { scope: "favorites", query: "sunset" }, "favorite command preserves appended search")
            Test.deepSame({ scope: Wallpaper.parseQuery("обои недавние forest").scope,
                            query: Wallpaper.parseQuery("обои недавние forest").query },
                          { scope: "recent", query: "forest" }, "Russian recent command preserves appended search")

            var launcherText = launcherSource.text()
            var tokens = [
                'wallpaperPickerFile: Quickshell.env("HOME") + "/.cache/quickshell-launcher-wallpaper-data.json"',
                "loadWallpaperPickerDataFromDisk()", "root.wallpaperPickerData,\n                wallpaperQuery.scope,\n                root.wallpaperSelectedScreenName",
                "root.rememberWallpaperUsage(root.wallpaperApplyPendingPath, root.wallpaperApplyPendingScreenName)",
                "root.scheduleWallpaperRestore()", "LauncherWallpaperPicker.appliedWallpapers(root.wallpaperPickerData)",
                "LauncherWallpaperPicker.shouldRestoreAppliedWallpapers(", 'Quickshell.env("XDG_CURRENT_DESKTOP")',
                "root.wallpaperApplyIsRestore", "root.finishWallpaperRestore(exitCode)",
                "root.toggleWallpaperFavorite(appDelegate.itemData.path)", ">wallpaper favorites", ">wallpaper recent",
                "__LAUNCHER_WALLPAPER_DATA_REQUEST__", "root.wallpaperPickerPendingMutations", "root.wallpaperPickerWriteQueuedPayload",
                "mouse.x >= width - 46 && mouse.y <= 46"
            ]
            for (var t = 0; t < tokens.length; ++t) Test.includesText(launcherText, tokens[t], "wallpaper preference integration: " + tokens[t])
        })

        Test.runCase("Per-output wallpaper directory overrides persist, replace cleanly and reset with the Launcher profile", function() {
            var freshDefaults = Defaults.value("launcherWallpaperDirectoryOverrides")
            Test.deepSame(freshDefaults, ({}), "new override setting defaults to an empty map")
            freshDefaults["DP-1"] = "/tmp/not-shared"
            Test.deepSame(Defaults.value("launcherWallpaperDirectoryOverrides"), ({}),
                          "SettingsDefaults returns an independent map clone")

            var configuredMap = { "DP-1": "/wallpapers/dp", "HDMI-A-1": "/wallpapers/hdmi" }
            var snapshot = Persistence.snapshotObject(
                { moduleNames: [], colorNames: [], weatherToken: "" },
                { launcherWallpaperDirectory: "/wallpapers/global", launcherWallpaperDirectoryOverrides: configuredMap }
            )
            Test.deepSame(snapshot.launcherWallpaperDirectoryOverrides, configuredMap,
                          "profile snapshot includes the complete connector map")
            configuredMap["DP-1"] = "/wallpapers/changed-after-snapshot"
            Test.same(snapshot.launcherWallpaperDirectoryOverrides["DP-1"], "/wallpapers/dp",
                      "snapshot map is deep-cloned and not aliased to Config")
            var malformedSnapshot = Persistence.snapshotObject(
                { moduleNames: [], colorNames: [], weatherToken: "" },
                { launcherWallpaperDirectoryOverrides: [] }
            )
            Test.deepSame(malformedSnapshot.launcherWallpaperDirectoryOverrides, ({}),
                          "malformed array in Config is normalized to an empty snapshot map")
            var cyclicSnapshotMap = ({})
            cyclicSnapshotMap.self = cyclicSnapshotMap
            var cyclicSnapshot = Persistence.snapshotObject(
                { moduleNames: [], colorNames: [], weatherToken: "" },
                { launcherWallpaperDirectoryOverrides: cyclicSnapshotMap }
            )
            Test.deepSame(cyclicSnapshot.launcherWallpaperDirectoryOverrides, ({}),
                          "non-serializable snapshot map safely falls back to empty")

            var delta = Persistence.diffValue(
                { "DP-1": "/wallpapers/old-dp", "HDMI-A-1": "/wallpapers/old-hdmi" },
                { "DP-1": "/wallpapers/new-dp" }
            )
            Test.deepSame(delta, { __profile_replace__: { "DP-1": "/wallpapers/new-dp" } },
                          "removing a connector key serializes the map as a whole-object replacement")
            Test.deepSame(Persistence.mergeProfileDelta(
                { "DP-1": "/wallpapers/old-dp", "HDMI-A-1": "/wallpapers/old-hdmi" }, delta
            ), { "DP-1": "/wallpapers/new-dp" },
            "sparse profile expansion does not resurrect a deleted connector key")

            var applyConfig = { launcherWallpaperDirectory: "/wallpapers/global" }
            var applyMap = { "DP-1": "/wallpapers/apply-dp" }
            ApplyVisual.apply(applyConfig, { launcherWallpaperDirectoryOverrides: applyMap })
            Test.deepSame(applyConfig.launcherWallpaperDirectoryOverrides, applyMap,
                          "settings apply accepts a plain connector-to-directory map")
            Test.check(applyConfig.launcherWallpaperDirectoryOverrides !== applyMap,
                       "settings apply replaces the map with an independent clone")
            applyMap["DP-1"] = "/wallpapers/mutated-source"
            Test.same(applyConfig.launcherWallpaperDirectoryOverrides["DP-1"], "/wallpapers/apply-dp",
                      "applied map is not aliased to its profile input")
            ApplyVisual.apply(applyConfig, { launcherWallpaperDirectoryOverrides: [] })
            Test.deepSame(applyConfig.launcherWallpaperDirectoryOverrides, ({}),
                          "array-shaped malformed profile values reset to an empty map")
            ApplyVisual.apply(applyConfig, { launcherWallpaperDirectoryOverrides: null })
            Test.deepSame(applyConfig.launcherWallpaperDirectoryOverrides, ({}),
                          "null profile values reset to an empty map")
            Test.same(applyConfig.launcherWallpaperDirectory, "/wallpapers/global",
                      "global fallback path remains unchanged by override-map loading")

            function resetOwner(profile) {
                return {
                    activeProfile: "Test",
                    profiles: { Test: profile },
                    defaultConfig: {
                        launcherWallpaperDirectoryOverrides: ({}),
                        launcherNavigationHintsHeight: 24,
                        launcherNavigationHintsFontSize: 11,
                        launcherNavigationHintsTextY: 0,
                        launcherEntranceStyle: "fade",
                        animationLauncherEntranceDuration: 180,
                        animationLauncherEntranceProfile: ({})
                    },
                    geometry: ({}), defaultGeometry: { launcher: [-999999, -999999, 720, 640] },
                    moduleMonitors: ({}), moduleFrames: { launcher: true },
                    moduleBackgrounds: { launcher: true }, moduleBlurEnabled: ({}),
                    defaultModuleBlurEnabled: { launcher: false },
                    save: function() {}
                }
            }

            var profileOverrides = { "DP-2": "/profiles/dp-2", "HDMI-A-2": "/profiles/hdmi-2" }
            var owner = resetOwner({ launcherWallpaperDirectoryOverrides: profileOverrides })
            var resetConfig = { launcherWallpaperDirectoryOverrides: { "OLD": "/unsaved" } }
            Resets.resetLauncherSettings(owner, resetConfig)
            Test.deepSame(resetConfig.launcherWallpaperDirectoryOverrides, profileOverrides,
                          "Launcher page Reset restores the active profile connector map")
            Test.check(resetConfig.launcherWallpaperDirectoryOverrides !== profileOverrides,
                       "Launcher page Reset clones profile map rather than sharing it")

            var legacyOwner = resetOwner({ launcherWallpaperDirectory: "/legacy/global" })
            var legacyConfig = { launcherWallpaperDirectoryOverrides: { "OLD": "/unsaved" } }
            Resets.resetLauncherSettings(legacyOwner, legacyConfig)
            Test.deepSame(legacyConfig.launcherWallpaperDirectoryOverrides, ({}),
                          "legacy profiles missing the new map reset it to the empty default")
            Test.same(legacyConfig.launcherWallpaperDirectory, "/legacy/global",
                      "legacy profile global wallpaper folder still restores unchanged")
            var malformedOwner = resetOwner({ launcherWallpaperDirectoryOverrides: [] })
            var malformedConfig = { launcherWallpaperDirectoryOverrides: { "OLD": "/unsaved" } }
            Resets.resetLauncherSettings(malformedOwner, malformedConfig)
            Test.deepSame(malformedConfig.launcherWallpaperDirectoryOverrides, ({}),
                          "malformed active-profile map is rejected during Launcher Reset")
        })

        Test.runCase("Per-output wallpaper directory helpers normalize maps, resolve exact connector overrides and expand legacy paths", function() {
            var raw = JSON.parse('{"DP-1":"  ~/Pictures/Desk  ","Old-Connector":"/archive/old","empty":"  ","number":42," spaced ":"/bad","lower-case":"/lower"}')
            var normalized = Wallpaper.normalizeDirectoryOverrides(raw)
            Test.deepSame(normalized, {
                "DP-1": "~/Pictures/Desk",
                "Old-Connector": "/archive/old",
                "lower-case": "/lower"
            }, "normalization keeps exact non-empty connector keys, trims paths, and retains disconnected keys")
            Test.same(raw["DP-1"], "  ~/Pictures/Desk  ", "normalization does not mutate the source profile map")
            var specialKeyMap = Wallpaper.normalizeDirectoryOverrides(JSON.parse('{"__proto__":"/wallpapers/special"}'))
            Test.same(Object.prototype.hasOwnProperty.call(specialKeyMap, "__proto__"), true,
                      "special connector keys are stored as own data properties")
            Test.same(Wallpaper.exactDirectoryOverride(specialKeyMap, "__proto__"), "/wallpapers/special",
                      "special connector keys remain safely retrievable")
            Test.deepSame(Wallpaper.normalizeDirectoryOverrides(null), ({}), "null override map normalizes to an empty object")
            Test.deepSame(Wallpaper.normalizeDirectoryOverrides([]), ({}), "array override map is rejected")
            Test.deepSame(Wallpaper.normalizeDirectoryOverrides("DP-1=/wallpapers"), ({}), "string override map is rejected")

            var inherited = Object.create({ "DP-1": "/inherited/should-not-apply" })
            Test.deepSame(Wallpaper.normalizeDirectoryOverrides(inherited), ({}), "custom-prototype maps are rejected")
            Test.same(Wallpaper.exactDirectoryOverride(inherited, "DP-1"), "", "inherited connector properties are never consulted")
            Test.same(Wallpaper.exactDirectoryOverride(normalized, "DP-1"), "~/Pictures/Desk", "connector override lookup uses an own exact key")
            Test.same(Wallpaper.exactDirectoryOverride(normalized, "dp-1"), "", "connector override keys are case-sensitive")
            Test.same(Wallpaper.exactDirectoryOverride(normalized, "Old-Connector"), "/archive/old", "disconnected connector entries remain available")
            Test.same(Wallpaper.exactDirectoryOverride(normalized, " spaced "), "", "malformed whitespace-padded keys are not rewritten")

            var screens = [{ name: "DP-1", model: "Display A" }, { name: "HDMI-A-1", model: "Display B" }]
            var overrides = { "DP-1": "~/Pictures/Desk", "hdmi-a-1": "/wrong/case", "Old-Connector": "/archive/old" }
            Test.same(Wallpaper.effectiveWallpaperDirectory(overrides, screens, "dp-1", "/wallpapers/global", "/home/test"),
                      "/home/test/Pictures/Desk", "effective path uses canonical live connector identity and its exact override")
            Test.same(Wallpaper.effectiveWallpaperDirectory(overrides, [screens[1], screens[0]], "DP-1", "/wallpapers/global", "/home/test"),
                      "/home/test/Pictures/Desk", "override remains bound to connector identity after screen order changes")
            Test.same(Wallpaper.effectiveWallpaperDirectory(overrides, screens, "HDMI-A-1", "/wallpapers/global", "/home/test"),
                      "/wallpapers/global", "wrong-case map key does not override the global fallback")
            Test.same(Wallpaper.effectiveWallpaperDirectory(overrides, screens, "missing", "/wallpapers/global", "/home/test"),
                      "/wallpapers/global", "disconnected selection uses global fallback")
            Test.same(Wallpaper.effectiveWallpaperDirectory(overrides, [screens[0], { name: "DP-1" }], "DP-1", "/wallpapers/global", "/home/test"),
                      "/wallpapers/global", "ambiguous connector selection uses global fallback")
            Test.same(Wallpaper.effectiveWallpaperDirectory({ "Display A": "/wrong/model" }, screens, "DP-1", "/wallpapers/global", "/home/test"),
                      "/wallpapers/global", "monitor model is never used as a connector override key")
            Test.same(Wallpaper.effectiveWallpaperDirectory({}, screens, "DP-1", "", "/home/test"),
                      "/home/test/Pictures/Wallpapers", "empty global fallback preserves the established default folder")

            Test.same(Wallpaper.expandWallpaperDirectory("~", "/home/test"), "/home/test", "tilde-only path expands to home")
            Test.same(Wallpaper.expandWallpaperDirectory("~/Pictures/Wallpapers", "/home/test"),
                      "/home/test/Pictures/Wallpapers", "tilde-relative path expands to home")
            Test.same(Wallpaper.expandWallpaperDirectory("$HOME", "/home/test"), "/home/test", "HOME-only path expands to home")
            Test.same(Wallpaper.expandWallpaperDirectory("$HOME/Wallpapers", "/home/test"),
                      "/home/test/Wallpapers", "HOME-relative path expands to home")
            Test.same(Wallpaper.expandWallpaperDirectory("/mnt/wallpapers", "/home/test"),
                      "/mnt/wallpapers", "absolute path remains unchanged")
            Test.same(Wallpaper.expandWallpaperDirectory("Pictures/Wallpapers", "/home/test"),
                      "/home/test/Pictures/Wallpapers", "relative path remains home-relative")
            Test.same(Wallpaper.expandWallpaperDirectory("", "/home/test"),
                      "/home/test/Pictures/Wallpapers", "empty setting resolves to the legacy default")
        })

        Test.runCase("Selected output resolves its own catalogue and catalogue generations reject stale responses", function() {
            var connected = [
                { name: "DP-2", model: "Display A" },
                { name: "HDMI-A-1", model: "Display B" }
            ]
            var directories = {
                "DP-2": "~/Pictures/Desk-A",
                "HDMI-A-1": "/mnt/wallpapers/display-b",
                "Disconnected-DP-4": "/archive/disconnected"
            }
            Test.same(Wallpaper.effectiveWallpaperDirectory(
                directories, connected, "DP-2", "/wallpapers/global", "/home/test"
            ), "/home/test/Pictures/Desk-A", "selected DP output uses its dedicated catalogue directory")
            Test.same(Wallpaper.effectiveWallpaperDirectory(
                directories, connected, "HDMI-A-1", "/wallpapers/global", "/home/test"
            ), "/mnt/wallpapers/display-b", "selecting HDMI output resolves its own catalogue directory")
            Test.same(Wallpaper.effectiveWallpaperDirectory(
                directories, connected, "not-connected", "/wallpapers/global", "/home/test"
            ), "/wallpapers/global", "unavailable selected output keeps the global catalogue fallback")
            Test.same(Wallpaper.exactDirectoryOverride(directories, "Disconnected-DP-4"),
                      "/archive/disconnected", "disconnected override remains stored for a future reconnect")

            Test.same(Wallpaper.isWallpaperCatalogResponseCurrent({ generation: 12, items: [] }, 12), true,
                      "only the currently pending catalogue generation is accepted")
            Test.same(Wallpaper.isWallpaperCatalogResponseCurrent({ generation: "12", items: [] }, 12), true,
                      "worker generation values remain compatible with numeric JSON strings")
            Test.same(Wallpaper.isWallpaperCatalogResponseCurrent({ generation: 11, items: [] }, 12), false,
                      "late response from a cancelled older directory is rejected")
            Test.same(Wallpaper.isWallpaperCatalogResponseCurrent({ items: [] }, 12), false,
                      "untagged catalogue response cannot replace the current directory")
            Test.same(Wallpaper.isWallpaperCatalogResponseCurrent(null, 12), false,
                      "null catalogue response is rejected")
            Test.same(Wallpaper.isWallpaperCatalogResponseCurrent({ generation: null }, 0), false,
                      "null and empty generation tokens cannot masquerade as generation zero")
            Test.same(Wallpaper.isWallpaperCatalogResponseCurrent({ generation: 12, items: "invalid" }, 12), false,
                      "malformed item payload cannot replace a valid catalogue with an empty list")
            Test.same(Wallpaper.isWallpaperCatalogResponseCurrent({ generation: 12.5 }, 12), false,
                      "non-integer generation tokens are rejected")
            Test.same(Wallpaper.isWallpaperCatalogResponseCurrent([], 12), false,
                      "array-shaped catalogue response is rejected")
            Test.same(Wallpaper.shouldAcceptWallpaperCatalogExit(false, true, 12, 12, 11), true,
                      "current failed process may publish its exit error")
            Test.same(Wallpaper.shouldAcceptWallpaperCatalogExit(false, true, 11, 12, 10), false,
                      "late exit from an older directory cannot publish an error")
            Test.same(Wallpaper.shouldAcceptWallpaperCatalogExit(false, true, 12, 12, 12), false,
                      "process exit cannot overwrite a response already accepted for its generation")
            Test.same(Wallpaper.shouldAcceptWallpaperCatalogExit(true, true, 12, 12, 11), false,
                      "exit from a replaced process is ignored while the new worker is running")
            Test.same(Wallpaper.shouldAcceptWallpaperCatalogExit(false, false, 12, 12, 11), false,
                      "process exit cannot publish after catalogue loading has ended")

            var source = launcherSource.text()
            var checks = [
                "return LauncherWallpaperPicker.effectiveWallpaperDirectory(",
                "Config.launcherWallpaperDirectoryOverrides,",
                "Quickshell.screens,",
                "root.wallpaperSelectedScreenName,",
                "onWallpaperSelectedScreenNameChanged:",
                "function onScreensChanged()",
                "root.loadWallpaperCatalog(true)",
                "function onLauncherWallpaperDirectoryOverridesChanged()",
                "root.loadWallpaperCatalog(false)",
                "root.wallpaperCatalogProcessGeneration = root.wallpaperCatalogPendingGeneration",
                "root.wallpaperCatalogCompletedGeneration = Number(parsed.generation)",
                "root.wallpaperCatalogPendingGeneration))",
                "LauncherWallpaperPicker.isWallpaperCatalogResponseCurrent(",
                "LauncherWallpaperPicker.shouldAcceptWallpaperCatalogExit(",
                "wallpaperCatalogProcess.running,"
            ]
            for (var c = 0; c < checks.length; ++c)
                Test.includesText(source, checks[c], "catalogue integration guard: " + checks[c])
            Test.same(source.indexOf("root.wallpaperCatalogProcess.running"), -1,
                      "Process id is not incorrectly resolved as a root object property")

            var responseGuard = source.indexOf("LauncherWallpaperPicker.isWallpaperCatalogResponseCurrent(")
            var catalogueMutation = source.indexOf("root.wallpaperCatalogEntries = LauncherWallpaperPicker.normalizeEntries(parsed.items)")
            Test.check(responseGuard >= 0 && catalogueMutation > responseGuard,
                       "pure stale-generation guard runs before catalogue state can be replaced")
            var exitGuard = source.indexOf("LauncherWallpaperPicker.shouldAcceptWallpaperCatalogExit(")
            var exitMutation = source.indexOf('root.wallpaperCatalogError = exitCode === 0 ? "invalid-response" : "catalog-process-failed"')
            Test.check(exitGuard >= 0 && exitMutation > exitGuard,
                       "stale process-exit guard runs before catalogue error state can be replaced")
            Test.check((source.match(/id: wallpaperCatalogProcess/g) || []).length === 1,
                       "per-monitor switching reuses exactly one catalogue Process")
            Test.includesText(source, 'root.wallpaperCatalogRequestedDirectory,',
                              "the existing catalogue worker receives the resolved directory")
            Test.includesText(source, 'String(root.wallpaperCatalogPendingGeneration)',
                              "the existing catalogue worker receives the pending generation token")
        })

        Test.runCase("Wallpaper Settings editor exposes unique outputs and safely retains disconnected or ambiguous entries", function() {
            var screens = [
                { name: "DP-2", model: "Display A" },
                { name: "HDMI-A-1", model: "Display B" },
                { name: "dp-2", model: "Duplicate connector" },
                { name: "", model: "Unnamed display" }
            ]
            var overrides = {
                "HDMI-A-1": "/wallpapers/hdmi",
                "Old-DP-4": "/archive/disconnected",
                "DP-2": "/wallpapers/ambiguous",
                "old-case": "/archive/case-mismatch"
            }
            var inventory = Wallpaper.directoryOverrideInventory(screens, overrides)
            Test.deepSame(inventory.connected, [{ name: "HDMI-A-1" }],
                          "only connectors with unique live identities become editable rows")
            Test.same(inventory.ambiguous.length, 1,
                      "duplicate connector identities are grouped as ambiguous, never editable")
            Test.deepSame(inventory.ambiguous[0], { names: ["DP-2", "dp-2"], count: 2 },
                          "ambiguous warning retains the real connector names")
            Test.deepSame(inventory.disconnected, [
                { name: "Old-DP-4", path: "/archive/disconnected" },
                { name: "old-case", path: "/archive/case-mismatch" }
            ], "disconnected, renamed and case-mismatched keys remain visible and retained")
            Test.deepSame(inventory.ambiguousOverrides, [
                { name: "DP-2", path: "/wallpapers/ambiguous" }
            ], "ambiguous saved values remain visible but separately non-actionable")
            Test.same(inventory.unnamedCount, 1, "unnamed displays are reported without synthetic IDs")

            var originalMap = { "DP-2": "/wallpapers/before", "Old-DP-4": "/archive/keep" }
            var editedMap = Wallpaper.setDirectoryOverride(originalMap, "DP-2", " ~/Pictures/New Desk ")
            Test.same(originalMap["DP-2"], "/wallpapers/before", "editing returns a new map without mutating the original")
            Test.same(editedMap["DP-2"], "~/Pictures/New Desk", "editing trims and replaces the exact connector path")
            Test.same(editedMap["Old-DP-4"], "/archive/keep", "editing preserves unrelated disconnected entries")
            var clearedMap = Wallpaper.setDirectoryOverride(editedMap, "DP-2", "  ")
            Test.same(Object.prototype.hasOwnProperty.call(clearedMap, "DP-2"), false,
                      "empty field clears only the selected connector override")
            Test.same(clearedMap["Old-DP-4"], "/archive/keep", "clearing preserves other saved connector keys")

            var section = settingsSectionSource.text()
            var required = [
                'LauncherWallpaperPicker.js" as LauncherWallpaperPicker',
                "LauncherWallpaperPicker.directoryOverrideInventory(",
                "function setWallpaperDirectoryOverride(connectorName, pathValue)",
                "LauncherWallpaperPicker.setDirectoryOverride(",
                "root.settings.save()",
                "root.wallpaperDirectoryOverrideInventory.connected",
                "root.wallpaperDirectoryOverrideInventory.disconnected",
                "root.wallpaperDirectoryOverrideInventory.ambiguous.length > 0",
                "root.wallpaperDirectoryOverrideInventory.ambiguousOverrides.length > 0",
                "function onScreensChanged()",
                "root.wallpaperScreenInventoryRevision += 1",
                "onEditingFinished: root.setWallpaperDirectoryOverride(",
                "Очистить папку для ",
                "Удалить сохранённую папку для "
            ]
            for (var i = 0; i < required.length; ++i)
                Test.includesText(section, required[i], "Settings editor contract: " + required[i])
            Test.check(section.indexOf('heading: "Обои рабочего стола"') >= 0,
                       "per-monitor editor remains inside the existing wallpaper SettingsGroup")
        })

        Test.runCase("Per-monitor catalogues preserve full-path favourites and isolate recent, random and applied state by connector", function() {
            var dpDirectory = [
                { path: "/mnt/wallpapers/DP-2/current.jpg", name: "current.jpg" },
                { path: "/mnt/wallpapers/DP-2/forest.jpg", name: "forest.jpg" },
                { path: "/shared/wallpapers/common.jpg", name: "common.jpg" }
            ]
            var hdmiDirectory = [
                { path: "/mnt/wallpapers/HDMI-A-1/current.jpg", name: "current.jpg" },
                { path: "/mnt/wallpapers/HDMI-A-1/forest.jpg", name: "forest.jpg" },
                { path: "/shared/wallpapers/common.jpg", name: "common.jpg" }
            ]
            var data = Wallpaper.toggleFavorite(Wallpaper.emptyData(), "/mnt/wallpapers/DP-2/current.jpg")
            data = Wallpaper.toggleFavorite(data, "/shared/wallpapers/common.jpg")
            data = Wallpaper.recordSuccessfulApply(data, "/mnt/wallpapers/DP-2/current.jpg", "DP-2", 1000)
            data = Wallpaper.recordSuccessfulApply(data, "/mnt/wallpapers/HDMI-A-1/current.jpg", "HDMI-A-1", 2000)

            Test.deepSame(Wallpaper.buildResults("", dpDirectory, score, 200, data, "favorites", "DP-2")
                              .map(function(item) { return item.path }),
                          ["/shared/wallpapers/common.jpg", "/mnt/wallpapers/DP-2/current.jpg"],
                          "favorite paths are keyed by full path within the DP-2 catalogue")
            Test.deepSame(Wallpaper.buildResults("", hdmiDirectory, score, 200, data, "favorites", "HDMI-A-1")
                              .map(function(item) { return item.path }),
                          ["/shared/wallpapers/common.jpg"],
                          "a genuinely shared image remains favorited, while a same-basename image in another folder does not")
            Test.deepSame(Wallpaper.buildResults("", dpDirectory, score, 200, data, "recent", "DP-2")
                              .map(function(item) { return item.path }),
                          ["/mnt/wallpapers/DP-2/current.jpg"],
                          "DP-2 recent scope cannot leak HDMI-A-1 usage")
            Test.deepSame(Wallpaper.buildResults("", hdmiDirectory, score, 200, data, "recent", "HDMI-A-1")
                              .map(function(item) { return item.path }),
                          ["/mnt/wallpapers/HDMI-A-1/current.jpg"],
                          "HDMI-A-1 recent scope cannot leak DP-2 usage")
            Test.same(Wallpaper.chooseRandomEntry(dpDirectory, data, "DP-2", 0.999999).path,
                      "/mnt/wallpapers/DP-2/forest.jpg",
                      "DP-2 random choice excludes only that connector's last applied wallpaper")
            Test.same(Wallpaper.chooseRandomEntry(hdmiDirectory, data, "HDMI-A-1", 0.999999).path,
                      "/mnt/wallpapers/HDMI-A-1/forest.jpg",
                      "HDMI-A-1 random choice uses its own catalogue and recent state")
            Test.deepSame(Wallpaper.appliedWallpapers(data).map(function(item) {
                return [item.screenName, item.path]
            }), [
                ["HDMI-A-1", "/mnt/wallpapers/HDMI-A-1/current.jpg"],
                ["DP-2", "/mnt/wallpapers/DP-2/current.jpg"]
            ], "successful applies remain independently restorable for each connector")

            var roundTrip = Wallpaper.parseData(Wallpaper.serializeData(data))
            Test.deepSame(roundTrip, data, "directory switching does not change wallpaper data schema or persistence")
            Test.same(roundTrip.version, 1, "per-monitor catalogue directories do not introduce a new wallpaper-data schema")

            var launcherText = launcherSource.text()
            Test.includesText(launcherText, 'root.wallpaperSelectedScreenName,
            Math.random()',
                              "random action is tied to the currently selected connector")
            Test.includesText(launcherText, 'root.activeWallpaperQuery.query,
            root.wallpaperCatalogEntries',
                              "random selection uses entries from the currently loaded effective directory")
        })

        Test.runCase("Physical wallpaper target indication follows only the unique selected connector and stays click-through", function() {
            var dp2 = { name: "DP-2", model: "Dell U2720Q" }
            var hdmi4 = { name: "HDMI-4", model: "Dell U2720Q" }
            var screens = [dp2, hdmi4]

            Test.same(Wallpaper.isWallpaperTargetScreen(screens, dp2, "DP-2"), true,
                      "the selected physical connector receives the indication")
            Test.same(Wallpaper.isWallpaperTargetScreen(screens, hdmi4, "DP-2"), false,
                      "another physical output is never highlighted")
            Test.same(Wallpaper.isWallpaperTargetScreen(screens, dp2, "dp-2"), false,
                      "selected output identity remains exact and case-sensitive")
            Test.same(Wallpaper.isWallpaperTargetScreen([dp2, { name: "dp-2" }], dp2, "DP-2"), false,
                      "case-insensitive duplicate connector identities are treated as ambiguous")
            Test.same(Wallpaper.isWallpaperTargetScreen([dp2, hdmi4], { model: "Dell U2720Q" }, "Dell U2720Q"), false,
                      "monitor model labels never become physical output identifiers")
            Test.same(Wallpaper.isWallpaperTargetScreen([dp2, hdmi4], { name: "" }, ""), false,
                      "unnamed screens cannot receive a guessed target indication")

            var shellText = shellSource.text()
            Test.includesText(shellText, 'id: wallpaperTargetIndicatorSurfaces',
                              "ShellRoot owns one per-screen target overlay collection")
            Test.includesText(shellText, 'model: shell.launcherWallpaperTargetIndicatorActive ? Quickshell.screens : []',
                              "overlay surfaces exist only while the wallpaper picker is active")
            Test.includesText(shellText, 'launcherLoader.item.wallpaperPickerActive === true',
                              "the frame is scoped to the wallpaper picker mode")
            Test.includesText(shellText, 'launcherWallpaperTargetIndicatorConnector',
                              "the frame follows the selected wallpaper connector")
            Test.includesText(shellText, 'LauncherWallpaperPicker.isWallpaperTargetScreen(',
                              "the physical screen is resolved through exact unique connector identity")
            Test.includesText(shellText, 'property bool selectedWallpaperTarget:',
                              "each physical surface resolves its own connector identity")
            Test.includesText(shellText, 'opacity: wallpaperTargetIndicatorSurface.selectedWallpaperTarget ? 1 : 0',
                              "the target frame fades between physical screens without hiding its transparent host surfaces")
            Test.includesText(shellText, 'NumberAnimation { duration: 140;',
                              "the monitor target frame changes smoothly when the selected output changes")
            Test.includesText(shellText, 'WlrLayershell.layer: WlrLayer.Overlay',
                              "the visual frame is above the desktop content")
            Test.includesText(shellText, 'mask: Region {}',
                              "the frame is fully click-through")
            Test.includesText(shellText, 'anchors.margins: 4',
                              "the accent frame sits close to the physical output edges")
            Test.includesText(shellText, 'border.color: Config.accent',
                              "the physical output frame uses the active accent color")
            Test.includesText(shellText, 'focusable: false',
                              "the frame cannot take keyboard focus")
        })

        Test.runCase("Selected wallpaper connector survives output reorder, disconnect and reconnect", function() {
            var selectedConnector = "HDMI-A-3"
            var firstOutput = { name: "DP-2", model: "Display A" }
            var selectedOutput = { name: selectedConnector, model: "Display B" }
            var initialScreens = [firstOutput, selectedOutput]
            var overrides = {
                "DP-2": "/wallpapers/display-a",
                "HDMI-A-3": "/wallpapers/display-b",
                "HDMI-4": "/wallpapers/other-display"
            }

            Test.same(Wallpaper.screenIndex(initialScreens, selectedConnector), 1,
                      "the selected connector resolves before an output topology change")
            Test.same(Wallpaper.isWallpaperTargetScreen(initialScreens, selectedOutput, selectedConnector), true,
                      "the target frame starts on the selected physical connector")
            Test.same(Wallpaper.effectiveWallpaperDirectory(
                overrides, initialScreens, selectedConnector, "/wallpapers/global", "/home/test"
            ), "/wallpapers/display-b", "the selected output starts with its own override catalogue")

            var reorderedScreens = [selectedOutput, firstOutput]
            Test.same(Wallpaper.screenIndex(reorderedScreens, selectedConnector), 0,
                      "reordering Quickshell screens does not change connector identity")
            Test.same(Wallpaper.isWallpaperTargetScreen(reorderedScreens, selectedOutput, selectedConnector), true,
                      "the frame continues to follow the same connector after screen enumeration changes")
            Test.same(Wallpaper.effectiveWallpaperDirectory(
                overrides, reorderedScreens, selectedConnector, "/wallpapers/global", "/home/test"
            ), "/wallpapers/display-b", "the connector keeps its own catalogue after screen reordering")

            var disconnectedScreens = [firstOutput]
            Test.same(Wallpaper.screenIndex(disconnectedScreens, selectedConnector), -1,
                      "a disconnected connector is no longer an actionable output")
            Test.same(Wallpaper.isWallpaperTargetScreen(disconnectedScreens, selectedOutput, selectedConnector), false,
                      "the target frame disappears while its selected connector is disconnected")
            Test.same(Wallpaper.effectiveWallpaperDirectory(
                overrides, disconnectedScreens, selectedConnector, "/wallpapers/global", "/home/test"
            ), "/wallpapers/global", "a disconnected selection uses the global catalogue without deleting its override")
            Test.same(Wallpaper.exactDirectoryOverride(overrides, selectedConnector), "/wallpapers/display-b",
                      "disconnecting an output does not discard its saved directory override")

            var reconnectedOutput = { name: selectedConnector, model: "Display B" }
            var reconnectedScreens = [firstOutput, reconnectedOutput]
            Test.same(Wallpaper.screenIndex(reconnectedScreens, selectedConnector), 1,
                      "the exact connector becomes resolvable again after reconnect")
            Test.same(Wallpaper.isWallpaperTargetScreen(reconnectedScreens, reconnectedOutput, selectedConnector), true,
                      "the physical target frame returns only to the reconnected matching output")
            Test.same(Wallpaper.effectiveWallpaperDirectory(
                overrides, reconnectedScreens, selectedConnector, "/wallpapers/global", "/home/test"
            ), "/wallpapers/display-b", "the retained override becomes active again for the same connector")

            var data = Wallpaper.recordSuccessfulApply(
                Wallpaper.emptyData(), "/wallpapers/display-b/applied.jpg", selectedConnector, 1234
            )
            var persisted = Wallpaper.parseData(Wallpaper.serializeData(data))
            Test.deepSame(Wallpaper.appliedWallpapers(persisted).map(function(item) {
                return [item.screenName, item.path]
            }), [[selectedConnector, "/wallpapers/display-b/applied.jpg"]],
            "the applied wallpaper remains associated with the connector identity across data reload")

            var launcherText = launcherSource.text()
            var screensChangedStart = launcherText.indexOf("function onScreensChanged()")
            var screensChangedEnd = launcherText.indexOf("\n        }", screensChangedStart)
            Test.check(screensChangedStart >= 0 && screensChangedEnd > screensChangedStart,
                       "Launcher has a display-topology change handler")
            var screensChangedBody = launcherText.slice(screensChangedStart, screensChangedEnd)
            Test.includesText(screensChangedBody, "root.loadWallpaperCatalog(true)",
                              "reconnect/reorder forces the active catalogue to resolve against live screens")
            Test.same(screensChangedBody.indexOf("wallpaperSelectedScreenName ="), -1,
                      "topology changes preserve the chosen connector name instead of replacing it with an index")
            Test.includesText(launcherText,
                              "root.wallpaperApplyPendingScreenName = screenName",
                              "manual apply stores the connector identity alongside its transient index hint")
            Test.includesText(launcherText,
                              'root.wallpaperApplyPendingScreenName,\n            String(root.wallpaperApplyPendingScreenIndex)',
                              "manual apply passes the selected connector to the backend")

            var shellText = shellSource.text()
            Test.includesText(shellText, "model: shell.launcherWallpaperTargetIndicatorActive ? Quickshell.screens : []",
                              "indicator surfaces are rebuilt from the live output list after hotplug")
            Test.includesText(shellText,
                              "Quickshell.screens, modelData, shell.launcherWallpaperTargetIndicatorConnector",
                              "reconnected outputs are checked against the retained exact connector selection")
        })

        Test.finish("launcher-wallpaper-preferences", 8)
    }
}
