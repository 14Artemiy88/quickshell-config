import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as Registry
import "../../../js/settings/SettingsSearch.js" as Search
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: controllerSource; path: Qt.resolvedUrl("../../../components/settings/SettingsSearchController.qml"); blockLoading: true; printErrors: false }

    function ids(items) {
        var result = []
        for (var i = 0; i < items.length; ++i)
            result.push(items[i].id)
        return result
    }

    function findId(items, label) {
        for (var i = 0; i < items.length; ++i) {
            if (items[i].label === label)
                return items[i].id
        }
        return ""
    }

    Component.onCompleted: {
        Test.begin()

        var pages = []
        var entries = []
        var playerTabs = []
        var osdTabs = []
        var cpuTabs = []
        var queryIds = function(query) { return ids(Search.search(entries, query, 50)) }

        Test.runCase("all canonical pages and subtabs expose searchable synonym metadata", function() {
            pages = Registry.pageMetadataCatalog()
            playerTabs = Registry.pageMetadataForId("player").subTabs
            osdTabs = Registry.pageMetadataForId("osd").subTabs
            cpuTabs = Registry.pageMetadataForId("cpuRam").subTabs
            Test.same(pages.length, 35, "all 35 settings pages participate in synonym search")

            var subtabCount = 0
            var keywordPageCount = 0
            for (var pageIndex = 0; pageIndex < pages.length; ++pageIndex) {
                var page = pages[pageIndex]
                Test.check(page.keywords.length >= 3, page.id + " has useful page-level aliases")
                keywordPageCount += page.keywords.length
                var pageKeywords = page.keywords.join(" ")
                var subtabs = page.subTabs || []
                if (subtabs.length === 0) {
                    entries.push({
                        id: page.id + "/page", label: page.defaultLabel, pageId: page.id,
                        pageLabel: page.defaultLabel, pageKeywords: pageKeywords,
                        keywords: pageKeywords, keyTerms: pageKeywords,
                        searchText: [page.defaultLabel, page.id, pageKeywords].join(" ")
                    })
                }
                for (var subIndex = 0; subIndex < subtabs.length; ++subIndex) {
                    var subtab = subtabs[subIndex]
                    Test.check(Array.isArray(subtab.keywords), subtab.id + " exposes keyword list")
                    Test.check(subtab.keywords.length >= 2, subtab.id + " has targeted aliases")
                    var aliases = subtab.keywords.join(" ")
                    entries.push({
                        id: subtab.id, label: subtab.label, pageId: page.id,
                        pageLabel: page.defaultLabel, pageKeywords: pageKeywords,
                        subTabLabel: subtab.label, keywords: [pageKeywords, aliases].join(" "),
                        keyTerms: [pageKeywords, aliases].join(" "),
                        searchText: [page.defaultLabel, page.id, pageKeywords, subtab.label, aliases].join(" ")
                    })
                    subtabCount++
                }
            }
            Test.check(subtabCount >= 73, "all registered subtabs expose targeted synonyms")
            Test.check(keywordPageCount >= 90, "page synonym catalogue has broad coverage")
        })

        Test.runCase("Russian and English aliases find their page and dedicated subtabs", function() {
            Test.check(queryIds("оперативка").some(function(id) { return id.indexOf("cpuRam.") === 0 }), "everyday RAM wording finds CPU/RAM settings")
            Test.check(queryIds("озу").some(function(id) { return id.indexOf("cpuRam.") === 0 }), "common OZU abbreviation finds CPU/RAM settings")
            Test.check(queryIds("скорость сети").some(function(id) { return id.indexOf("network.") === 0 }), "network wording finds Network settings")
            Test.check(queryIds("wifi ethernet").some(function(id) { return id.indexOf("network.") === 0 }), "wireless and wired terms find Network settings")
            Test.check(queryIds("музыкальный плеер").some(function(id) { return id.indexOf("player.") === 0 }), "media player synonym finds Player settings")
            Test.check(queryIds("визуализатор").some(function(id) { return id.indexOf("cava.") === 0 }), "audio visualizer synonym finds CAVA settings")
            Test.check(queryIds("всплывающие сообщения").some(function(id) { return id.indexOf("notifications.") === 0 }), "popup synonym finds Notifications settings")
            Test.check(queryIds("панель задач").indexOf("barApplications/page") >= 0, "taskbar wording finds the Bar Applications page")
            Test.check(queryIds("непрочитанные письма gmail").indexOf("barGmail/page") >= 0, "Gmail unread wording finds the Bar Gmail page")

            var playerRemainingId = findId(playerTabs, "Оставшееся время")
            Test.check(queryIds("время до конца").indexOf(playerRemainingId) >= 0, "remaining-time alias finds Player subtab")
            Test.check(queryIds("экранный индикатор громкости").indexOf(findId(osdTabs, "Громкость")) >= 0, "volume OSD alias finds dedicated subtab")
            Test.check(queryIds("смена трека osd").indexOf(findId(osdTabs, "Плеер")) >= 0, "media OSD alias finds dedicated subtab")
            Test.check(queryIds("индикатор dnd").indexOf(findId(osdTabs, "Не беспокоить")) >= 0, "DND OSD alias finds dedicated subtab")
            Test.check(queryIds("топ процессов").indexOf(findId(cpuTabs, "Top Apps")) >= 0, "Top Apps alias finds its subsection")
            Test.check(queryIds("полоса воспроизведения").indexOf(findId(playerTabs, "Прогресс")) >= 0, "progress alias finds Player progress section")
            Test.same(queryIds("совершенно несуществующая настройка").length, 0, "unknown terms do not generate false matches")
        })

        Test.runCase("match explanations and controller page-context scoring remain connected", function() {
            var cpuEntry = null
            for (var entryIndex = 0; entryIndex < entries.length; ++entryIndex) {
                if (entries[entryIndex].id.indexOf("cpuRam.") === 0) {
                    cpuEntry = entries[entryIndex]
                    break
                }
            }
            Test.check(cpuEntry !== null && Search.explainMatch(cpuEntry, "оперативка").indexOf("оперативка") >= 0,
                       "match explanation identifies the matching alias")
            var source = controllerSource.text()
            Test.check(source.indexOf("pageKeywords: pageKeywords") >= 0,
                       "controller preserves page-level keywords in every indexed control")
            Test.check(source.indexOf('keyTerms: [targetKey, explicitId, keyTerms, keywords].join(" ")') >= 0,
                       "page and subtab aliases participate in the effective key-term text")
        })

        Test.finish("settings-search-synonyms", 3)
    }
}
