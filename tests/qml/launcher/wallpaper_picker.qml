import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/launcher/LauncherWallpaperPicker.js" as Wallpaper
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaultsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: persistSource; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: applySource; path: Qt.resolvedUrl("../../../js/settings/SettingsApplySystemVisual.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: navigationSource; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }

    function score(text, query) { return String(text).toLowerCase().indexOf(String(query).toLowerCase()) >= 0 ? 100 : -1 }

    Component.onCompleted: {
        Test.begin()

        // Port of test_launcher_wallpaper_picker.sh.
        Test.runCase("Wallpaper picker parses scoped aliases, validates local image paths, sorts/searches the catalog and navigates monitors and grid", function() {
            Test.deepSame(Wallpaper.parseQuery("wallpaper"), { active: true, query: "", scope: "all" }, "bare wallpaper command opens all wallpapers")
            Test.same(Wallpaper.parseQuery("wallpapers dawn").query, "dawn", "plural alias preserves search query")
            Test.same(Wallpaper.parseQuery("wallpaper favorites sunset").scope, "favorites", "favorites scope is parsed before search")
            Test.same(Wallpaper.parseQuery("обои недавние лес").query, "лес", "Russian recent scope preserves search")
            Test.same(Wallpaper.parseQuery("обои север").query, "север", "Russian alias accepts ordinary terms")
            Test.same(Wallpaper.parseQuery("фон").active, false, "ordinary фон text is not intercepted")
            Test.same(Wallpaper.parseQuery("wallpaperCustom").active, false, "command prefix requires a token boundary")
            Test.same(Wallpaper.displayName("morning-view.WEBP"), "morning-view", "known image extension is removed from title")
            Test.same(Wallpaper.isValidLocalImagePath("/wallpapers/sunrise.jpg"), true, "absolute image path is previewable")
            Test.same(Wallpaper.isValidLocalImagePath("/"), false, "filesystem root is not an image")
            Test.same(Wallpaper.isValidLocalImagePath("/wallpapers/"), false, "directory path is not an image")
            Test.same(Wallpaper.isValidLocalImagePath("wallpapers/sunrise.jpg"), false, "relative path is rejected")
            Test.same(Wallpaper.isValidLocalImagePath("/wallpapers/readme.txt"), false, "unsupported extension is rejected")
            Test.same(Wallpaper.localFileUrl("/"), "", "filesystem root never becomes file URL")
            Test.same(Wallpaper.localFileUrl("/wallpapers/"), "", "directory preview URL is suppressed")
            Test.same(Wallpaper.localFileUrl("/wallpapers/βeta sunrise.jpg"), "file:///wallpapers/%CE%B2eta%20sunrise.jpg",
                      "local file paths are encoded without losing Unicode")

            var screens = [{ name: "DP-1", model: "Display A" }, { name: "HDMI-A-1", model: "Display B" }]
            Test.same(Wallpaper.screenName(screens[1], 1), "HDMI-A-1", "output name is the stable monitor label")
            Test.same(Wallpaper.screenIndex(screens, "hdmi-a-1"), 1, "monitor lookup is case-insensitive")
            Test.same(Wallpaper.screenIndex(screens, "missing"), -1, "disconnected output is not silently remapped")
            Test.same(Wallpaper.moveGridIndex(4, "left", 3, 9), 3, "left selects previous tile in the same row")
            Test.same(Wallpaper.moveGridIndex(4, "right", 3, 9), 5, "right selects next tile in the same row")
            Test.same(Wallpaper.moveGridIndex(4, "up", 3, 9), 1, "up selects same column in previous row")
            Test.same(Wallpaper.moveGridIndex(4, "down", 3, 9), 7, "down selects same column in next row")
            Test.same(Wallpaper.moveGridIndex(0, "left", 3, 9), 0, "horizontal navigation does not wrap")
            Test.same(Wallpaper.moveGridIndex(8, "down", 3, 10), 9, "vertical navigation clamps in a shorter final row")

            var entries = Wallpaper.normalizeEntries([
                { path: "/wallpapers/zebra.png", name: "zebra.png" },
                { path: "/wallpapers/A sunrise.jpg", name: "A sunrise.jpg" },
                { path: "/wallpapers/zebra.png", name: "duplicate.png" },
                null, { path: "", name: "empty" }, { path: "/", name: "root" },
                { path: "/wallpapers/", name: "directory" }, { path: "wallpapers/relative.png", name: "relative" },
                { path: "/wallpapers/readme.txt", name: "unsupported" }, { path: "/wallpapers/βета.png", name: "βета.png" }
            ])
            Test.deepSame(entries.map(function(item) { return item.displayName }), ["A sunrise", "zebra", "βета"],
                          "catalog deduplicates, sorts and rejects directories and invalid files")
            var all = Wallpaper.buildResults("", entries, score, 200)
            Test.deepSame(all.map(function(item) { return item.name }), ["A sunrise", "zebra", "βета"],
                          "empty query returns the full alphabetical list")
            Test.same(all.every(function(item) { return item.kind === "wallpaper" && !!item.path }), true,
                      "each result includes an apply-ready path")
            var dawn = Wallpaper.buildResults("dawn", [
                { path: "/w/dawn-landscape.jpg", name: "dawn-landscape.jpg" },
                { path: "/w/night.png", name: "night.png" }
            ], score, 200)
            Test.same(dawn.length, 1, "search filters catalog entries")
            Test.same(dawn[0].path, "/w/dawn-landscape.jpg", "search retains the local image path")
            Test.same(Wallpaper.buildResults("no-match", entries, score, 200).length, 0, "non-matching query does not leak results")
            var large = []
            for (var i = 0; i < 400; ++i) large.push({ path: "/w/" + i + ".png" })
            Test.same(Wallpaper.buildResults("", large, score, 900).length, Wallpaper.MAX_WALLPAPERS,
                      "result cap protects the UI from very large folders")
            Test.check(Wallpaper.emptyStateMessage(true, "", "", 0, "").indexOf("Загружаем") >= 0, "loading state is explicit")
            Test.check(Wallpaper.emptyStateMessage(false, "directory-not-found", "/missing", 0, "").indexOf("/missing") >= 0,
                       "missing directory state identifies its path")
            Test.check(Wallpaper.emptyStateMessage(false, "", "/wallpapers", 3, "x").indexOf("не найдены") >= 0,
                       "search miss has a dedicated empty state")

            var launcherText = launcherSource.text()
            var uiTokens = [
                'LauncherWallpaperPicker.js" as LauncherWallpaperPicker',
                "LauncherWallpaperPicker.parseQuery(normalizedQuery)", "LauncherWallpaperPicker.buildResults(",
                'kind: "wallpaperPickerAction"', 'searchField.text = ">wallpaper"',
                'case "wallpaper": return String(itemData.name || "")', 'if (result.kind === "wallpaper")',
                "root.applyWallpaper(result.path)", "model: Quickshell.screens", "root.wallpaperSelectScreen(parent.modelData, parent.index)",
                "root.wallpaperSelectedScreenName = name", "root.wallpaperApplyPendingScreenIndex = screenIndex",
                "GridView {", "flow: GridView.FlowLeftToRight", "function moveWallpaperSelection(direction)",
                "moveGridIndex(", 'root.moveWallpaperSelection(event.key === Qt.Key_Left ? "left" : "right")',
                "function wallpaperPreviewUrl(path)", "return LauncherWallpaperPicker.localFileUrl(path)",
                "Quickshell.shellDir + \"/scripts/launcher_wallpapers\"", "Quickshell.shellDir + \"/scripts/set_wallpaper\"",
                "function expandedWallpaperDirectory()"
            ]
            for (var t = 0; t < uiTokens.length; ++t) Test.includesText(launcherText, uiTokens[t], "wallpaper UI contract: " + uiTokens[t])
            Test.check(launcherText.indexOf("GridView.LeftToRight") < 0, "legacy GridView flow enum is absent")
            Test.check(launcherText.indexOf("GridView.TopToBottom") < 0, "legacy GridView flow enum is absent")
            Test.includesText(configSource.text(), "property string launcherWallpaperDirectory: SettingsDefaults.value(\"launcherWallpaperDirectory\")", "wallpaper directory Config property")
            Test.includesText(defaultsSource.text(), "launcherWallpaperDirectory: \"\"", "wallpaper directory profile default")
            Test.includesText(persistSource.text(), "launcherWallpaperDirectory: String(config.launcherWallpaperDirectory || \"\")", "wallpaper directory persistence")
            Test.includesText(applySource.text(), "Config.launcherWallpaperDirectory = String(o.launcherWallpaperDirectory || \"\")", "wallpaper directory restore")
            Test.includesText(resetsSource.text(), '"launcherWallpaperDirectory"', "wallpaper directory participates in reset")
            Test.includesText(navigationSource.text(), "launcherWallpaperDirectory", "wallpaper directory participates in dirty state")
            Test.includesText(settingsSource.text(), 'heading: "Обои рабочего стола"', "wallpaper preferences have a settings frame")
            Test.includesText(settingsSource.text(), "launcherWallpaperDirectoryField", "wallpaper directory field is present")
            Test.includesText(settingsSource.text(), 'placeholderText: "~/Pictures/Wallpapers"', "wallpaper directory example path is present")
        })

        Test.finish("launcher-wallpaper-picker", 1)
    }
}
