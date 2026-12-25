import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as Registry
import "../../../js/settings/SettingsSubTabScopes.js" as SubTabScopes
import "../../../js/settings/SettingsDirtyState.js" as DirtyState
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: searchController; path: Qt.resolvedUrl("../../../components/settings/SettingsSearchController.qml"); blockLoading: true; printErrors: false }
    FileView { id: pageContent; path: Qt.resolvedUrl("../../../components/settings/SettingsPageContent.qml"); blockLoading: true; printErrors: false }
    FileView { id: mopidyPage; path: Qt.resolvedUrl("../../../components/settings/pages/SettingsMopidyPage.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerPage; path: Qt.resolvedUrl("../../../components/settings/pages/SettingsPlayerPage.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigationController; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: powerWindowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsPowerWindowSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()
        var tabs = Registry.tabDefinitions()
        var groups = Registry.navigationGroupDefinitions()
        var routes = Registry.otherPageDefinitions()
        var allSearchSources = searchController.text() + "\n" + pageContent.text() + "\n"
            + mopidyPage.text() + "\n" + playerPage.text() + "\n" + launcherSection.text() + "\n" + powerWindowSection.text()

        Test.runCase("stable route catalog owns all shared pages and Save/Reset scopes", function() {
            Test.same(groups.length, 7, "seven navigation groups remain canonical")
            Test.same(tabs.length, 29, "all 29 stable page IDs remain registered")
            var ids = tabs.map(function(page) { return page.id })
            Test.same(new Set(ids).size, tabs.length, "page IDs remain unique")
            Test.same(routes.length, 27, "27 pages use shared page host and route metadata")
            for (var i = 0; i < routes.length; ++i)
                Test.same(Registry.saveScopeForPageId(routes[i].id, 0), routes[i].saveScope,
                          routes[i].id + " resolves the Save/Reset scope declared by its route")
            Test.same(Registry.saveScopeForPageId("modules", 0), "", "Modules remains a special-page scope")
            Test.same(Registry.saveScopeForPageId("themes", 0), "", "Themes remains a special-page scope")
            var expectedRouteIds = ids.filter(function(id) { return id !== "modules" && id !== "themes" }).sort()
            var actualRouteIds = routes.map(function(page) { return page.id }).sort()
            Test.deepSame(actualRouteIds, expectedRouteIds, "every non-special page has exactly one shared route")
        })

        Test.runCase("page roots, subtab keywords and DND metadata stay aligned", function() {
            for (var i = 0; i < tabs.length; ++i)
                Test.check(allSearchSources.indexOf("settings-search-page:" + tabs[i].id) >= 0,
                           tabs[i].id + " has a search/navigation page root")

            for (var r = 0; r < routes.length; ++r) {
                var page = routes[r]
                var keywords = Registry.SUBTAB_KEYWORDS[page.id]
                if (page.subTabs.length === 0) {
                    Test.check(!keywords || keywords.length === 0, page.id + " has no orphaned keyword entries")
                    continue
                }
                Test.check(Array.isArray(keywords), page.id + " has keyword metadata")
                Test.same(keywords.length, page.subTabs.length, page.id + " keyword count matches visible subtabs")
                for (var k = 0; k < page.subTabs.length; ++k) {
                    Test.check(Array.isArray(keywords[k]), page.id + "." + k + " keyword list is an array")
                    Test.check(keywords[k].every(function(value) { return typeof value === "string" && value.trim() }),
                               page.id + "." + k + " contains only non-empty search aliases")
                }
            }
            var keywordPageIds = Object.keys(Registry.SUBTAB_KEYWORDS)
            for (var q = 0; q < keywordPageIds.length; ++q) {
                var pageId = keywordPageIds[q]
                var keywordPage = routes.find(function(item) { return item.id === pageId })
                Test.check(!!keywordPage, pageId + " keyword metadata has a registered shared page")
                Test.same(Registry.SUBTAB_KEYWORDS[pageId].length, keywordPage.subTabs.length,
                          pageId + " has no orphaned or missing keyword entries")
            }
            var dndMeta = Registry.subTabMetadataForPageId("notificationsDnd")
            Test.deepSame(dndMeta.map(function(item) { return item.label }), ["Приложения", "История"],
                          "DND subtabs keep their registered labels")
            Test.check(dndMeta[0].keywords.indexOf("исключения приложений") >= 0,
                       "DND application-rule aliases belong to Applications")
            Test.check(dndMeta[1].keywords.indexOf("история уведомлений") >= 0,
                       "notification-history aliases belong to History")
        })

        Test.runCase("each visible subtab has an exact production dirty selector", function() {
            var pagesWithScopedSubtabs = [
                "timers", "player", "weather", "cava", "cpuRam", "network", "volume", "osd",
                "calendar", "settingsWindow", "mopidy", "hotkeys", "launcher", "launcherSearch",
                "launcherActions", "notifications", "notificationsDnd"
            ]
            for (var p = 0; p < pagesWithScopedSubtabs.length; ++p) {
                var pageId = pagesWithScopedSubtabs[p]
                var page = routes.find(function(item) { return item.id === pageId })
                Test.check(!!page, pageId + " route exists")
                for (var sub = 0; sub < page.subTabs.length; ++sub)
                    Test.check(!!SubTabScopes.changeSpec(pageId, sub), pageId + " subtab " + sub + " has a selector")
                Test.same(SubTabScopes.changeSpec(pageId, page.subTabs.length), null,
                          pageId + " has no selector beyond registered subtabs")
            }
            Test.same(SubTabScopes.changeSpec("general", 0), null,
                      "General profile/storage subtabs have no unrelated scoped dirty marker")
            Test.check(navigationController.text().indexOf("return SettingsSubTabScopes.changeSpec(pageId, sub)") >= 0,
                       "navigation controller delegates to the tested selector module")
        })

        Test.runCase("sidebar dirty-state dispatch uses shared Save/Reset scope families", function() {
            Test.check(navigationController.text().indexOf("return SettingsDirtyState.settingsTabHasChanges(root, settings, id)") >= 0,
                       "navigation controller delegates sidebar dirty state to the tested helper")
            var dirtyCalls = []
            var dirtyReturnAtCall = 1
            var dirtyRoot = {
                host: { profileController: { hasActiveProfile: true } },
                launcherPageHasChanges: function(pageId) { return "launcher:" + pageId },
                settingsSubTabChangeSpec: function(pageId, index) { return { pageId: pageId, index: index } }
            }
            var dirtySettings = {
                hasResetChanges: function(scope, spec) {
                    dirtyCalls.push([scope, spec])
                    return dirtyCalls.length === dirtyReturnAtCall
                }
            }
            var expectedDirtyScopes = {
                modules: "modules", dashboard: "dashboard", themes: "themes", interface: "general", hotkeys: "hotkeys",
                timers: "timer", player: "player", mopidy: "mopidy", weather: "weather", cava: "cava",
                cpuRam: "cpu", network: "network", volume: "volume", osd: "osd", calendar: "calendar",
                time: "clock", settingsWindow: "settingsWindow"
            }
            for (var t = 0; t < tabs.length; ++t) {
                var tab = tabs[t]
                dirtyCalls = []
                dirtyReturnAtCall = tab.id === "notificationsDnd" ? 2 : (tab.id === "notifications" ? 4 : 1)
                var result = DirtyState.settingsTabHasChanges(dirtyRoot, dirtySettings, tab.id)
                if (tab.id.indexOf("launcher") === 0) {
                    Test.same(result, "launcher:" + tab.id, tab.id + " uses its local Launcher dirty-state selector")
                } else if (tab.id === "notifications" || tab.id === "notificationsDnd") {
                    var count = tab.id === "notificationsDnd" ? 2 : 4
                    Test.same(dirtyCalls.length, count, tab.id + " reaches its last dirty subtab")
                    Test.deepSame(dirtyCalls[count - 1][1], { pageId: tab.id, index: count - 1 },
                                  tab.id + " checks the final subtab index")
                    Test.same(result, true, tab.id + " reports matching Notifications changes")
                } else if (tab.id === "general") {
                    Test.same(result, false, "General profile/storage page has no unrelated sidebar scope")
                } else {
                    Test.check(Object.prototype.hasOwnProperty.call(expectedDirtyScopes, tab.id),
                               tab.id + " has a declared sidebar dirty scope")
                    Test.same(result, true, tab.id + " reports its expected scope")
                    Test.deepSame(dirtyCalls[0], [expectedDirtyScopes[tab.id], undefined],
                                  tab.id + " uses the same scope family as Save/Reset")
                }
            }
            dirtyRoot.host.profileController.hasActiveProfile = false
            Test.same(DirtyState.settingsTabHasChanges(dirtyRoot, dirtySettings, "interface"), false,
                      "sidebar dirty state stays hidden without an active profile")
        })

        Test.finish("settings-page-route-scope", 4)
    }
}
