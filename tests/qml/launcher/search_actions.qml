import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/launcher/LauncherBuiltinActions.js" as BuiltinActions
import "../../../js/launcher/LauncherCustomActions.js" as CustomActions
import "../../../js/launcher/LauncherSearchScoring.js" as SearchScoring
import "../../../js/launcher/LauncherAppSearch.js" as AppSearch
import "../../../js/settings/SettingsPageRegistry.js" as SettingsPageRegistry
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigationSource; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("built-in action catalog exposes stable independent IDs", function() {
            Test.same(BuiltinActions.tabActions.length, 10, "ten launcher tabs are independently addressable")
            Test.same(BuiltinActions.toolActions.length, 7, "seven built-in tools are independently addressable")
            Test.same(BuiltinActions.knownIds().length, 17, "known IDs contain both catalogs")
            Test.same(BuiltinActions.isEnabled([], "tool.emoji"), true, "missing setting defaults to enabled")
            Test.same(BuiltinActions.isEnabled(["tool.unicode"], "tool.emoji"), true, "Unicode toggle does not hide emoji")
            Test.same(BuiltinActions.isEnabled(["tool.emoji"], "tool.unicode"), true, "emoji toggle does not hide Unicode")
            Test.deepSame(BuiltinActions.normalizeDisabledIds(["tab.apps", "tab.apps", "unknown", null]), ["tab.apps"], "saved IDs are normalized")
        })

        Test.runCase("built-in action toggles only mutate their own stable ID", function() {
            var disabled = BuiltinActions.setEnabled([], "tab.network", false)
            Test.deepSame(disabled, ["tab.network"], "disable adds one ID")
            Test.same(BuiltinActions.isEnabled(disabled, "tab.network"), false, "disabled action is hidden")
            Test.same(BuiltinActions.isEnabled(disabled, "tab.apps"), true, "unrelated action remains enabled")
            Test.deepSame(BuiltinActions.setEnabled(disabled, "tab.network", true), [], "enable removes its ID")
            Test.deepSame(BuiltinActions.setEnabled(disabled, "not-known", false), disabled, "unknown action is ignored")
            var launcher = launcherSource.text()
            Test.check(launcher.indexOf("builtinActionEnabled(actionId)") >= 0, "Launcher uses a canonical enabled gate")
            Test.check(settingsSource.text().indexOf("setBuiltinActionEnabled(actionId, enabled)") >= 0, "Settings exposes the matching action control")
        })

        Test.runCase("fuzzy scoring keeps exact, prefix, substring and strict modes ordered", function() {
            var exact = SearchScoring.fuzzyScore("Firefox", "firefox", true)
            var prefix = SearchScoring.fuzzyScore("Firefox Browser", "fire", true)
            var fuzzy = SearchScoring.fuzzyScore("Firefox Browser", "fx", true)
            Test.check(exact > prefix && prefix > 0, "exact match outranks prefix match")
            Test.check(fuzzy >= 0, "fuzzy mode accepts gapped name matches")
            Test.same(SearchScoring.fuzzyScore("Firefox Browser", "fx", false), -1, "strict mode rejects gapped matches")
            Test.same(SearchScoring.fuzzyScore("Firefox Browser", "fire", false) >= 0, true, "strict mode preserves prefix matches")
        })

        Test.runCase("custom action search filters disabled entries and searches command metadata", function() {
            var actions = [
                { id: "firefox", name: "Firefox", command: "firefox --new-window", description: "Web browser" },
                { id: "terminal", name: "Terminal", command: "kitty", description: "Shell tools", enabled: false },
                { id: "broken", name: "Broken", command: "", description: "Missing command" }
            ]
            var parsed = CustomActions.parseQuery(": fire")
            Test.same(parsed.active, true, "colon prefix activates custom-action search")
            Test.same(parsed.query, "fire", "query is trimmed")
            var rows = CustomActions.buildResults(actions, "fire", SearchScoring.fuzzyScore, 10, false)
            Test.same(rows.length, 1, "disabled and invalid actions are omitted")
            Test.same(rows[0].actionId, "firefox", "command text participates in matching")
            Test.same(CustomActions.buildResults(actions, "", SearchScoring.fuzzyScore, 0, false).length, 0, "empty search stays closed by default")
        })

        Test.runCase("special application queries select metadata and terminal applications", function() {
            var category = AppSearch.parseSpecialQuery("@c Utilities")
            Test.same(category.property, "categories", "category selector searches categories")
            Test.same(category.query, "Utilities", "special query preserves search text")
            Test.same(AppSearch.parseSpecialQuery("@cUtilities"), null, "selector requires a separator")
            var terminalQuery = AppSearch.parseSpecialQuery("@t Terminal")
            Test.same(terminalQuery.terminalOnly, true, "terminal selector is marked terminal-only")
            var app = { id: "kitty.desktop", name: "Kitty", categories: ["Utility"], runInTerminal: true }
            Test.check(AppSearch.scoreApplication(app, "@c Utility", true) >= 0, "category metadata is searchable")
            Test.same(AppSearch.scoreApplication(app, "@t Kitty", true) >= 0, true, "terminal app matches terminal selector")
            app.runInTerminal = false
            Test.same(AppSearch.scoreApplication(app, "@t Kitty", true), -1, "non-terminal app is excluded")
            Test.deepSame(SettingsPageRegistry.subtabsForPageId("launcherSearch"), ["Приложения", "Действия", "Схемы", "Обои"],
                          "search page keeps its four dedicated subtabs")
            Test.same(SettingsPageRegistry.navigationGroupIdForTabId("launcherSearch"), "launcher", "search page remains in Launcher folder")
            var navigation = navigationSource.text()
            Test.check(navigation.indexOf("function settingsSubTabChangeSpec(pageId, sub)") >= 0, "dirty-state scope is defined centrally")
            Test.check(navigation.indexOf("function launcherPageHasChanges(pageId)") >= 0, "Launcher page dirty marker has its own scope")
            Test.check(settingsSource.text().indexOf("launcherFuzzySearchActions") >= 0, "fuzzy search preference is exposed in settings")
        })

        Test.finish("launcher-search-actions", 5)
    }
}
