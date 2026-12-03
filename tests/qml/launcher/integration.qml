import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/launcher/LauncherAppSearch.js" as LauncherAppSearch
import "../../../js/launcher/LauncherAppPreferences.js" as LauncherAppPreferences
import "../../../js/settings/SettingsLauncherActions.js" as SettingsLauncherActions
import "../../../js/launcher/LauncherCustomActions.js" as LauncherCustomActions
import "../../../js/launcher/LauncherSchemePicker.js" as LauncherSchemePicker
import "../../../js/launcher/LauncherSchemeVariantPicker.js" as LauncherSchemeVariantPicker
import "../../../js/launcher/LauncherWallpaperPicker.js" as LauncherWallpaperPicker
import "../../../js/launcher/LauncherEmojiPicker.js" as LauncherEmojiPicker
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: appSearchSource; path: Qt.resolvedUrl("../../../js/launcher/LauncherAppSearch.js"); blockLoading: true; printErrors: false }
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }

    function fuzzyScore(text, query) {
        text = String(text).toLowerCase()
        query = String(query).toLowerCase()
        if (!query) return 0
        if (text === query) return 10000
        if (text.indexOf(query) === 0) return 9000 - text.length
        if (text.indexOf(query) >= 0) return 8000 - text.indexOf(query)
        var pos = 0
        var result = 0
        for (var i = 0; i < query.length; ++i) {
            var at = text.indexOf(query.charAt(i), pos)
            if (at < 0) return -1
            result += 100 - at
            pos = at + 1
        }
        return result
    }

    function containsScore(text, query) {
        return String(text).toLowerCase().indexOf(String(query).toLowerCase()) >= 0 ? 1 : -1
    }

    function emojiByValue(value) {
        for (var i = 0; i < LauncherEmojiPicker.EMOJI_ENTRIES.length; ++i) {
            if (LauncherEmojiPicker.EMOJI_ENTRIES[i].emoji === value)
                return LauncherEmojiPicker.EMOJI_ENTRIES[i]
        }
        return null
    }

    function emojiValues(items) {
        var result = []
        for (var i = 0; i < items.length; ++i) result.push(items[i].emoji)
        return result
    }

    Component.onCompleted: {
        Test.begin()

        // Port of test_launcher_app_categories.sh.
        Test.runCase("Launcher app categories", function() {
            var entries = [
                {id:"org.example.graphics.desktop", categories:["Graphics","Utility","Graphics"]},
                {id:"org.example.editor.desktop", categories:["Utility","Development"]},
                {id:"org.example.video.desktop", categories:{0:"AudioVideo",1:"Video",length:2}},
                {id:"org.example.hidden.desktop", categories:["Game","Graphics"]},
                {id:"org.example.empty.desktop", categories:["",null]},
                {id:"org.example.single.desktop", categories:"Utility"}
            ]
            var categories = LauncherAppSearch.collectCategories(entries, ["org.example.hidden.desktop"])
            var names = [], counts = []
            for (var i = 0; i < categories.length; ++i) { names.push(categories[i].name); counts.push(categories[i].count) }
            Test.deepSame(names, ["AudioVideo","Development","Graphics","Utility","Video"], "category names are unique and sorted")
            Test.deepSame(counts, [1,1,1,3,1], "counts include visible apps once and exclude hidden apps")
            Test.same(categories[0].label, "Audio Video", "camel-case category has readable label")
            Test.same(LauncherAppSearch.displayCategoryName("X-KDE_Games"), "X KDE Games", "category separators are normalized")
            Test.same(LauncherAppSearch.collectCategories([{id:"one",categories:"Utility"}], [])[0].count, 1,
                      "single category string is treated as one category")
            Test.deepSame(LauncherAppSearch.collectCategories([], []), [], "empty catalog has no categories")
            Test.check(appSearchSource.text().indexOf("function collectCategories(entries, hiddenIds)") >= 0,
                       "tested category collector remains part of production module")
        })

        // Port of test_launcher_app_preferences.sh.
        Test.runCase("Launcher app preference IDs", function() {
            Test.deepSame(LauncherAppPreferences.normalizeIds(["org.a.desktop"," org.b.desktop ","org.a.desktop","",null]),
                          ["org.a.desktop","org.b.desktop"], "IDs are trimmed, deduplicated and empty values removed")
            Test.deepSame(LauncherAppPreferences.normalizeIds({0:"a.desktop",1:"b.desktop",length:2}),
                          ["a.desktop","b.desktop"], "Qt-style list values are supported")
            Test.deepSame(LauncherAppPreferences.normalizeIds("org.mozilla.firefox;Telegram; org.kde.dolphin "),
                          ["org.mozilla.firefox","Telegram","org.kde.dolphin"], "semicolon IDs are tokens, not characters")
            Test.deepSame(LauncherAppPreferences.normalizeIds("one.desktop,two.desktop\nthree.desktop"),
                          ["one.desktop","two.desktop","three.desktop"], "comma and newline IDs are parsed")
            Test.deepSame(LauncherAppPreferences.setId("org.mozilla.firefox;org.kde.dolphin", "org.mozilla.firefox", false),
                          ["org.kde.dolphin"], "string-backed toggle preserves complete other IDs")
            Test.check(LauncherAppPreferences.containsId(["a.desktop"], "a.desktop"), "membership uses desktop-entry ID")
            Test.same(LauncherAppPreferences.containsId(["a.desktop"], "b.desktop"), false, "missing ID is not contained")
            Test.deepSame(LauncherAppPreferences.setId(["a.desktop"], "b.desktop", true), ["a.desktop","b.desktop"], "enable app preference")
            Test.deepSame(LauncherAppPreferences.setId(["a.desktop","b.desktop"], "a.desktop", false), ["b.desktop"], "disable app preference")
            Test.same(LauncherAppPreferences.indexOfId(["b.desktop","a.desktop"], "a.desktop"), 1, "stored favorite order is retained")
        })

        // Port of test_launcher_custom_action_validation.sh.
        Test.runCase("Launcher custom action required fields", function() {
            var catalog = SettingsLauncherActions.add([])
            Test.same(catalog[0].name, "", "new action name starts empty")
            Test.same(catalog[0].description, "", "new action description starts empty")
            Test.same(catalog[0].command, "", "new action command starts empty")
            var saved = SettingsLauncherActions.updateFields(catalog, 0, {name:" Terminal ", command:" foot -- nvim ~/WORK "})
            Test.same(saved.length, 1, "one action remains after editing")
            Test.same(saved[0].name, "Terminal", "name is trimmed")
            Test.same(saved[0].command, "foot -- nvim ~/WORK", "command is trimmed")
            Test.same(saved[0].description, "", "optional description can stay empty")
            Test.same(saved[0].icon, "󰌌", "default icon remains intact")
            var cleared = SettingsLauncherActions.updateFields(saved, 0, {command:"   "})
            Test.same(cleared[0].command, "", "blank command remains blank for validation")
            var missingCommand = SettingsLauncherActions.validateRequiredFields({enabled:true,name:"Terminal",command:""})
            Test.same(missingCommand.valid, false, "enabled action without command is invalid")
            Test.same(missingCommand.missingCommand, true, "missing command is detected")
            Test.same(missingCommand.missingName, false, "present name is accepted")
            var missingName = SettingsLauncherActions.validateRequiredFields({enabled:true,name:"  ",command:"foot"})
            Test.same(missingName.valid, false, "enabled action without name is invalid")
            Test.same(missingName.missingName, true, "missing name is detected")
            Test.same(SettingsLauncherActions.validateRequiredFields({enabled:false,name:"",command:""}).valid, true,
                      "disabled actions may remain incomplete drafts")
        })

        // Port of test_launcher_custom_actions.sh.
        Test.runCase("Launcher custom action normalization and ordering", function() {
            Test.deepSame(SettingsLauncherActions.normalize(undefined), [], "undefined custom action catalog normalizes to empty")
            var clean = SettingsLauncherActions.normalize([
                {id:"custom-1",enabled:true,icon:" X\n",name:" Build\nnow ",description:"Compile\tproject",command:"nix build\n."},
                {id:"custom-1",name:"Second",command:"echo second"},
                {name:"Third",command:"echo third"}
            ])
            Test.same(clean.length, 3, "all valid action records remain")
            Test.same(clean[0].name, "Build now", "name becomes one line")
            Test.same(clean[0].description, "Compile project", "description becomes one line")
            Test.same(clean[0].command, "nix build .", "command becomes one line")
            Test.same(clean[0].icon, "X", "icon is normalized")
            Test.check(clean[0].id !== clean[1].id, "duplicate IDs are repaired")
            Test.same(clean[1].enabled, true, "enabled defaults to true")
            var extra = []
            for (var i = 0; i < 110; ++i) extra.push({name:"x",command:"echo x"})
            Test.same(SettingsLauncherActions.normalize(clean.concat(extra)).length, 100, "catalog is bounded")
            var added = SettingsLauncherActions.add(clean)
            Test.same(added.length, 4, "add creates one record")
            Test.same(added[3].command, "", "new action has no sample command")
            Test.same(added[3].name, "", "new action has no sample name")
            Test.same(added[3].description, "", "new optional description is empty")
            Test.same(SettingsLauncherActions.update(added,3,"enabled",false)[3].enabled, false, "enabled field updates")
            Test.same(SettingsLauncherActions.update(added,3,"command","foot -- nvim ~/WORK\n")[3].command, "foot -- nvim ~/WORK", "command field is trimmed")
            Test.same(SettingsLauncherActions.update(added,3,"id","overwritten")[3].id, added[3].id, "ID remains immutable")
            Test.same(SettingsLauncherActions.move(added,0,1)[0].id, added[1].id, "relative move reorders actions")
            Test.same(SettingsLauncherActions.moveTo(added,0,2)[2].id, added[0].id, "drag move reaches exact destination")
            Test.same(SettingsLauncherActions.remove(added,1).length, 3, "remove deletes one action")
        })

        // Port of test_launcher_custom_actions_discovery.sh.
        Test.runCase("Launcher custom action discovery", function() {
            var actions = [
                {id:"terminal",enabled:true,name:"Terminal",description:"Open terminal here",command:"foot"},
                {id:"disabled",enabled:false,name:"Hidden action",description:"No show",command:"echo hidden"},
                {id:"incomplete",enabled:true,name:"Incomplete",description:"Missing command",command:""}
            ]
            var withoutDescription = LauncherCustomActions.buildResults([{id:"plain",enabled:true,name:"Plain",description:"",command:"echo plain"}], "plain", fuzzyScore, 0, false)
            Test.same(withoutDescription[0].description, "Пользовательское действие", "empty optional description has neutral subtitle")
            var byName = LauncherCustomActions.buildResults(actions, "terminal", fuzzyScore, 0, false)
            Test.same(byName.length, 1, "ordinary query finds action by name")
            Test.same(byName[0].command, "foot", "result preserves executable command")
            var byCommand = LauncherCustomActions.buildResults(actions, "foot", fuzzyScore, 4, false)
            Test.same(byCommand.length, 1, "ordinary query finds action by command")
            Test.same(byCommand[0].order, 4, "search result preserves launcher order offset")
            Test.same(LauncherCustomActions.buildResults(actions, "terminal here", fuzzyScore, 0, false).length, 1,
                      "ordinary query finds action by description")
            Test.same(LauncherCustomActions.buildResults(actions, "hidden", fuzzyScore, 0, false).length, 0, "disabled action stays hidden")
            Test.same(LauncherCustomActions.buildResults(actions, "incomplete", fuzzyScore, 0, false).length, 0, "incomplete action stays hidden")
            Test.same(LauncherCustomActions.buildResults(actions, "", fuzzyScore, 0, false).length, 0, "empty search does not clutter results")
            Test.same(LauncherCustomActions.buildResults(actions, "", fuzzyScore, 0, true).length, 1, "bare colon lists enabled complete actions")
            Test.deepSame(LauncherCustomActions.parseQuery(":"), {active:true,query:""}, "bare colon command")
            Test.deepSame(LauncherCustomActions.parseQuery(": terminal"), {active:true,query:"terminal"}, "colon command preserves search term")
            Test.same(LauncherCustomActions.parseQuery(">terminal").active, false, "built-in prefix is not intercepted")
        })

        // Port of test_launcher_scheme_picker.sh.
        Test.runCase("Launcher scheme picker", function() {
            var commands = ["scheme","schemes","theme","themes","color-scheme","colour-scheme","палитра","тема","темы"]
            for (var i = 0; i < commands.length; ++i) {
                Test.deepSame(LauncherSchemePicker.parseQuery(commands[i]), {active:true,query:""}, commands[i] + " opens scheme picker")
                Test.deepSame(LauncherSchemePicker.parseQuery(commands[i] + " nord"), {active:true,query:"nord"}, commands[i] + " keeps search term")
            }
            Test.same(LauncherSchemePicker.parseQuery("scheme-nord").active, false, "scheme command requires token boundary")
            Test.same(LauncherSchemePicker.parseQuery("ordinary query").active, false, "ordinary input is not intercepted")
            var names = ["14 Theme","Catppuccin Mocha","Tokyo Night","Dracula","Nord","Custom Sunset","Nord"]
            function preview(name) { return ["#112233","#445566","#778899","#aabbcc","#ddeeff","#123456"] }
            function description(name) { return name === "Custom Sunset" ? "Пользовательская тёплая тема" : name + " palette" }
            var results = LauncherSchemePicker.buildResults("", names, "Dracula", preview, description, fuzzyScore, 100)
            Test.same(results[0].name, "Dracula", "active theme is first for empty query")
            Test.same(results.length, 6, "duplicates removed but custom theme retained")
            Test.check(results[0].isActive, "active theme is marked")
            Test.same(results[0].colors.length, 6, "each result carries six preview swatches")
            Test.check(results.some(function(item) { return item.name === "Custom Sunset" }), "custom theme is included")
            Test.check(results.every(function(item) { return Array.isArray(item.colors) && item.colors.length === 6 }), "all results carry preview swatches")
            results = LauncherSchemePicker.buildResults("nord", names, "Dracula", preview, description, fuzzyScore, 100)
            Test.same(results.length, 1, "scheme search narrows list")
            Test.same(results[0].name, "Nord", "scheme search finds requested theme")
            results = LauncherSchemePicker.buildResults("sunset", names, "Dracula", preview, description, fuzzyScore, 100)
            Test.same(results.length, 1, "custom theme description is searchable")
            Test.same(results[0].name, "Custom Sunset", "description match returns custom theme")
            Test.same(LauncherSchemePicker.buildResults("not-a-theme", names, "Dracula", preview, description, fuzzyScore, 100).length, 0,
                      "unmatched scheme is excluded")
            Test.same(LauncherSchemePicker.buildResults("", names, "Dracula", preview, description, fuzzyScore, 1).length, 1,
                      "result limit is respected")
        })

        // Port of test_launcher_scheme_variant_picker.sh.
        Test.runCase("Launcher scheme variant picker", function() {
            Test.same(LauncherSchemeVariantPicker.DEFAULT_VARIANT, "scheme-tonal-spot", "default variant")
            Test.same(LauncherSchemeVariantPicker.variants.length, 8, "all eight Material You schemes remain listed")
            for (var i = 0; i < LauncherSchemeVariantPicker.variants.length; ++i) {
                var variant = LauncherSchemeVariantPicker.variants[i]
                Test.same(LauncherSchemeVariantPicker.normalizeVariant(variant.id), variant.id, "variant ID normalizes")
                Test.same(LauncherSchemeVariantPicker.isVariant(variant.id), true, "variant ID is recognized")
            }
            Test.same(LauncherSchemeVariantPicker.normalizeVariant("tonal spot"), "scheme-tonal-spot", "English alias")
            Test.same(LauncherSchemeVariantPicker.normalizeVariant("монохром"), "scheme-monochrome", "Russian alias")
            Test.same(LauncherSchemeVariantPicker.normalizeVariant("unknown"), "", "unknown variant is rejected")
            var commands = ["variant","variants","scheme-variant","style","вариант","варианты","стиль"]
            for (var j = 0; j < commands.length; ++j) {
                Test.deepSame(LauncherSchemeVariantPicker.parseQuery(commands[j]), {active:true,query:""}, "legacy variant prefix")
                Test.same(LauncherSchemeVariantPicker.parseQuery(commands[j] + " expressive").query, "expressive", "variant query term")
            }
            Test.deepSame(LauncherSchemeVariantPicker.parseQuery("scheme variants"), {active:true,query:""}, "canonical nested variant command")
            Test.same(LauncherSchemeVariantPicker.parseQuery("scheme variants expressive").query, "expressive", "nested command preserves query")
            Test.same(LauncherSchemeVariantPicker.parseQuery("scheme variant tonal").query, "tonal", "singular nested command is alias")
            Test.same(LauncherSchemeVariantPicker.parseQuery("scheme nord").active, false, "ordinary scheme search remains separate")
            Test.same(LauncherSchemeVariantPicker.parseQuery("variant-dynamic").active, false, "variant prefix requires boundary")
            var rows = LauncherSchemeVariantPicker.buildResults("", "scheme-monochrome", containsScore, 100)
            Test.same(rows.length, 8, "empty query lists all variants")
            Test.same(rows[0].variant, "scheme-monochrome", "active variant sorts first")
            Test.same(rows[0].isActive, true, "active metadata is set")
            rows = LauncherSchemeVariantPicker.buildResults("fruit", "scheme-tonal-spot", containsScore, 100)
            Test.same(rows.length, 1, "variant search narrows list")
            Test.same(rows[0].variant, "scheme-fruit-salad", "fruit alias finds correct variant")
            rows = LauncherSchemeVariantPicker.buildResults("монохром", "scheme-tonal-spot", containsScore, 100)
            Test.same(rows[0].variant, "scheme-monochrome", "Russian alias is searchable")
            Test.same(LauncherSchemeVariantPicker.buildResults("not-a-variant", "scheme-tonal-spot", containsScore, 100).length, 0,
                      "unmatched variant returns no result")
        })

        // Port of test_launcher_wallpaper_random.sh.
        Test.runCase("Launcher random wallpaper mode", function() {
            Test.deepSame(LauncherWallpaperPicker.parseQuery("wallpaper random"), {active:true,query:"",scope:"all",random:true},
                          "random is a dedicated wallpaper command")
            Test.deepSame(LauncherWallpaperPicker.parseQuery("wallpaper shuffle forest"), {active:true,query:"forest",scope:"all",random:true},
                          "shuffle keeps optional filter")
            Test.deepSame(LauncherWallpaperPicker.parseQuery("обои случайно лес"), {active:true,query:"лес",scope:"all",random:true},
                          "Russian random alias keeps optional filter")
            Test.deepSame(LauncherWallpaperPicker.parseQuery("wallpaper favorites"), {active:true,query:"",scope:"favorites"},
                          "favorites query shape remains unchanged")
            Test.deepSame(LauncherWallpaperPicker.parseQuery("wallpaper recent sunset"), {active:true,query:"sunset",scope:"recent"},
                          "recent query shape remains unchanged")
            Test.deepSame(LauncherWallpaperPicker.parseQuery("random"), {active:false,query:"",scope:"all"},
                          "random outside wallpaper prefix is not intercepted")
            var entries = [{path:"/wallpapers/a.jpg",name:"a.jpg"},{path:"/wallpapers/b.jpg",name:"b.jpg"},{path:"/wallpapers/c.jpg",name:"c.jpg"}]
            var data = LauncherWallpaperPicker.emptyData()
            data = LauncherWallpaperPicker.recordUsage(data, "/wallpapers/b.jpg", "DP-1", 100)
            Test.same(LauncherWallpaperPicker.chooseRandomEntry(entries, data, "DP-1", 0).path, "/wallpapers/a.jpg",
                      "same monitor excludes last applied image")
            Test.same(LauncherWallpaperPicker.chooseRandomEntry(entries, data, "DP-1", 0.999999).path, "/wallpapers/c.jpg",
                      "random fraction selects deterministically in eligible set")
            Test.same(LauncherWallpaperPicker.chooseRandomEntry(entries, data, "HDMI-A-1", 0).path, "/wallpapers/a.jpg",
                      "other output has independent history")
            Test.same(LauncherWallpaperPicker.chooseRandomEntry([entries[1]], data, "DP-1", 0.5).path, "/wallpapers/b.jpg",
                      "single available image remains eligible")
            Test.same(LauncherWallpaperPicker.chooseRandomEntry([], data, "DP-1", 0), null, "empty catalog has no random selection")
            Test.same(LauncherWallpaperPicker.chooseRandomEntry([{path:"/wallpapers/readme.txt"}], data, "DP-1", 0), null,
                      "unsupported files cannot be selected")
            var filtered = LauncherWallpaperPicker.buildResults("forest", [
                {path:"/wallpapers/forest.jpg",name:"forest.jpg"}, {path:"/wallpapers/ocean.jpg",name:"ocean.jpg"}
            ], containsScore, LauncherWallpaperPicker.MAX_WALLPAPERS)
            Test.deepSame(filtered.map(function(item) { return item.path }), ["/wallpapers/forest.jpg"],
                          "random mode can be restricted to normal search results")
            Test.check(launcherSource.text().indexOf("wallpaperRandomMode") >= 0, "Launcher retains random wallpaper mode wiring")
        })

        // Port of test_launcher_emoji_picker.sh.
        Test.runCase("Launcher emoji-only picker", function() {
            Test.same(LauncherEmojiPicker.parseQuery("emoji").active, true, "bare emoji prefix opens picker")
            Test.same(LauncherEmojiPicker.parseQuery("emoji smile").query, "smile", "English query is parsed")
            Test.same(LauncherEmojiPicker.parseQuery("эмодзи сердце").query, "сердце", "Russian query is parsed")
            Test.same(LauncherEmojiPicker.parseQuery("smile").active, false, "ordinary query is not intercepted")
            Test.same(LauncherEmojiPicker.parseQuery("emojiCustom").active, false, "prefix requires token boundary")
            Test.same(LauncherEmojiPicker.EMOJI_ENTRIES.length, 153, "legacy catalog remains 153 entries")
            Test.same(LauncherEmojiPicker.parseUnicodeQuery("u U+2014").active, true, "Unicode symbols have separate command")
            Test.same(LauncherEmojiPicker.parseQuery("u U+2014").active, false, "emoji parser does not intercept Unicode command")
            var all = LauncherEmojiPicker.buildResults("", fuzzyScore, 400)
            Test.same(all.length, LauncherEmojiPicker.EMOJI_ENTRIES.length, "bare emoji picker exposes only emoji entries")
            Test.check(all.every(function(item) { return item.kind === "emoji" && item.emoji && item.name && item.category }),
                       "emoji results remain copy-ready and labeled")
            var smile = LauncherEmojiPicker.buildResults("smile", fuzzyScore, 200)
            Test.check(smile.some(function(item) { return item.emoji === "😀" || item.emoji === "😊" }), "English smile search finds smiling faces")
            Test.check(LauncherEmojiPicker.buildResults("кошка", fuzzyScore, 200).some(function(item) { return item.emoji === "🐱" }),
                       "Russian aliases find cat emoji")
            Test.check(LauncherEmojiPicker.buildResults("сердце", fuzzyScore, 200).some(function(item) { return item.emoji === "❤️" }),
                       "Russian aliases find red heart")
            Test.same(LauncherEmojiPicker.buildResults("qzxv-no-match", fuzzyScore, 200).length, 0, "unmatched query returns no results")
            Test.same(LauncherEmojiPicker.buildResults("", fuzzyScore, 3).length, 3, "result cap is respected")
            Test.same(LauncherEmojiPicker.buildResults("", fuzzyScore, 500).length, 153, "emoji result builder excludes Unicode symbols")
            Test.same(LauncherEmojiPicker.buildUnicodeResults("", fuzzyScore, 500).length, 193, "Unicode builder owns separate catalog")
        })

        // Port of test_launcher_emoji_preferences.sh.
        Test.runCase("Launcher emoji favorites and usage", function() {
            Test.deepSame(LauncherEmojiPicker.emptyData(), {version:1,favorites:[],usage:[]}, "empty storage has stable v1 shape")
            var data = LauncherEmojiPicker.toggleFavorite(LauncherEmojiPicker.emptyData(), "❤️")
            Test.check(data.favorites.indexOf("❤️") >= 0, "known emoji can be favorited")
            data = LauncherEmojiPicker.toggleFavorite(data, "❤️")
            Test.same(data.favorites.indexOf("❤️"), -1, "favorite toggle removes existing entry")
            Test.same(LauncherEmojiPicker.toggleFavorite(LauncherEmojiPicker.emptyData(), "not-an-emoji").favorites.length, 0,
                      "unknown entry cannot be favorited")
            data = LauncherEmojiPicker.toggleFavorite(data, "❤️")
            data = LauncherEmojiPicker.recordUsage(data, "🐱", 100)
            data = LauncherEmojiPicker.recordUsage(data, "🚀", 200)
            data = LauncherEmojiPicker.recordUsage(data, "🐱", 300)
            var catUse = null
            for (var i = 0; i < data.usage.length; ++i) if (data.usage[i].emoji === "🐱") catUse = data.usage[i]
            Test.same(catUse.count, 2, "usage counted per successful copy")
            Test.same(catUse.lastUsed, 300, "last-use timestamp refreshes")
            Test.same(data.usage[0].emoji, "🐱", "usage list is most-recent-first")
            var roundTrip = LauncherEmojiPicker.parseData(LauncherEmojiPicker.serializeData(data))
            Test.deepSame(roundTrip, data, "favorites and usage survive storage roundtrip")
            Test.deepSame(LauncherEmojiPicker.parseData("{bad json"), LauncherEmojiPicker.emptyData(), "corrupt storage is ignored")
            var sanitized = LauncherEmojiPicker.normalizeData({favorites:["❤️","❤️","ghost"],usage:[
                {emoji:"🐱",count:1,lastUsed:1},{emoji:"🐱",count:2,lastUsed:3},{emoji:"ghost",count:99,lastUsed:9}
            ]})
            Test.deepSame(sanitized.favorites, ["❤️"], "unknown and duplicate favorites are discarded")
            Test.deepSame(sanitized.usage, [{emoji:"🐱",count:3,lastUsed:3}], "duplicate usage records merge and unknown emoji is discarded")
            var merged = LauncherEmojiPicker.applyMutations(LauncherEmojiPicker.parseData(LauncherEmojiPicker.serializeData(data)), [
                {type:"toggleFavorite",emoji:"👍"}, {type:"recordUsage",emoji:"👍",timestamp:400}, {type:"recordUsage",emoji:"💡",timestamp:500}
            ])
            Test.check(merged.favorites.indexOf("👍") >= 0, "startup merge preserves favorite toggle")
            var thumbUse = null, bulbUse = null
            for (var j = 0; j < merged.usage.length; ++j) {
                if (merged.usage[j].emoji === "👍") thumbUse = merged.usage[j]
                if (merged.usage[j].emoji === "💡") bulbUse = merged.usage[j]
            }
            Test.same(thumbUse.count, 1, "startup merge preserves copy event")
            Test.same(bulbUse.lastUsed, 500, "startup merge preserves timestamp")
            var ordered = LauncherEmojiPicker.buildResults("", fuzzyScore, 200, merged)
            Test.same(ordered[0].emoji, "👍", "favorites appear before other catalog entries")
            Test.check(ordered[0].isFavorite, "favorite metadata is exposed")
            var recentNonFavorite = ordered.filter(function(item) { return item.isRecent && !item.isFavorite })
            Test.check(recentNonFavorite.length <= LauncherEmojiPicker.MAX_RECENT_EMOJIS, "recent section is bounded")
            Test.same(recentNonFavorite[0].emoji, "💡", "recent items sort by last-use time")
            var catResult = null
            for (var k = 0; k < ordered.length; ++k) if (ordered[k].emoji === "🐱") catResult = ordered[k]
            Test.same(catResult.usageCount, 2, "usage count is attached to result")
            Test.check(LauncherEmojiPicker.buildResults("cat", fuzzyScore, 200, merged).some(function(item) { return item.emoji === "🐱" }),
                       "search remains functional with stored data")
            var allResults = LauncherEmojiPicker.buildResults("", fuzzyScore, 400, merged)
            Test.same(emojiValues(allResults).length, 153, "stored data does not change catalog size")
            var unique = {}
            for (var m = 0; m < allResults.length; ++m) unique[allResults[m].emoji] = true
            Test.same(Object.keys(unique).length, 153, "favorites and recents do not duplicate catalog entries")
        })

        // Port of test_launcher_emoji_views.sh.
        Test.runCase("Launcher emoji favorites and recents views", function() {
            var favoriteAliases = ["favorites","favorite","fav","starred","избранное","избранные"]
            for (var i = 0; i < favoriteAliases.length; ++i) {
                var parsed = LauncherEmojiPicker.parseQuery("emoji " + favoriteAliases[i])
                Test.same(parsed.active, true, "favorite alias activates picker")
                Test.same(parsed.scope, "favorites", "favorite alias selects scope")
                Test.same(parsed.query, "", "favorite alias leaves no residual query")
            }
            var recentAliases = ["recent","recents","recently","history","used","недавние","последние","история"]
            for (var j = 0; j < recentAliases.length; ++j)
                Test.same(LauncherEmojiPicker.parseQuery("emoji " + recentAliases[j]).scope, "recent", "recent alias selects scope")
            Test.deepSame(LauncherEmojiPicker.parseQuery("emoji favorites heart"), {active:true,query:"heart",scope:"favorites"},
                          "query can narrow favorites")
            Test.deepSame(LauncherEmojiPicker.parseQuery("emoji recent cat"), {active:true,query:"cat",scope:"recent"},
                          "query can narrow recents")
            Test.deepSame(LauncherEmojiPicker.parseQuery("emoji heart"), {active:true,query:"heart",scope:"all"},
                          "normal search keeps all-catalog scope")
            Test.same(LauncherEmojiPicker.parseQuery("something else").active, false, "unrelated query is not intercepted")
            var data = LauncherEmojiPicker.emptyData()
            data = LauncherEmojiPicker.toggleFavorite(data, "❤️")
            data = LauncherEmojiPicker.toggleFavorite(data, "🐱")
            data = LauncherEmojiPicker.recordUsage(data, "🚀", 100)
            data = LauncherEmojiPicker.recordUsage(data, "🐶", 150)
            data = LauncherEmojiPicker.recordUsage(data, "🐱", 200)
            data = LauncherEmojiPicker.recordUsage(data, "💡", 300)
            var favorites = LauncherEmojiPicker.buildResults("", fuzzyScore, 200, data, "favorites")
            Test.deepSame(emojiValues(favorites), ["🐱","❤️"], "favorite scope contains only favorites in newest-first order")
            Test.check(favorites.every(function(item) { return item.isFavorite }), "favorite scope leaks no ordinary results")
            var favoriteHeart = LauncherEmojiPicker.buildResults("heart", fuzzyScore, 200, data, "favorites")
            Test.check(favoriteHeart.length > 0 && favoriteHeart.every(function(item) { return item.isFavorite }), "query filters only favorites")
            Test.check(!favoriteHeart.some(function(item) { return item.emoji === "🐱" }), "nonmatching favorite is excluded")
            var recents = LauncherEmojiPicker.buildResults("", fuzzyScore, 200, data, "recent")
            Test.deepSame(emojiValues(recents), ["💡","🐶","🚀"], "recent scope is newest-first and excludes favorites")
            Test.check(recents.every(function(item) { return item.isRecent && !item.isFavorite }), "recent scope contains only recent non-favorites")
            var recentSearch = LauncherEmojiPicker.buildResults("dog", fuzzyScore, 200, data, "recent")
            Test.check(recentSearch.some(function(item) { return item.emoji === "🐶" }) && recentSearch.every(function(item) { return item.isRecent && !item.isFavorite }),
                       "query filters inside recent scope")
            for (var n = 0; n < 16; ++n)
                data = LauncherEmojiPicker.recordUsage(data, LauncherEmojiPicker.EMOJI_ENTRIES[n].emoji, 1000 + n)
            var bounded = LauncherEmojiPicker.buildResults("", fuzzyScore, 200, data, "recent")
            Test.same(bounded.length, LauncherEmojiPicker.MAX_RECENT_EMOJIS, "recent scope uses 12-item quick-access cap")
            Test.same(bounded[0].emoji, LauncherEmojiPicker.EMOJI_ENTRIES[15].emoji, "recent list remains most-recent-first")
            var all = LauncherEmojiPicker.buildResults("", fuzzyScore, 400, data)
            Test.same(all.length, 153, "default emoji view contains only emoji")
            var unique = {}
            for (var p = 0; p < all.length; ++p) unique[all[p].emoji] = true
            Test.same(Object.keys(unique).length, all.length, "emoji-only results remain unique")
            var unicode = LauncherEmojiPicker.buildUnicodeResults("", fuzzyScore, 400)
            Test.check(unicode.every(function(item) { return item.kind === "unicodeSymbol" }), "Unicode results are separate")
            Test.check(LauncherEmojiPicker.emptyStateMessage("favorites").indexOf("избранном") >= 0, "favorite empty state is specific")
            Test.check(LauncherEmojiPicker.emptyStateMessage("recent").indexOf("Недавних") >= 0, "recent empty state is specific")
            Test.check(LauncherEmojiPicker.emptyStateMessage("all", "emoji").indexOf("Эмодзи не найдены") >= 0, "emoji empty state is emoji-specific")
            Test.check(LauncherEmojiPicker.emptyStateMessage("all", "unicode").indexOf("Символы Unicode не найдены") >= 0, "Unicode empty state is separate")
        })

        Test.finish("launcher-integration", 11)
    }
}
