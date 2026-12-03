import Quickshell
import QtQml
import "../../../js/settings/SettingsSearch.js" as Search
import "../../../tests/qml/lib/TestAssertions.js" as Test

ShellRoot {
    function ids(items) {
        var result = []
        for (var i = 0; i < items.length; ++i)
            result.push(items[i].id)
        return result.join(",")
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("normalization, generated aliases and setting-key labels", function() {
            Test.same(Search.normalize("Wi‑Fi / Ёлка"), "wi fi елка", "normalization handles punctuation and Ё")
            Test.check(Search.keyTerms("backgroundBlurRadius").indexOf("блюр") >= 0, "background blur alias")
            Test.check(Search.keyTerms("networkSpacing").indexOf("wifi") >= 0, "network spacing alias")
            Test.check(Search.keyTerms("animationDuration").indexOf("анимация") >= 0, "animation duration alias")
            Test.same(Search.humanizeKey("networkRightPadding"), "Network Right Padding", "setting key humanization")
        })

        Test.runCase("multi-token search, page context and result limits", function() {
            var entries = [
                { id: "network/update", label: "Интервал обновления данных", navigationGroupLabel: "Модули", pageLabel: "Сеть", searchText: "Интервал обновления данных Модули Сеть systemMonitorInterval network обновление частота", keyTerms: "systemMonitorInterval" },
                { id: "settings/blur", label: "Размытие фона", navigationGroupLabel: "Внешний вид", pageLabel: "Окно настроек", searchText: "Размытие фона Внешний вид Окно настроек backgroundBlurRadius blur блюр размытие фон", keyTerms: "backgroundBlurRadius" },
                { id: "network/show", label: "Показывать Networks всегда", searchText: "Показывать Networks всегда Сеть network сеть интернет wi fi wifi", keyTerms: "network" }
            ]

            Test.same(ids(Search.search(entries, "интервал обновления", 7)), "network/update", "multi-token search result")
            Test.same(ids(Search.search(entries, "блюр", 7)), "settings/blur", "Russian blur alias result")
            Test.same(ids(Search.search(entries, "wifi", 7)), "network/show", "Wi-Fi alias result")
            Test.same(ids(Search.search(entries, "модули сеть", 7)), "network/update", "navigation context result")
            Test.same(ids(Search.search(entries, "внешний вид окно настроек", 7)), "settings/blur", "settings-window context result")
            Test.same(Search.search(entries, "нет такого параметра", 7).length, 0, "unknown query has no matches")
            Test.same(Search.search(entries, "сеть", 1).length, 1, "result cap is respected")
        })

        Test.runCase("Weather page settings outrank module geometry without hiding module toggles", function() {
            var weatherEntries = [
                { id: "modules/weather-enabled", label: "Погода", pageId: "modules", pageLabel: "Модули", searchText: "Погода Включение модулей modules weather enabled", keyTerms: "weather погода" },
                { id: "modules/weather-X", label: "Погода · X", pageId: "modules", pageLabel: "Модули", searchText: "Погода X Модули modules weather geometry", keyTerms: "weather погода" },
                { id: "modules/weather-Y", label: "Погода · Y", pageId: "modules", pageLabel: "Модули", searchText: "Погода Y Модули modules weather geometry", keyTerms: "weather погода" },
                { id: "modules/weather-width", label: "Погода · Ширина", pageId: "modules", pageLabel: "Модули", searchText: "Погода Ширина Модули modules weather geometry", keyTerms: "weather погода" },
                { id: "modules/weather-height", label: "Погода · Высота", pageId: "modules", pageLabel: "Модули", searchText: "Погода Высота Модули modules weather geometry", keyTerms: "weather погода" },
                { id: "weather/now-interval", label: "Погода сейчас (мин)", pageId: "weather", pageLabel: "Погода", searchText: "Погода сейчас интервал Модули weather weatherNowIntervalMinutes", keyTerms: "weather погода температура прогноз" },
                { id: "weather/hourly-interval", label: "Погода по часам (мин)", pageId: "weather", pageLabel: "Погода", searchText: "Погода по часам интервал weather weatherHourlyIntervalMinutes", keyTerms: "weather погода температура прогноз" },
                { id: "weather/daily-interval", label: "Погода по дням (мин)", pageId: "weather", pageLabel: "Погода", searchText: "Погода по дням интервал weather weatherDailyIntervalMinutes", keyTerms: "weather погода температура прогноз" },
                { id: "weather/temp-width", label: "Левый · температура", pageId: "weather", pageLabel: "Погода", searchText: "Левый температура Погода weatherTempColumnWidth", keyTerms: "weather погода температура прогноз" },
                { id: "weather/wind-width", label: "Правый · ветер", pageId: "weather", pageLabel: "Погода", searchText: "Правый ветер Погода weatherWindColumnWidth", keyTerms: "weather погода температура прогноз" },
                { id: "weather/icon-size", label: "Размер иконки", pageId: "weather", pageLabel: "Погода", searchText: "Размер иконки Погода weatherIconSize", keyTerms: "weather погода температура прогноз" }
            ]
            var weatherResults = Search.search(weatherEntries, "погода", 40)
            var nowIndex = -1
            var genericIndex = -1
            var geometryIndex = -1
            var hasEnabled = false
            for (var i = 0; i < weatherResults.length; ++i) {
                if (weatherResults[i].id === "weather/now-interval") nowIndex = i
                if (weatherResults[i].id === "weather/temp-width") genericIndex = i
                if (weatherResults[i].id === "modules/weather-X") geometryIndex = i
                if (weatherResults[i].id === "modules/weather-enabled") hasEnabled = true
            }
            Test.check(nowIndex >= 0, "weather page interval remains searchable")
            Test.check(genericIndex >= 0, "weather page generic-label setting remains searchable")
            Test.check(nowIndex >= 0 && geometryIndex >= 0 && nowIndex < geometryIndex, "weather settings rank above module geometry")
            Test.check(genericIndex >= 0 && geometryIndex >= 0 && genericIndex < geometryIndex, "generic weather setting receives page ranking")
            Test.check(hasEnabled, "module enable toggle remains searchable")
            Test.check(weatherResults.length > 7, "search returns more than seven matches")
        })

        Test.finish("settings-search-index", 3)
    }
}
