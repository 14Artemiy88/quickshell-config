import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/launcher/LauncherWallpaperPicker.js" as Wallpaper
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }

    function score(text, query) { return String(text).toLowerCase().indexOf(String(query).toLowerCase()) >= 0 ? 100 : -1 }
    function firstForScreen(items, path, screenName) {
        for (var i = 0; i < items.length; ++i)
            if (items[i].path === path && items[i].screenName === screenName) return items[i]
        return null
    }
    function has(source, token, label) { Test.check(String(source).indexOf(token) >= 0, label || token) }

    Component.onCompleted: {
        Test.begin()

        // Port of test_launcher_wallpaper_preferences.sh.
        Test.runCase("Wallpaper preferences normalize safely, isolate favorites and per-monitor recents, merge async mutations and restore applied images", function() {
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
                "root.wallpaperApplyIsRestore", "root.finishWallpaperRestore(exitCode)",
                "root.toggleWallpaperFavorite(appDelegate.itemData.path)", ">wallpaper favorites", ">wallpaper recent",
                "__LAUNCHER_WALLPAPER_DATA_REQUEST__", "root.wallpaperPickerPendingMutations", "root.wallpaperPickerWriteQueuedPayload",
                "mouse.x >= width - 46 && mouse.y <= 46"
            ]
            for (var t = 0; t < tokens.length; ++t) has(launcherText, tokens[t], "wallpaper preference integration: " + tokens[t])
        })

        Test.finish("launcher-wallpaper-preferences", 1)
    }
}
