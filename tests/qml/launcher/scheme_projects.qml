import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/launcher/LauncherDynamicScheme.js" as DynamicScheme
import "../../../js/launcher/LauncherWallpaperPicker.js" as WallpaperPicker
import "../../../js/launcher/LauncherSchemePicker.js" as SchemePicker
import "../../../js/launcher/LauncherSchemeVariantPicker.js" as SchemeVariantPicker
import "../../../js/settings/SettingsLauncherProjects.js" as Projects
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: projectSettingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsDefaultsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: settingsApplySource; path: Qt.resolvedUrl("../../../js/settings/SettingsApplySystemVisual.js"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("dynamic scheme query accepts localized aliases without stealing static themes", function() {
            var query = DynamicScheme.parseQuery("  тема динамическая mountain  ")
            Test.same(query.active, true, "Russian dynamic command is recognized")
            Test.same(query.query, "mountain", "remaining query is preserved")
            Test.same(DynamicScheme.parseQuery("scheme nord").active, false, "ordinary theme query stays static")
            Test.same(DynamicScheme.parseQuery("theme wallpaper").active, true, "wallpaper alias is supported")
            Test.same(DynamicScheme.GENERATED_THEME_NAME, "Wallpaper Dynamic", "generated theme keeps reserved stable name")
        })

        Test.runCase("dynamic scheme history is isolated by output and busy/error states", function() {
            var data = { version: 1, favorites: [], usage: [
                { path: "/wallpapers/one.jpg", screenName: "DP-1", count: 4, lastUsed: 20 },
                { path: "/wallpapers/two.png", screenName: "HDMI-1", count: 2, lastUsed: 30 }
            ], applied: [] }
            var latest = DynamicScheme.latestWallpaperForScreen(data, "DP-1")
            Test.same(latest.path, "/wallpapers/one.jpg", "selected output uses its own wallpaper history")
            Test.same(DynamicScheme.latestWallpaperForScreen(data, "DP-2"), null, "another output does not inherit a wallpaper")
            Test.same(DynamicScheme.buildResults(data, "DP-1", true, "", "", null).length, 0, "busy generation does not expose a palette row")
            Test.same(DynamicScheme.buildResults(data, "DP-1", false, "Matugen failed", "", null)[0].kind, "dynamicSchemeError", "errors have explicit result kind")
            Test.same(DynamicScheme.buildResults(data, "DP-2", false, "", "", null)[0].kind, "dynamicSchemeUnavailable", "missing per-screen history has empty state")
        })

        Test.runCase("wallpaper catalog validates local image paths and scopes recent results", function() {
            Test.same(WallpaperPicker.isValidLocalImagePath("/wallpapers/photo.webp"), true, "absolute image path is valid")
            Test.same(WallpaperPicker.isValidLocalImagePath("/wallpapers/../secret"), false, "path traversal is rejected")
            Test.same(WallpaperPicker.isValidLocalImagePath("/wallpapers/"), false, "directory is not an image")
            var state = WallpaperPicker.recordUsage(WallpaperPicker.emptyData(), "/wallpapers/a.png", "DP-1", 100)
            state = WallpaperPicker.recordUsage(state, "/wallpapers/b.png", "HDMI-1", 200)
            Test.same(WallpaperPicker.recentUsageForScreen(state, "DP-1")[0].path, "/wallpapers/a.png", "recent usage is selected-screen scoped")
            Test.same(WallpaperPicker.toggleFavorite(state, "/wallpapers/a.png").favorites[0], "/wallpapers/a.png", "favorite toggle records a valid path")
            Test.same(WallpaperPicker.localFileUrl("/wallpapers/my photo.png"), "file:///wallpapers/my%20photo.png", "local URL encodes spaces")
        })

        Test.runCase("static scheme and variant pickers preserve aliases, active state and order", function() {
            Test.same(SchemePicker.parseQuery("scheme nord").query, "nord", "static theme command extracts its query")
            var schemes = SchemePicker.buildResults("nord", ["Nord", "Gruvbox", "Nord"], "Nord",
                function() { return ["#112233", "#445566"] }, function(name) { return name + " theme" },
                function(text, query) { return text.toLowerCase().indexOf(query) >= 0 ? 10 : -1 }, 10)
            Test.same(schemes.length, 1, "duplicate and non-matching themes are removed")
            Test.same(schemes[0].name, "Nord", "matching theme remains")
            Test.same(schemes[0].isActive, true, "active theme marker is preserved")
            Test.same(SchemeVariantPicker.normalizeVariant("монохром"), "scheme-monochrome", "localized alias normalizes to stable ID")
            Test.same(SchemeVariantPicker.normalizeVariant(""), SchemeVariantPicker.DEFAULT_VARIANT, "empty setting uses default variant")
            Test.same(SchemeVariantPicker.parseQuery("scheme variant expressive").query, "expressive", "canonical scheme variant command parses")
        })

        Test.runCase("Launcher projects normalize IDs, sanitize fields and reorder deterministically", function() {
            var source = [
                { id: "demo project", icon: " x\n", name: " Demo\tApp ", path: "/tmp/demo\npath", ide: "code" },
                { id: "demo-project", icon: "y", name: "Second", path: "/tmp/second", ide: "code" }
            ]
            var rows = Projects.normalize(source)
            Test.same(rows[0].id, "demo-project", "project ID is normalized")
            Test.same(rows[1].id, "demo-project-2", "duplicate ID gets deterministic suffix")
            Test.same(rows[0].name, "Demo App", "project labels are single-line")
            Test.same(Projects.add(rows).length, 3, "add appends a new project")
            Test.same(Projects.update(rows, 0, "name", "  Updated\nName ")[0].name, "Updated Name", "update sanitizes edited field")
            Test.deepSame(Projects.moveTo(rows, 0, 1).map(function(item) { return item.name }), ["Second", "Demo App"], "moveTo changes order")
            Test.same(Projects.remove(rows, 0).length, 1, "remove deletes selected project")
            var ui = projectSettingsSource.text()
            var config = configSource.text()
            var defaults = settingsDefaultsSource.text()
            var apply = settingsApplySource.text()
            Test.check(ui.indexOf("model: Config.launcherProjects instanceof Array ? Config.launcherProjects : []") >= 0,
                       "settings UI binds project rows to the canonical Config model")
            Test.check(config.indexOf('import "js/settings/SettingsLauncherProjects.js" as LauncherProjects') >= 0,
                       "Config imports the canonical projects model")
            Test.check(config.indexOf("property var launcherProjects: SettingsDefaults.value(\"launcherProjects\")") >= 0,
                       "Config initializes projects from canonical model defaults")
            Test.check(defaults.indexOf("launcherProjects: LauncherProjects.defaults()") >= 0,
                       "settings defaults use the canonical projects model")
            Test.check(apply.indexOf("Config.launcherProjects = LauncherProjects.normalize(o.launcherProjects)") >= 0,
                       "settings apply normalizes imported project records")
        })

        Test.finish("launcher-scheme-projects", 5)
    }
}
