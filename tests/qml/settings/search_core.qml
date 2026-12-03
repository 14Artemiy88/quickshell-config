import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsSearch.js" as Search
import "../../../js/settings/SettingsLauncherProjects.js" as Projects
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: launcherSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: generalSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsGeneralSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: timerSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsTimersSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsPlayerSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: windowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("dynamic setting and Launcher project identities survive edits, reorder and persistence", function() {
            var legacy = Projects.normalize([
                { name: "One", path: "/one", ide: "code" },
                { name: "Two", path: "/two", ide: "nvim" }
            ])
            Test.deepSame(legacy.map(function(item) { return item.id }), ["project-1", "project-2"], "legacy projects receive deterministic IDs")
            var moved = Projects.moveTo(legacy, 0, 1)
            Test.deepSame(moved.map(function(item) { return item.id }), ["project-2", "project-1"], "reorder preserves identity")
            var renamed = Projects.update(moved, 1, "name", "Renamed")
            Test.same(renamed[1].id, "project-1", "rename preserves project ID")
            var persisted = Projects.normalize(JSON.parse(JSON.stringify(renamed)))
            var added = Projects.add(persisted)
            Test.same(added.length, 3, "adding a project appends a new record")
            Test.same(Projects.remove(added, 0)[0].id, "project-1", "removing a neighbour keeps the remaining stable ID")
            Test.deepSame(Projects.normalize([{ id: "same" }, { id: "same" }]).map(function(item) { return item.id }),
                          ["same", "same-2"], "duplicate legacy IDs become unique")
            Test.check(launcherSection.text().indexOf('settingsSearchId: "launcher.project." + String(projectSettingsCard.modelData.id)') >= 0,
                       "project controls use their model identity")
            Test.check(generalSection.text().indexOf('settingsSearchId: "storage-path." + String(modelData.id)') >= 0,
                       "storage paths use stable IDs")
            Test.check(timerSection.text().indexOf('settingsSearchId: "timers.icon." + String(modelData) + ".enabled"') >= 0,
                       "timer icon controls use semantic keys")
            Test.check(playerSection.text().indexOf('settingsSearchId: "player.backend." + String(model.backendId)') >= 0,
                       "player backend controls use backend identity")
            Test.check(windowSection.text().indexOf('settingsSearchId: "settings-navigation.page-label." + String(modelData.id)') >= 0,
                       "navigation page labels use stable page IDs")
        })

        Test.runCase("search normalization and aliases remain bilingual", function() {
            Test.same(Search.normalize("Wi‑Fi / Ёлка"), "wi fi елка", "punctuation and Ё normalization")
            Test.check(Search.keyTerms("backgroundBlurRadius").indexOf("блюр") >= 0, "blur has Russian aliases")
            Test.check(Search.keyTerms("networkSpacing").indexOf("wifi") >= 0, "network spacing includes Wi-Fi aliases")
            Test.check(Search.keyTerms("animationDuration").indexOf("анимация") >= 0, "animation duration has Russian aliases")
            Test.same(Search.humanizeKey("networkRightPadding"), "Network Right Padding", "camel case keys are humanized")
        })

        Test.runCase("multi-token search respects complete queries and page context", function() {
            var entries = [
                { id: "network/update", label: "Интервал обновления данных", pageId: "network", pageLabel: "Сеть", searchText: "интервал обновления сеть systemMonitorInterval", keyTerms: "systemMonitorInterval" },
                { id: "settings/blur", label: "Размытие фона", pageId: "settingsWindow", pageLabel: "Окно настроек", searchText: "блюр размытие фон окно настроек backgroundBlurRadius", keyTerms: Search.keyTerms("backgroundBlurRadius") },
                { id: "network/show", label: "Показывать Networks всегда", pageId: "network", pageLabel: "Сеть", searchText: "показывать networks всегда сеть интернет wi fi wifi", keyTerms: "network" }
            ]
            Test.same(Search.search(entries, "интервал обновления", 7)[0].id, "network/update", "all query tokens must match")
            Test.same(Search.search(entries, "блюр", 7)[0].id, "settings/blur", "Russian alias finds blur setting")
            Test.same(Search.search(entries, "wifi", 7)[0].id, "network/show", "Wi-Fi alias finds network control")
            Test.same(Search.search(entries, "модули сеть", 7).length, 0, "query cannot match tokens absent from an entry")
            Test.same(Search.search(entries, "нет такого параметра", 7).length, 0, "unknown query returns no matches")
            Test.same(Search.search(entries, "сеть", 1).length, 1, "result limit is honored")
        })

        Test.runCase("Weather page context ranks real page controls above generic module geometry", function() {
            var entries = [
                { id: "modules/weather-enabled", label: "Погода", pageId: "modules", pageLabel: "Модули", searchText: "погода включение modules weather enabled", keyTerms: "weather погода" },
                { id: "modules/weather-X", label: "Погода · X", pageId: "modules", pageLabel: "Модули", searchText: "погода x модули modules weather geometry", keyTerms: "weather погода" },
                { id: "weather/now-interval", label: "Погода сейчас (мин)", pageId: "weather", pageLabel: "Погода", searchText: "погода сейчас интервал weatherNowIntervalMinutes", keyTerms: "weather погода температура прогноз" },
                { id: "weather/temp-width", label: "Левый · температура", pageId: "weather", pageLabel: "Погода", searchText: "левый температура погода weatherTempColumnWidth", keyTerms: "weather погода температура прогноз" }
            ]
            var results = Search.search(entries, "погода", 40)
            Test.check(results.length > 1, "search returns more than one matching setting")
            Test.check(results[0].pageId === "weather", "page-specific results rank before generic module geometry")
            Test.check(results.some(function(item) { return item.id === "weather/now-interval" }), "weather page interval is searchable")
            Test.check(results.some(function(item) { return item.id === "modules/weather-enabled" }), "module enable toggle remains searchable")
        })

        Test.runCase("match cycling wraps within the active page and handles missing matches", function() {
            var entries = [
                { id: "weather/a", pageId: "weather" }, { id: "mopidy/a", pageId: "mopidy" },
                { id: "weather/b", pageId: "weather" }, { id: "weather/c", pageId: "weather" },
                { id: "player/a", pageId: "player" }
            ]
            Test.same(Search.cycleIndex(entries, "weather", "", 1), 0, "forward starts at first local match")
            Test.same(Search.cycleIndex(entries, "weather", "", -1), 3, "reverse starts at last local match")
            Test.same(Search.cycleIndex(entries, "weather", "weather/a", 1), 2, "forward advances to next page-local result")
            Test.same(Search.cycleIndex(entries, "weather", "weather/c", 1), 0, "forward wraps around")
            Test.same(Search.cycleIndex(entries, "weather", "weather/a", -1), 3, "reverse wraps around")
            Test.same(Search.cycleIndex(entries, "mopidy", "weather/a", 1), 1, "cycling remains on the requested page")
            Test.same(Search.cycleIndex(entries, "missing", "", 1), -1, "page without results is a no-op")
        })

        Test.finish("settings-search-core", 5)
    }
}
