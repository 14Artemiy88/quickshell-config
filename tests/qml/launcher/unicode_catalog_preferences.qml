import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/launcher/LauncherUnicodeSymbols.js" as Unicode
import "../../../js/launcher/LauncherEmojiPicker.js" as Picker
import "../../../js/launcher/LauncherBuiltinActions.js" as Builtins
import "../../../js/settings/SettingsSubTabScopes.js" as SubTabScopes
import "../../../js/settings/SettingsResetVisibility.js" as ResetVisibility
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }
    FileView { id: builtinsSource; path: Qt.resolvedUrl("../../../js/launcher/LauncherBuiltinActions.js"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigationSource; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: unicodeSource; path: Qt.resolvedUrl("../../../js/launcher/LauncherUnicodeSymbols.js"); blockLoading: true; printErrors: false }
    FileView { id: readmeRu; path: Qt.resolvedUrl("../../../README.md"); blockLoading: true; printErrors: false }
    FileView { id: readmeEn; path: Qt.resolvedUrl("../../../README.en.md"); blockLoading: true; printErrors: false }

    function score(text, query) {
        var value = String(text).toLowerCase(), needle = String(query).toLowerCase()
        if (!needle) return 0
        if (value === needle) return 10000
        if (value.indexOf(needle) === 0) return 9000 - value.length
        if (value.indexOf(needle) >= 0) return 8000 - value.indexOf(needle)
        var pos = 0, total = 0
        for (var i = 0; i < needle.length; ++i) {
            var at = value.indexOf(needle.charAt(i), pos)
            if (at < 0) return -1
            total += 100 - at
            pos = at + 1
        }
        return total
    }

    Component.onCompleted: {
        Test.begin()

        // Retains the corresponding legacy shell-test coverage.
        Test.runCase("Curated Unicode catalog preserves its reviewed scope, category order and safe canonical codepoints", function() {
            var entries = Unicode.UNICODE_SYMBOL_ENTRIES
            var expectedCategories = ["Пунктуация", "Стрелки", "Математика", "Греческие буквы", "Рамки и линии"]
            Test.same(entries.length, 193, "curated Unicode catalog contains 193 entries")
            var categories = [], codePoints = ({}), symbols = ({})
            for (var i = 0; i < entries.length; ++i) {
                var entry = entries[i]
                if (categories.indexOf(entry.category) < 0) categories.push(entry.category)
                Test.check(!!entry && typeof entry === "object", "catalog entry is an object")
                Test.same(Array.from(entry.symbol).length, 1, entry.codePoint + " is one Unicode scalar")
                Test.check(/^U\+[0-9A-F]{4,6}$/.test(entry.codePoint), entry.codePoint + " uses canonical uppercase notation")
                var scalar = entry.symbol.codePointAt(0).toString(16).toUpperCase()
                while (scalar.length < 4) scalar = "0" + scalar
                Test.same(entry.codePoint, "U+" + scalar, entry.codePoint + " matches its symbol")
                Test.check(entry.name.length > 0 && entry.keywords.length > 0 && entry.category.length > 0,
                           entry.codePoint + " has name, aliases and category")
                Test.check(/[a-z]/i.test(entry.keywords), entry.codePoint + " has English aliases")
                Test.check(/[а-яё]/i.test(entry.keywords), entry.codePoint + " has Russian aliases")
                Test.check(!/[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFEFF]/.test(entry.symbol),
                           entry.codePoint + " is not control/format/bidi/zero-width")
                Test.check(!/\s/.test(entry.symbol), entry.codePoint + " is printable")
                Test.same(codePoints[entry.codePoint] === undefined, true, entry.codePoint + " is unique")
                Test.same(symbols[entry.symbol] === undefined, true, entry.symbol + " is unique")
                codePoints[entry.codePoint] = true; symbols[entry.symbol] = true
            }
            Test.deepSame(categories, expectedCategories, "five curated categories retain navigation order")
            Test.same(Unicode.findByCodepoint("U+2014").symbol, "—", "U+2014 resolves to em dash")
            Test.same(Unicode.findByCodepoint("u+2014").symbol, "—", "codepoint lookup is case-insensitive")
            Test.same(Unicode.findByCodepoint("U+02014").symbol, "—", "leading zeroes normalize")
            Test.same(Unicode.findByCodepoint("U+03B1").symbol, "α", "Greek alpha resolves by codepoint")
            Test.same(Unicode.findByCodepoint("U+2500").symbol, "─", "box drawing horizontal line resolves")
            Test.same(Unicode.findByCodepoint("U+2192").symbol, "→", "right arrow resolves")
            Test.same(Unicode.findByCodepoint("U+221E").symbol, "∞", "infinity resolves")
            var unsafe = ["U+", "U+XYZ", "U+201", "U+2014x", "U+110000", "U+D800", "U+FDD0", "U+000A"]
            for (var u = 0; u < unsafe.length; ++u) {
                var parsed = Unicode.parseCodepointQuery(unsafe[u])
                Test.same(parsed.isCodepointQuery && !parsed.valid, true, unsafe[u] + " is rejected as malformed or unsafe")
                Test.same(Unicode.findByCodepoint(unsafe[u]), null, unsafe[u] + " cannot resolve")
            }
            var outside = ["U+200B", "U+202E", "U+E000", "U+1F600", "U+0041"]
            for (var o = 0; o < outside.length; ++o)
                Test.same(Unicode.findByCodepoint(outside[o]), null, outside[o] + " is outside the curated set")
            Test.same(Unicode.parseCodepointQuery("em dash").isCodepointQuery, false, "ordinary text remains ordinary search")
            Test.same(Picker.EMOJI_ENTRIES.length, 153, "legacy emoji catalog remains separate")
            Test.same(Picker.buildResults("U+2014", score, 300, Picker.emptyData(), "all").length, 0,
                      "emoji result builder does not absorb Unicode entries")
            Test.same(Picker.buildUnicodeResults("U+2014", score, 300, Picker.emptyData(), "all")[0].character, "—",
                      "Unicode result builder resolves codepoints")
            Test.includesText(launcherSource.text(), "LauncherEmojiPicker.buildResults(", "existing emoji picker remains active")
            Test.includesText(launcherSource.text(), "LauncherEmojiPicker.buildUnicodeResults(", "Launcher has a separate Unicode result builder")
            Test.includesText(unicodeSource.text(), "function findByCodepoint(value)", "curated module exports codepoint lookup")
        })

        // Retains the corresponding legacy shell-test coverage.
        Test.runCase("Emoji and Unicode use separate result scopes with shared schema-v1 preferences and success-only copy usage", function() {
            Test.same(Picker.EMOJI_ENTRIES.length, 153, "emoji catalog stays at 153 entries")
            Test.same(Unicode.UNICODE_SYMBOL_ENTRIES.length, 193, "Unicode catalog stays at 193 entries")
            Test.same(Picker.parseQuery("emoji smile").active, true, "emoji command activates emoji mode")
            Test.same(Picker.parseUnicodeQuery("emoji smile").active, false, "emoji command does not activate Unicode mode")
            Test.same(Picker.parseUnicodeQuery("u U+2014").active, true, "Unicode command activates Unicode mode")
            Test.same(Picker.parseQuery("u U+2014").active, false, "Unicode command does not activate emoji mode")
            var emojiResults = Picker.buildResults("", score, 300, Picker.emptyData(), "all")
            var unicodeResults = Picker.buildUnicodeResults("", score, 300, Picker.emptyData(), "all")
            Test.same(emojiResults.length, 153, "emoji picker returns only emoji")
            Test.same(unicodeResults.length, 193, "Unicode picker returns only Unicode symbols")
            Test.same(emojiResults.every(function(item) { return item.kind === "emoji" }), true, "emoji results keep their kind")
            Test.same(unicodeResults.every(function(item) { return item.kind === "unicodeSymbol" }), true, "Unicode results keep their kind")
            Test.same(Picker.buildResults("U+2014", score, 300, Picker.emptyData(), "all").length, 0,
                      "emoji mode cannot return Unicode by codepoint")
            Test.same(Picker.buildUnicodeResults("U+2014", score, 300, Picker.emptyData(), "all")[0].character, "—",
                      "Unicode mode supports codepoint search")

            var data = Picker.emptyData()
            data = Picker.toggleFavorite(data, "😀")
            data = Picker.toggleFavorite(data, "—")
            data = Picker.recordUsage(data, "😃", 1000)
            data = Picker.recordUsage(data, "→", 2000)
            var roundTrip = Picker.parseData(Picker.serializeData(data))
            Test.same(roundTrip.version, 1, "shared persistence stays on schema v1")
            Test.deepSame(roundTrip.favorites, ["😀", "—"], "favorites from both catalogs share one store")
            Test.deepSame(roundTrip.usage.map(function(item) { return item.emoji }), ["→", "😃"], "recents share one usage list")
            Test.deepSame(Picker.buildResults("", score, 300, roundTrip, "favorites").map(function(item) { return item.character }), ["😀"],
                          "emoji favorites are filtered to the emoji catalog")
            Test.deepSame(Picker.buildUnicodeResults("", score, 300, roundTrip, "favorites").map(function(item) { return item.character }), ["—"],
                          "Unicode favorites are filtered to the Unicode catalog")
            Test.deepSame(Picker.buildResults("", score, 300, roundTrip, "recent").map(function(item) { return item.character }), ["😃"],
                          "emoji recents are isolated")
            Test.deepSame(Picker.buildUnicodeResults("", score, 300, roundTrip, "recent").map(function(item) { return item.character }), ["→"],
                          "Unicode recents are isolated")
            var polluted = Picker.parseData(JSON.stringify({ version: 1, favorites: ["😀", "—", "not-a-symbol"], usage: [
                { emoji: "😃", count: 1, lastUsed: 1 }, { emoji: "→", count: 1, lastUsed: 2 }, { emoji: "🛑not-catalog", count: 9, lastUsed: 99 }
            ] }))
            Test.same(polluted.favorites.indexOf("not-a-symbol"), -1, "unknown favorites are rejected")
            Test.same(polluted.usage.some(function(item) { return item.emoji === "🛑not-catalog" }), false, "unknown recents are rejected")
            Test.same(Picker.toggleFavorite(roundTrip, "not-a-symbol").favorites.length, 2, "invalid favorite toggles are ignored")
            Test.same(Picker.recordUsage(roundTrip, "not-a-symbol", 3000).usage.length, 2, "invalid usage is ignored")

            var launcherText = launcherSource.text(), builtinsText = builtinsSource.text()
            var settingsText = settingsSource.text(), navigationText = navigationSource.text()
            var readmeText = readmeRu.text(), englishText = readmeEn.text(), catalogText = unicodeSource.text()
            Test.includesText(launcherText, "root.copyLauncherEmoji(result.character || result.emoji)", "emoji copies its selected character")
            Test.includesText(launcherText, "root.copyLauncherEmoji(result.character || result.symbol)", "Unicode copies its selected symbol")
            Test.includesText(launcherText, "root.rememberLauncherEmojiUsage(root.emojiCopyPending)", "copy completion records usage")
            Test.includesText(launcherText, "if (exitCode === 0)", "copy usage is gated by successful process completion")
            Test.includesText(launcherText, "quickshell-launcher-emoji-data.json", "shared preference store has one stable file")
            Test.includesText(launcherText, "LauncherEmojiPicker.serializeData(root.emojiPickerData)", "preference writes use normalized schema")
            var processIds = ["emojiPickerReadProcess", "emojiPickerWriteProcess", "emojiCopyProcess"]
            for (var p = 0; p < processIds.length; ++p)
                Test.same(launcherText.split("id: " + processIds[p]).length - 1, 1, processIds[p] + " is declared once")
            for (var a = 0; a < 2; ++a) {
                var actionId = a === 0 ? "tool.emoji" : "tool.unicode"
                Test.includesText(builtinsText, actionId, actionId + " built-in action exists")
                Test.includesText(launcherText, actionId, actionId + " is routed by Launcher")
                Test.includesText(settingsText, actionId, actionId + " is configurable in Settings")
            }
            Test.includesText(settingsText, "launcherDisabledBuiltinActions", "Settings persists disabled built-ins")
            Test.includesText(navigationText, "SettingsSubTabScopes.changeSpec(pageId, sub)", "navigation resolves its dirty state through production subtab selectors")
            var toolScope = SubTabScopes.changeSpec("launcherActions", 1)
            Test.check(toolScope.arrayContains.launcherDisabledBuiltinActions.indexOf("tool.emoji") >= 0,
                       "tool.emoji is covered by the Launcher Actions dirty selector")
            Test.check(toolScope.arrayContains.launcherDisabledBuiltinActions.indexOf("tool.unicode") >= 0,
                       "tool.unicode is covered by the Launcher Actions dirty selector")
            var emojiOverride = { resetOverrides: { launcherDisabledBuiltinActions: ["tool.emoji"] } }
            var unicodeOverride = { resetOverrides: { launcherDisabledBuiltinActions: ["tool.unicode"] } }
            Test.same(ResetVisibility.hasResetChanges(emojiOverride, "Default", { Default: {} }, [], "keys", toolScope), true,
                      "navigation tracks an overridden emoji built-in")
            Test.same(ResetVisibility.hasResetChanges(unicodeOverride, "Default", { Default: {} }, [], "keys", toolScope), true,
                      "navigation tracks an overridden Unicode built-in")
            var tabScope = SubTabScopes.changeSpec("launcherActions", 0)
            Test.check(tabScope.arrayContains.launcherDisabledBuiltinActions.indexOf("tab.apps") >= 0,
                       "disabled built-in tabs are listed by the Launcher Actions selector")
            var tabOverride = { resetOverrides: { launcherDisabledBuiltinActions: ["tab.apps"] } }
            Test.same(ResetVisibility.hasResetChanges(tabOverride, "Default", { Default: {} }, [], "keys", tabScope), true,
                      "navigation reset visibility detects a disabled built-in tab")
            Test.includesText(readmeText, ">emoji", "Russian documentation lists emoji command")
            Test.includesText(readmeText, ">u", "Russian documentation lists Unicode command")
            Test.includesText(englishText, ">emoji", "English documentation lists emoji command")
            Test.includesText(englishText, "U+codepoint", "English documentation explains codepoint syntax")
            Test.check(!/\b(?:Process|Timer)\s*\{/.test(catalogText), "static Unicode catalog creates no extra Process or Timer")
        })

        Test.finish("launcher-unicode-catalog-preferences", 2)
    }
}
