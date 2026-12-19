import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsSearch.js" as Search
import "../../../js/settings/SettingsSearchRouting.js" as SearchRouting
import "../../../js/settings/SettingsPageRegistry.js" as PageRegistry
import "../../../js/settings/SettingsApplyCore.js" as ApplyCore
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../../../js/settings/SettingsProfiles.js" as Profiles
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: controller; path: Qt.resolvedUrl("../../../components/settings/SettingsSearchController.qml"); blockLoading: true; printErrors: false }
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigation.qml"); blockLoading: true; printErrors: false }
    FileView { id: pageHost; path: Qt.resolvedUrl("../../../components/settings/SettingsPageHost.qml"); blockLoading: true; printErrors: false }
    FileView { id: folder; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsNavigationFolder.qml"); blockLoading: true; printErrors: false }
    FileView { id: highlight; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsSearchHighlight.qml"); blockLoading: true; printErrors: false }
    FileView { id: config; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: fontField; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsFontField.qml"); blockLoading: true; printErrors: false }
    FileView { id: mopidyIcons; path: Qt.resolvedUrl("../../../components/settings/sections/mopidy/SettingsMopidyIconsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: iconStyleEditor; path: Qt.resolvedUrl("../../../components/settings/groups/SettingsIconStyleEditor.qml"); blockLoading: true; printErrors: false }
    FileView { id: tabBase; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsTabBase.qml"); blockLoading: true; printErrors: false }
    FileView { id: windowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaults; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("breadcrumbs collapse duplicate adjacent labels and expose the full route", function() {
            var source = controller.text()
            Test.check(source.indexOf("function settingsSearchBreadcrumb(entry)") >= 0, "breadcrumb helper exists")
            Test.check(source.indexOf("navigationGroupLabel") >= 0 && source.indexOf("subTabLabel") >= 0, "breadcrumb includes group and subtab context")
            Test.check(source.indexOf("navigationPath: root.settingsSearchBreadcrumb({") >= 0, "index entries store the canonical breadcrumb")
            Test.check(source.indexOf('lines.push("• " + (breadcrumb || match.label) + "\\n  "') >= 0, "ancestor hints show the breadcrumb")
            Test.check(source.indexOf('+ SettingsSearch.explainMatch(match, root.settingsSearchQuery)') >= 0, "ancestor breadcrumb retains the match explanation")
            Test.check(source.indexOf("root.settingsSearchBreadcrumb(match)") >= 0, "matched hints resolve their route")
            Test.check(navigation.text().indexOf("settingsSearchNavigationGroupMatchHint(groupId)") >= 0, "folder tooltip receives group hint")
            Test.check(pageHost.text().indexOf("settingsSearchSubTabMatchHint") >= 0, "subtab tooltip receives its hint")
        })

        Test.runCase("SettingsGroup page roots retain subtab route, wallpaper heading and breadcrumb search", function() {
            var pageRoot = {
                objectName: "settings-search-page:launcherSearch",
                settingsSearchSubTabIndex: 3,
                heading: "Обои рабочего стола"
            }
            var wallpaperField = { parent: pageRoot }
            var metadata = PageRegistry.pageMetadataForId("launcherSearch")
            var subTabIndex = SearchRouting.subTabIndex(wallpaperField, pageRoot)
            var groupHeading = SearchRouting.groupHeading(wallpaperField, pageRoot)
            var subTab = metadata.subTabs[subTabIndex]
            var entry = {
                label: "Папка с изображениями",
                group: groupHeading,
                navigationGroupLabel: metadata.navigationGroupLabel,
                pageId: "launcherSearch",
                pageLabel: metadata.label,
                subTabIndex: subTabIndex,
                subTabLabel: subTab.label,
                searchText: ["Папка с изображениями", groupHeading, metadata.navigationGroupLabel,
                    metadata.label, subTab.label].join(" ")
            }
            var matches = Search.search([entry], "Обои", 10)

            Test.same(subTabIndex, 3, "a SettingsGroup used as page root contributes its own subtab route")
            Test.same(groupHeading, "Обои рабочего стола", "the searchable page root heading remains search context")
            Test.same(subTab.label, "Обои", "Launcher Search metadata resolves the Wallpapers subtab")
            Test.same(matches.length, 1, "typing Обои finds controls inside the Launcher Wallpapers subtab")
            Test.same(matches[0].subTabIndex, 3, "the match is attributed to the Wallpapers subtab for its highlight/count")
            Test.same([
                metadata.navigationGroupLabel, metadata.label, subTab.label,
                groupHeading, entry.label
            ].join(" › "), "Лаунчер › Поиск › Обои › Обои рабочего стола › Папка с изображениями",
                "the search route identifies the Launcher page and exact subtab")
            Test.check(controller.text().indexOf("return SettingsSearchRouting.groupHeading(item, pageRoot)") >= 0,
                "the search controller uses the root-aware heading resolver")
            Test.check(pageHost.text().indexOf("settingsSearchSubTabMatchCount(root.host.currentPageId, index)") >= 0,
                "the resolved subtab index feeds the visible match count and highlight")
        })

        Test.runCase("search highlighting marks current target and ancestors without leaving the page", function() {
            var source = controller.text()
            Test.check(source.indexOf("function applySettingsSearchHighlights()") >= 0, "highlight pass exists")
            Test.check(source.indexOf("current.settingsSearchHighlighted = true") >= 0, "matched control and ancestors get highlight state")
            Test.check(source.indexOf("current.settingsSearchCurrentMatch") >= 0, "active result is distinguished from other matches")
            Test.check(source.indexOf("root.host.currentPageId = entry.pageId") >= 0, "navigation changes only after an explicit selected result")
            Test.check(source.indexOf("root.host.currentPageSubTabIndex = subTabIndex") >= 0, "selected result routes to the matching inner subtab")
            Test.check(source.indexOf("Qt.callLater(function()") >= 0, "subtab navigation waits until page content is ready")
            Test.check(source.indexOf("root.host.currentPageId === pageId") >= 0, "deferred navigation verifies that the page did not change")
            var navStart = source.indexOf("function openSettingsSearchResult(entry)")
            var navEnd = source.indexOf("function handleSettingsSearchKey(event)", navStart)
            var navBlock = navStart >= 0 && navEnd > navStart ? source.slice(navStart, navEnd) : ""
            Test.check(navBlock.length > 0, "selected-result handler can be located")
            Test.check(navBlock.indexOf('settingsSearchQuery = ""') < 0, "opening a result does not clear the search query")
            Test.check(widget.text().indexOf("settingsSearchPopup") < 0, "floating search result popup remains removed")
            Test.check(highlight.text().indexOf("SettingsToolTip {") >= 0
                       && highlight.text().indexOf("text: root.matchHint") >= 0, "shared highlight shows semantic match explanation through the shared tooltip primitive")
            Test.check(folder.text().indexOf("root.searchMatchHint") >= 0, "navigation folder exposes its match explanation")
        })

        Test.runCase("match counts are exposed independently for page, group and subtab", function() {
            var source = controller.text()
            Test.check(source.indexOf("function settingsSearchCountMatches(predicate)") >= 0, "shared match counter exists")
            Test.check(source.indexOf("function settingsSearchPageMatchCount(pageId)") >= 0, "page count exists")
            Test.check(source.indexOf("function settingsSearchNavigationGroupMatchCount(groupId)") >= 0, "group count exists")
            Test.check(source.indexOf("function settingsSearchSubTabMatchCount(pageId, subTabIndex)") >= 0, "subtab count exists")
            Test.check(widget.text().indexOf("function settingsSearchPageMatchCount(pageId)") >= 0, "widget forwards page count")
            Test.check(navigation.text().indexOf("searchMatchCount: root.host.settingsSearchNavigationGroupMatchCount(groupId)") >= 0, "folder displays group count")
            Test.check(pageHost.text().indexOf("settingsSearchSubTabMatchCount(root.host.currentPageId, index)") >= 0, "page host displays subtab count")
            Test.check(config.text().indexOf("property int settingsSearchMatchCountFontSize: SettingsDefaults.value(\"settingsSearchMatchCountFontSize\")") >= 0, "match count font size has a dedicated setting")
        })

        Test.runCase("search match hints retain label, keyword, parameter, page and synonym categories", function() {
            var entry = {
                label: "Интервал обновления", keywords: "частота запроса", targetKey: "weatherNowIntervalMinutes",
                keyTerms: "weatherNowIntervalMinutes погода температура прогноз ветер", pageLabel: "Погода",
                pageId: "weather", group: "Основные параметры", navigationGroupLabel: "Модули"
            }
            Test.check(Search.explainMatch(entry, "интервал").indexOf("название") >= 0, "label reason is described")
            Test.check(Search.explainMatch(entry, "частота").indexOf("поисковая метка") >= 0, "keyword reason is described")
            Test.check(Search.explainMatch(entry, "weather").indexOf("имя параметра") >= 0, "target parameter reason is described")
            Test.check(Search.explainMatch(entry, "погода").indexOf("страница") >= 0, "page reason is described")
            Test.check(Search.explainMatch(entry, "ветер").indexOf("синоним") >= 0, "synonym reason is described")
            Test.check(controller.text().indexOf("SettingsSearch.explainMatch(entry, root.settingsSearchQuery)") >= 0, "controller attaches explanation to each result")
        })

        Test.runCase("search visibility, outline width and Mopidy icon search remain in profile scope", function() {
            Test.check(config.text().indexOf("property bool settingsSearchVisible: SettingsDefaults.value(\"settingsSearchVisible\")") >= 0, "search visibility defaults to enabled")
            Test.check(navigation.text().indexOf("root.searchVisible ? 8 : 0") >= 0, "hidden search removes its vertical spacing")
            Test.check(navigation.text().indexOf("enabled: root.searchVisible") >= 0, "hidden search is disabled")
            Test.check(windowSection.text().indexOf("Показывать поиск в боковой панели") >= 0, "Settings Window exposes visibility toggle")
            Test.check(windowSection.text().indexOf("host.clearSettingsSearchQuery()") >= 0, "disabling search clears active query")
            Test.check(defaults.text().indexOf("settingsSearchVisible: true") >= 0, "default profile enables search")
            var configState = { settingsSearchVisible: true, settingsSearchHighlightBorderWidth: 2, settingsSearchMatchCountFontSize: 8 }
            ApplyCore.apply({}, configState, { settingsSearchVisible: false, settingsSearchHighlightBorderWidth: 4, settingsSearchMatchCountFontSize: 10 })
            Test.same(configState.settingsSearchVisible, false, "settings apply restores hidden state")
            Test.same(configState.settingsSearchHighlightBorderWidth, 4, "outline width restores from profile state")
            Test.same(configState.settingsSearchMatchCountFontSize, 10, "count font size restores from profile state")
            var snapshot = Persistence.snapshotObject({ moduleNames: [], colorNames: [], weatherToken: "" }, configState)
            Test.same(snapshot.settingsSearchVisible, false, "settings snapshot preserves hidden state")
            Test.same(snapshot.settingsSearchHighlightBorderWidth, 4, "settings snapshot preserves outline width")
            Test.same(Profiles.profileSavePathMatches({}, "settingsWindow", null, ["settingsSearchVisible"]), true, "visibility is in Settings Window profile scope")
            Test.same(Profiles.profileSavePathMatches({}, "settingsWindow", null, ["settingsSearchHighlightBorderWidth"]), true, "outline width is in Settings Window profile scope")
            Test.check(windowSection.text().indexOf("Толщина рамки совпадений") >= 0, "outline width control remains visible")
            Test.check(config.text().indexOf("settingsSearchMatchCountFontSize") >= 0, "match count font size remains configurable")
            Test.check(tabBase.text().indexOf("Config.settingsSearchMatchCountFontSize") >= 0, "tab badge uses configured count font size")
            Test.check(folder.text().indexOf("Config.settingsSearchMatchCountFontSize") >= 0, "folder badge uses configured count font size")
            Test.check(fontField.text().indexOf("accessibleLabel") >= 0, "font controls remain accessible while search is integrated")
            Test.check(widget.text().indexOf("settingsSearchController") >= 0, "widget retains the shared search controller")
            var iconSource = mopidyIcons.text()
            var iconEditorSource = iconStyleEditor.text()
            Test.check(iconSource.indexOf("property int settingsSearchSubTabIndex: 2") >= 0, "Mopidy icon panel retains subtab routing")
            Test.check(iconSource.indexOf("SettingsIconStyleEditor {") >= 0, "Mopidy icon controls use the shared icon editor")
            Test.same(Test.countLiteral(iconSource, 'searchPrefix: "mopidy-icon-'), 11, "all eleven Mopidy icon editors have stable searchable prefixes")
            Test.check(iconEditorSource.indexOf('settingsSearchLabel: "Иконка: " + root.sectionLabel') >= 0, "shared icon editor exposes a searchable Glyph label")
            Test.check(iconEditorSource.indexOf('settingsSearchId: root.iconSearchId || root.searchId("glyph")') >= 0, "shared icon editor assigns a stable search id to Glyph fields")
            Test.check(iconEditorSource.indexOf('settingsSearchKeywords: root.searchKeywords + " icon glyph symbol значок иконка символ"') >= 0, "shared icon editor adds icon search synonyms")
            var iconPrefixes = ["mopidystop", "mopidyrefresh", "mopidyopenadd", "mopidyadd", "mopidyshuffle", "mopidyrepeat", "mopidyswitchplaylist", "mopidyplaylistdelete", "mopidyvolume", "mopidymuted", "mopidyclear"]
            for (var i = 0; i < iconPrefixes.length; ++i)
                Test.check(iconSource.indexOf('searchPrefix: "mopidy-icon-' + iconPrefixes[i] + '"') >= 0, "Mopidy icon editor has a searchable prefix: " + iconPrefixes[i])
        })

        Test.runCase("Ctrl+F reveals temporary search, preserves the query, and ends with the window session", function() {
            var widgetText = widget.text()
            var navigationText = navigation.text()
            var shellText = shellSource.text()
            Test.check(widgetText.indexOf('property bool settingsActive: false') >= 0, "widget receives the active Settings window state")
            Test.check(widgetText.indexOf('property bool settingsSearchTemporarilyVisible: false') >= 0, "temporary visibility is separate from the persistent profile preference")
            Test.check(widgetText.indexOf('Config.settingsSearchVisible || root.settingsSearchTemporarilyVisible') >= 0, "effective visibility combines preference and temporary reveal")
            var focusStart = widgetText.indexOf("function openSettingsSearch()")
            var focusEnd = widgetText.indexOf("function finishTemporarySettingsSearchIfIdle()", focusStart)
            var focusBlock = focusStart >= 0 && focusEnd > focusStart ? widgetText.slice(focusStart, focusEnd) : ""
            Test.check(focusBlock.indexOf("root.settingsSearchTemporarilyVisible = true") >= 0, "Ctrl+F can temporarily reveal a hidden search field")
            Test.check(focusBlock.indexOf("input.forceActiveFocus(Qt.ShortcutFocusReason)") >= 0, "Ctrl+F autofocuses the search field after reveal")
            Test.check(focusBlock.indexOf("input.text =") < 0 && focusBlock.indexOf("clearSettingsSearchQuery") < 0, "repeated Ctrl+F never clears an existing query")
            Test.check(widgetText.indexOf('function endSettingsSearchSession()') >= 0, "closing Settings ends the search session")
            Test.check(widgetText.indexOf('onSettingsActiveChanged: {') >= 0, "window deactivation clears the search session")
            Test.check(widgetText.indexOf('function finishTemporarySettingsSearchIfIdle()') >= 0, "idle temporary search can be hidden")
            var idleStart = widgetText.indexOf("function finishTemporarySettingsSearchIfIdle()")
            var idleEnd = widgetText.indexOf("function endSettingsSearchSession()", idleStart)
            var idleBlock = idleStart >= 0 && idleEnd > idleStart ? widgetText.slice(idleStart, idleEnd) : ""
            Test.check(idleBlock.indexOf('settingsSearchQuery || "").trim().length > 0') >= 0, "search stays visible while a query remains")
            Test.check(idleBlock.indexOf("input.activeFocus") >= 0, "empty search stays visible until focus leaves the field")
            Test.check(idleBlock.indexOf("settingsSearchTemporarilyVisible = false") >= 0, "empty unfocused search hides the temporary row")
            Test.check(navigationText.indexOf('root.host ? root.host.settingsSearchVisible : Config.settingsSearchVisible') >= 0, "navigation follows the effective visibility")
            Test.check(navigationText.indexOf('Qt.callLater(function() { root.host.finishTemporarySettingsSearchIfIdle() })') >= 0, "losing search focus evaluates the end condition")
            Test.check(shellText.indexOf('sequence: "Ctrl+F"') >= 0, "the Settings window owns Ctrl+F")
            Test.check(shellText.indexOf('enabled: shell.settingsVisible && !settingsWidget.hotkeyCaptureActive') >= 0, "Ctrl+F is active only in Settings outside hotkey capture")
            Test.check(shellText.indexOf('settingsActive: shell.settingsVisible') >= 0, "Settings visibility is passed to the widget")
        })

        Test.finish("settings-search-integration", 7)
    }
}
