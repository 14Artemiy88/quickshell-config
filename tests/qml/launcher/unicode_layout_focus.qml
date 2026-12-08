import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/launcher/LauncherUnicodeSymbols.js" as Unicode
import "../../../js/launcher/LauncherEmojiPicker.js" as Picker
import "../../../js/launcher/LauncherBuiltinActions.js" as Builtins
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: builtinsSource; path: Qt.resolvedUrl("../../../js/launcher/LauncherBuiltinActions.js"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigationSource; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: pickerSource; path: Qt.resolvedUrl("../../../js/launcher/LauncherEmojiPicker.js"); blockLoading: true; printErrors: false }
    FileView { id: unicodeSource; path: Qt.resolvedUrl("../../../js/launcher/LauncherUnicodeSymbols.js"); blockLoading: true; printErrors: false }
    FileView { id: readmeEn; path: Qt.resolvedUrl("../../../README.en.md"); blockLoading: true; printErrors: false }

    function score(text, query) {
        var value = String(text).toLowerCase(), needle = String(query).toLowerCase()
        return needle === "" || value.indexOf(needle) >= 0 ? 100 : -1
    }

    Component.onCompleted: {
        Test.begin()

        // Retains the corresponding legacy shell-test coverage.
        Test.runCase("Emoji and Unicode rows keep adaptive layout, independent catalog subtitles, selection reset and focus handoff", function() {
            var launcherText = launcherSource.text(), builtinsText = builtinsSource.text()
            Test.same(Picker.buildResults("", score, 200, Picker.emptyData(), "all").every(function(item) { return item.kind === "emoji" }),
                      true, "emoji result rows have the emoji kind only")
            Test.same(Picker.buildUnicodeResults("", score, 300, Picker.emptyData(), "all").every(function(item) { return item.kind === "unicodeSymbol" }),
                      true, "Unicode result rows have the Unicode kind only")
            Test.same(Picker.parseQuery("emoji").active, true, "emoji prefix selects emoji mode")
            Test.same(Picker.parseQuery("u").active, false, "emoji parser does not capture Unicode prefix")
            Test.same(Picker.parseUnicodeQuery("u").active, true, "Unicode prefix selects Unicode mode")
            Test.same(Picker.parseUnicodeQuery("emoji").active, false, "Unicode parser does not capture emoji prefix")
            Test.includesText(launcherText, "property int appsSearchSelectionGeneration: 0", "selection reset uses a generation guard")
            var resetStart = launcherText.indexOf("function scheduleAppsSearchSelectionReset()")
            var resetEnd = launcherText.indexOf("property var appsUnifiedResults:", resetStart)
            var resetBlock = resetStart >= 0 && resetEnd > resetStart ? launcherText.slice(resetStart, resetEnd) : ""
            Test.includesText(resetBlock, "root.appsSearchSelectionGeneration += 1", "new search invalidates prior selection reset")
            Test.includesText(resetBlock, "generation !== root.appsSearchSelectionGeneration", "late selection callbacks are ignored")
            Test.includesText(resetBlock, "root.mode !== root.modeApps || root.layoutEditMode", "selection reset is scoped to active Apps mode")
            Test.includesText(resetBlock, "appList.currentIndex = appList.count > 0 ? 0 : -1", "new search selects first result")
            Test.includesText(resetBlock, "appList.positionViewAtIndex(0, GridView.Beginning)", "new search restores the list origin")
            Test.includesText(launcherText, "root.scheduleAppsSearchSelectionReset()", "text changes schedule selection reset")
            Test.includesText(launcherText, "searchField.forceActiveFocus()", "picker actions return keyboard focus to search")
            Test.includesText(launcherText, 'kind === "emoji" || appDelegate.itemData.kind === "unicodeSymbol"', "both symbol types share the adaptive result row")
            Test.includesText(launcherText, "Unicode · \" + String(itemData.category", "Unicode category appears as a subtitle")
            Test.includesText(launcherText, "Layout.preferredWidth: 38", "primary symbol column has a bounded width")
            Test.includesText(launcherText, "Layout.preferredWidth: 28", "secondary symbol metadata has a compact width")
            Test.includesText(launcherText, "elide: Text.ElideRight", "long metadata truncates instead of overflowing")
            Test.includesText(builtinsText, "tool.emoji", "emoji picker remains independently configurable")
            Test.includesText(builtinsText, "tool.unicode", "Unicode picker remains independently configurable")
        })

        // Retains the corresponding legacy shell-test coverage.
        Test.runCase("Picker integration exposes the unchanged 153 emoji and 193 Unicode catalogs with independent search and shared preferences", function() {
            Test.same(Picker.EMOJI_ENTRIES.length, 153, "emoji catalog size is stable")
            Test.same(Unicode.UNICODE_SYMBOL_ENTRIES.length, 193, "Unicode catalog size is stable")
            Test.same(Picker.parseQuery("emoji").active, true, "emoji prefix opens the emoji picker")
            Test.same(Picker.parseQuery("u U+2014").active, false, "emoji parser does not intercept Unicode command")
            Test.same(Picker.parseUnicodeQuery("u").active, true, "bare Unicode prefix opens its picker")
            Test.same(Picker.parseUnicodeQuery("u U+2014").query, "U+2014", "Unicode command preserves codepoint search")
            Test.same(Picker.parseUnicodeQuery("emoji smile").active, false, "Unicode parser does not intercept emoji command")
            Test.same(Picker.parseQuery("emojiCustom").active, false, "prefix must end at a token boundary")
            Test.same(Picker.parseUnicodeQuery("unicode right arrow").query, "right arrow", "Unicode alias is supported")
            var emojis = Picker.buildResults("", score, 400, Picker.emptyData(), "all")
            var symbols = Picker.buildUnicodeResults("", score, 400, Picker.emptyData(), "all")
            Test.same(emojis.length, 153, "bare emoji command returns 153 entries")
            Test.same(symbols.length, 193, "bare Unicode command returns 193 entries")
            Test.same(emojis.every(function(item) { return item.kind === "emoji" && !!item.emoji && !item.symbol && !item.isUnicodeSymbol }),
                      true, "emoji results carry only emoji fields")
            Test.same(symbols.every(function(item) { return item.kind === "unicodeSymbol" && !!item.symbol && !item.emoji && item.isUnicodeSymbol }),
                      true, "Unicode results carry only symbol fields")
            Test.same(Picker.buildResults("smile", score, 200, Picker.emptyData(), "all").some(function(item) { return item.character === "😀" }),
                      true, "emoji English aliases remain searchable")
            Test.same(Picker.buildResults("кошка", score, 200, Picker.emptyData(), "all").some(function(item) { return item.character === "🐱" }),
                      true, "emoji Russian aliases remain searchable")
            Test.same(Picker.buildResults("em dash", score, 200, Picker.emptyData(), "all").length, 0, "emoji search does not leak Unicode names")
            Test.same(Picker.buildUnicodeResults("em dash", score, 200, Picker.emptyData(), "all").some(function(item) { return item.character === "—" }),
                      true, "Unicode English aliases remain searchable")
            Test.same(Picker.buildUnicodeResults("тире длинное", score, 200, Picker.emptyData(), "all").some(function(item) { return item.character === "—" }),
                      true, "Unicode Russian aliases remain searchable")
            Test.same(Picker.buildUnicodeResults("right arrow", score, 200, Picker.emptyData(), "all").some(function(item) { return item.character === "→" }),
                      true, "Unicode arrow names remain searchable")
            Test.same(Picker.buildUnicodeResults("альфа", score, 200, Picker.emptyData(), "all").some(function(item) { return item.character === "α" }),
                      true, "Unicode Greek aliases remain searchable")
            var codepointQueries = ["U+2014", "u+2014", "U+02014"]
            for (var c = 0; c < codepointQueries.length; ++c) {
                var matches = Picker.buildUnicodeResults(codepointQueries[c], score, 400, Picker.emptyData(), "all")
                Test.same(matches.length, 1, codepointQueries[c] + " returns one match")
                Test.same(matches[0].character, "—", codepointQueries[c] + " returns em dash")
            }
            var invalidQueries = ["U+", "U+XYZ", "U+110000", "U+D800", "U+FDD0", "U+200B", "U+0041", "U+1F600"]
            for (var q = 0; q < invalidQueries.length; ++q)
                Test.same(Picker.buildUnicodeResults(invalidQueries[q], score, 400, Picker.emptyData(), "all").length, 0,
                          invalidQueries[q] + " does not resolve outside the catalog")
            var data = Picker.emptyData()
            data = Picker.toggleFavorite(data, "—")
            data = Picker.toggleFavorite(data, "😀")
            data = Picker.recordUsage(data, "→", 100)
            data = Picker.recordUsage(data, "🚀", 150)
            data = Picker.recordUsage(data, "α", 200)
            data = Picker.recordUsage(data, "🐱", 250)
            var loaded = Picker.parseData(Picker.serializeData(data))
            Test.same(loaded.version, 1, "both catalogs use shared version-1 storage")
            Test.deepSame(loaded.favorites, ["—", "😀"], "emoji and Unicode favorites round-trip")
            Test.deepSame(Picker.buildResults("", score, 400, loaded, "recent").map(function(item) { return item.character }), ["🐱", "🚀"],
                          "emoji recents are filtered and newest-first")
            Test.deepSame(Picker.buildUnicodeResults("", score, 400, loaded, "recent").map(function(item) { return item.character }), ["α", "→"],
                          "Unicode recents are filtered and newest-first")
            Test.check(Picker.emptyStateMessage("all", "emoji").indexOf("Эмодзи не найдены") >= 0, "emoji empty state is specific")
            Test.check(Picker.emptyStateMessage("all", "unicode").indexOf("U+codepoint") >= 0, "Unicode empty state documents codepoint lookup")
        })

        // Retains the corresponding legacy shell-test coverage.
        Test.runCase("Emoji and Unicode are independent built-in actions with separate prefixes, results and Settings visibility", function() {
            Test.check(Builtins.toolActions.some(function(item) { return item.id === "tool.emoji" }), "emoji is a separately configurable tool")
            Test.check(Builtins.toolActions.some(function(item) { return item.id === "tool.unicode" }), "Unicode is a separately configurable tool")
            Test.same(Builtins.isEnabled(["tool.unicode"], "tool.emoji"), true, "disabling Unicode does not disable emoji")
            Test.same(Builtins.isEnabled(["tool.emoji"], "tool.unicode"), true, "disabling emoji does not disable Unicode")
            Test.check(Builtins.normalizeDisabledIds(["tool.emoji", "tool.unicode"]).indexOf("tool.unicode") >= 0,
                       "both action IDs survive preference normalization")
            var launcherText = launcherSource.text(), settingsText = settingsSource.text(), navText = navigationSource.text()
            var pickerText = pickerSource.text()
            var tokens = [
                "function parseQuery(value)", "function parseUnicodeQuery(value)", "function buildResults(query",
                "function buildUnicodeResults(query", 'kind: isUnicodeCatalog ? "unicodeSymbol" : "emoji"',
                "function findCatalogEntry(value)"
            ]
            for (var i = 0; i < tokens.length; ++i) Test.includesText(pickerText, tokens[i], "picker exports " + tokens[i])
            Test.check(pickerText.indexOf("ALL_EMOJI_ENTRIES") < 0, "the historical combined catalog stays removed")
            Test.includesText(launcherText, "LauncherEmojiPicker.parseQuery(normalizedQuery)", "Launcher routes emoji prefix")
            Test.includesText(launcherText, "LauncherEmojiPicker.parseUnicodeQuery(normalizedQuery)", "Launcher routes Unicode prefix")
            Test.includesText(launcherText, 'searchField.text = ">emoji"', "emoji built-in enters its own prefix")
            Test.includesText(launcherText, 'searchField.text = ">u"', "Unicode built-in enters its own prefix")
            Test.includesText(settingsText, "tool.unicode", "Settings exposes Unicode enable toggle")
            Test.includesText(navText, "launcherDisabledBuiltinActions", "navigation tracks action visibility")
        })

        // Retains the corresponding legacy shell-test coverage.
        Test.runCase("Unicode stage closure preserves shared storage, fixed process inventory and separate built-in documentation", function() {
            var data = Picker.emptyData()
            var emoji = Picker.buildResults("", score, 400, data, "all")
            var unicode = Picker.buildUnicodeResults("", score, 400, data, "all")
            Test.same(emoji.length, 153, "emoji catalog remains independent")
            Test.same(unicode.length, 193, "Unicode catalog remains independent")
            Test.same(emoji.every(function(item) { return item.kind === "emoji" && !item.isUnicodeSymbol }), true,
                      "emoji results cannot be typed as Unicode")
            Test.same(unicode.every(function(item) { return item.kind === "unicodeSymbol" && item.isUnicodeSymbol }), true,
                      "Unicode results retain explicit type marker")
            Test.same(Picker.parseQuery("emoji").active && !Picker.parseQuery("u").active, true, "emoji command is scoped")
            Test.same(Picker.parseUnicodeQuery("u").active && !Picker.parseUnicodeQuery("emoji").active, true, "Unicode command is scoped")
            var saved = Picker.toggleFavorite(data, "😀")
            saved = Picker.toggleFavorite(saved, "—")
            saved = Picker.recordUsage(saved, "😃", 1000)
            saved = Picker.recordUsage(saved, "→", 2000)
            var loaded = Picker.parseData(Picker.serializeData(saved))
            Test.same(loaded.version, 1, "shared preferences keep schema v1")
            Test.deepSame(Picker.buildResults("", score, 400, loaded, "favorites").map(function(item) { return item.character }), ["😀"],
                          "shared favorites stay isolated by picker")
            Test.deepSame(Picker.buildUnicodeResults("", score, 400, loaded, "favorites").map(function(item) { return item.character }), ["—"],
                          "Unicode favorites stay isolated by picker")
            var launcherText = launcherSource.text(), builtinsText = builtinsSource.text()
            Test.includesText(launcherText, "root.copyLauncherEmoji(result.character || result.emoji)", "emoji and Unicode share a copy action")
            Test.includesText(launcherText, "root.copyLauncherEmoji(result.character || result.symbol)", "symbol fallback is preserved")
            Test.includesText(launcherText, "quickshell-launcher-emoji-data.json", "only one versioned preference store is used")
            Test.check(launcherText.indexOf("unicodeFavorites") < 0, "no parallel Unicode favorites key exists")
            Test.check(launcherText.indexOf("unicodeUsage") < 0, "no parallel Unicode usage key exists")
            Test.same((launcherText.match(/\bProcess\s*\{/g) || []).length, 23, "Launcher Process inventory remains 23")
            Test.same((launcherText.match(/\bTimer\s*\{/g) || []).length, 7, "Launcher Timer inventory remains 7")
            Test.check(!/\b(?:Process|Timer)\s*\{/.test(unicodeSource.text()), "static Unicode data adds no runtime process or timer")
            Test.includesText(builtinsText, "tool.emoji", "emoji built-in remains registered")
            Test.includesText(builtinsText, "tool.unicode", "Unicode built-in remains registered")
            Test.includesText(readmeEn.text(), ">emoji", "English docs retain emoji prefix")
            Test.includesText(readmeEn.text(), ">u", "English docs retain Unicode prefix")
            Test.includesText(readmeEn.text(), "U+codepoint", "English docs retain codepoint syntax")
        })

        Test.finish("launcher-unicode-layout-focus", 4)
    }
}
