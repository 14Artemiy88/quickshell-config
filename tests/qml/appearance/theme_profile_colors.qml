import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsMetadata.js" as SettingsMetadata
import "../../../js/settings/SettingsSchema.js" as SettingsSchema
import "../../../js/settings/SettingsProfiles.js" as SettingsProfiles
import "../../../js/settings/SettingsThemes.js" as SettingsThemes
import "../../../js/settings/SettingsThemeManager.js" as SettingsThemeManager
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: colorsSectionSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsColorsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerSectionSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsPlayerSection.qml"); blockLoading: true; printErrors: false }

    function clone(value) { return JSON.parse(JSON.stringify(value)) }
    function makeThemeOwner(customThemes, activeTheme) {
        return {
            activeTheme: activeTheme || "14 Theme",
            builtinThemeNames: SettingsThemes.builtinThemeNames.slice(),
            customThemes: clone(customThemes || {}),
            colorNames: SettingsMetadata.colorNames,
            themeManagedColorNames: SettingsMetadata.themeManagedColorNames,
            independentThemeColorNames: SettingsMetadata.independentThemeColorNames,
            themeDraft: {}, themeDraftSource: "", themeDraftRevision: 0, themeStateRevision: 0,
            saveCount: 0,
            save: function() { this.saveCount++ },
            profiles: {}, profileStorageFormat: "legacy-full"
        }
    }

    Component.onCompleted: {
        Test.begin()

        // Port of test_color_preferences_survive_default_changes.sh.
        Test.runCase("persisted colors remain canonical across default changes", function() {
            Test.same(SettingsSchema.normalizeSavedColor("#FFABCDEF", "#000000"), "#ffabcdef", "ARGB hex is lowercased")
            Test.same(SettingsSchema.normalizeSavedColor("#ABCDEF", "#000000"), "#abcdef", "RGB hex is lowercased")
            Test.same(SettingsSchema.normalizeSavedColor("TRANSPARENT", "#000000"), "transparent", "transparent is canonical")
            Test.same(SettingsSchema.normalizeSavedColor("#1234567", "#aabbcc"), "#aabbcc", "invalid seven-digit color uses fallback")
            var fallback = SettingsThemes.palette("14 Theme", {})
            var palette = clone(fallback)
            palette.accent = "#AB12CD"
            var normalized = SettingsSchema.normalizeCustomThemes({ "User Palette": palette }, fallback)
            Test.same(normalized["User Palette"].accent, "#ab12cd", "custom palette values are normalized")
            Test.same(normalized["User Palette"].text, fallback.text, "unchanged defaults retain their values")
        })

        // Port of test_custom_theme_color_migration.sh.
        Test.runCase("legacy custom theme color migration", function() {
            var fallback = SettingsThemes.palette("14 Theme", {})
            var legacy = {
                baseColor: "#123456",
                accent: { valid: true, a: 1, r: 0.2, g: 0.4, b: 0.6 },
                ram: "#654321",
                metricTrack: "#7f112233",
                text: "#fefefe",
                background: { valid: false, a: NaN, r: 0, g: 0, b: 0 },
                futureColor: "#abcdef"
            }
            var normalized = SettingsSchema.normalizeCustomThemes({ "Legacy Palette": legacy, Bad: null }, fallback)
            Test.same(normalized["Legacy Palette"].accent, "#ff336699", "legacy QColor object becomes canonical ARGB")
            Test.same(normalized["Legacy Palette"].background, fallback.background, "invalid legacy color falls back")
            Test.same(normalized["Legacy Palette"].tempVeryCold, fallback.tempVeryCold, "new palette keys inherit defaults")
            Test.same(normalized["Legacy Palette"].topAppsCpuBarColor, "#ff336699", "legacy CPU bar inherits accent")
            Test.same(normalized["Legacy Palette"].topAppsRamBarColor, "#654321", "legacy RAM bar inherits RAM color")
            Test.same(normalized["Legacy Palette"].topAppsCpuBarTrackColor, "#7f112233", "legacy track inherits metricTrack")
            Test.same(normalized["Legacy Palette"].futureColor, "#abcdef", "unknown valid colors are retained")
            Test.same(normalized.Bad, undefined, "invalid custom theme entry is ignored")
        })

        // Port of test_theme_independent_colors_are_not_palette_state.sh.
        Test.runCase("independent component colors do not dirty global palette", function() {
            Test.same(SettingsMetadata.themeManagedColorNames.length + SettingsMetadata.independentThemeColorNames.length,
                      SettingsMetadata.colorNames.length, "managed and independent roles cover every color")
            var independent = SettingsMetadata.independentThemeColorNames
            var nord = SettingsThemes.palette("Nord", {})
            var config = clone(nord)
            for (var i = 0; i < independent.length; ++i) config[independent[i]] = "#123456"
            var owner = makeThemeOwner({}, "Nord")
            Test.same(SettingsThemeManager.isCurrentThemeModified(owner, SettingsThemes, SettingsMetadata.colorNames, config),
                      false, "independent colors do not mark theme modified")
            config.accent = "#010203"
            Test.same(SettingsThemeManager.isCurrentThemeModified(owner, SettingsThemes, SettingsMetadata.colorNames, config),
                      true, "managed color changes mark theme modified")
            for (var j = 0; j < independent.length; ++j) config[independent[j]] = "#654321"
            Test.same(SettingsThemeManager.applyTheme(owner, SettingsThemes, config, "Dracula"), true, "built-in theme applies")
            for (var k = 0; k < independent.length; ++k)
                Test.same(config[independent[k]], "#654321", independent[k] + " survives theme switch")
            Test.same(SettingsThemeManager.isCurrentThemeModified(owner, SettingsThemes, SettingsMetadata.colorNames, config),
                      false, "preserved independent colors do not dirty new theme")
        })

        // Port of test_theme_management_guardrails.sh.
        Test.runCase("custom theme names and draft colors are guarded", function() {
            Test.same(SettingsThemeManager.validNewThemeName("Work Palette"), true, "ordinary name is accepted")
            Test.same(SettingsThemeManager.validNewThemeName("X".repeat(33)), false, "overlong name is rejected")
            Test.same(SettingsThemeManager.validNewThemeName("constructor"), false, "reserved object key is rejected")
            Test.same(SettingsThemeManager.validNewThemeName("__proto__"), false, "prototype key is rejected")
            Test.same(SettingsThemeManager.validNewThemeName("14 Theme"), true, "built-in name validity is separated from shadowing policy")
            var owner = makeThemeOwner({}, "Nord")
            owner.themeDraft = clone(SettingsThemes.palette("Nord", {}))
            Test.same(SettingsThemeManager.setThemeDraftColor(owner, "accent", "#ABCDEF"), true, "valid draft color is accepted")
            Test.same(owner.themeDraft.accent, "#abcdef", "draft color is canonicalized immediately")
            Test.same(SettingsThemeManager.setThemeDraftColor(owner, "accent", "#1234567"), false, "invalid draft color is rejected")
            Test.same(owner.themeDraft.accent, "#abcdef", "invalid draft color does not overwrite prior value")
            Test.same(SettingsThemeManager.setThemeDraftColor(owner, "playerProgressTrack", "#010203"), false,
                      "independent component color cannot enter global theme draft")
        })

        // Port of test_theme_palette_roundtrip_canonicalization.sh.
        Test.runCase("theme palette export/import canonicalization", function() {
            var builtin = SettingsThemes.palette("14 Theme", {})
            var source = clone(builtin)
            source.accent = "#ab12cd"
            var uppercase = {}
            var keys = Object.keys(source)
            for (var i = 0; i < keys.length; ++i) {
                var key = keys[i]
                uppercase[key] = typeof source[key] === "string" && source[key].charAt(0) === "#"
                    ? source[key].toUpperCase() : source[key]
            }
            var normalized = SettingsSchema.normalizeCustomThemes({ "Exported Palette": uppercase }, builtin)
            Test.same(normalized["Exported Palette"].accent, "#ab12cd", "uppercase exported accent returns to canonical lowercase")
            for (var j = 0; j < Object.keys(builtin).length; ++j) {
                var paletteKey = Object.keys(builtin)[j]
                if (typeof builtin[paletteKey] === "string" && builtin[paletteKey].charAt(0) === "#")
                    Test.same(normalized["Exported Palette"][paletteKey], String(uppercase[paletteKey]).toLowerCase(),
                              "palette key canonicalized: " + paletteKey)
            }
            Test.same(SettingsThemeManager.validColorValue("TRANSPARENT"), true, "transparent remains a valid theme color")
        })

        // Port of test_theme_switch_preserves_independent_component_colors.sh.
        Test.runCase("theme switch and save preserve independent component colors", function() {
            var owner = makeThemeOwner({}, "Nord")
            var config = clone(SettingsThemes.palette("Nord", {}))
            var independent = SettingsMetadata.independentThemeColorNames
            for (var i = 0; i < independent.length; ++i) config[independent[i]] = "#778899"
            Test.same(SettingsThemeManager.applyTheme(owner, SettingsThemes, config, "Dracula"), true, "switch to Dracula succeeds")
            for (var j = 0; j < independent.length; ++j)
                Test.same(config[independent[j]], "#778899", independent[j] + " retained on switch")
            config.accent = "#abcdef"
            Test.same(SettingsThemeManager.saveCurrentTheme(owner, SettingsMetadata.colorNames, config, "Saved Palette"), true,
                      "saving current palette succeeds")
            for (var k = 0; k < independent.length; ++k)
                Test.same(Object.prototype.hasOwnProperty.call(owner.customThemes["Saved Palette"], independent[k]), false,
                          independent[k] + " excluded from stored global palette")
        })

        Test.runCase("Breeze built-in palette matches the KDE light color scheme", function() {
            Test.same(SettingsThemes.builtinThemeNames.indexOf("Breeze") >= 0, true, "Breeze is listed as a built-in theme")
            Test.same(SettingsThemes.description("Breeze"), "Светлая палитра KDE Plasma Breeze", "Breeze has a localized description")
            var breeze = SettingsThemes.palette("Breeze", {})
            Test.same(breeze.baseColor, "#bdc3c7", "Breeze uses the KDE neutral border gray")
            Test.same(breeze.accent, "#3daee9", "Breeze uses the Plasma blue accent")
            Test.same(breeze.text, "#232629", "Breeze uses the KDE charcoal foreground")
            Test.same(breeze.textDim, "#626c75", "Breeze keeps secondary text readable on light surfaces")
            Test.same(breeze.background, "#e6eff0f1", "Breeze adapts the light Window surface for translucent widgets")
            var managed = SettingsMetadata.themeManagedColorNames
            var breezeKeys = Object.keys(breeze)
            Test.same(breezeKeys.length, 51, "Breeze supplies the complete 51-color palette schema")
            for (var c = 0; c < breezeKeys.length; ++c) {
                var key = breezeKeys[c]
                Test.check(typeof breeze[key] === "string" && /^#[0-9a-f]{6}([0-9a-f]{2})?$/.test(breeze[key]),
                           "Breeze supplies a canonical color for " + key)
            }
            for (var m = 0; m < managed.length; ++m) {
                if (managed[m] === "settingsSubheading") continue // Compatibility color supplied by Config.
                Test.check(typeof breeze[managed[m]] === "string", "managed Breeze color exists: " + managed[m])
            }
            var owner = makeThemeOwner({}, "14 Theme")
            var breezePreview = SettingsThemeManager.preview(owner, SettingsThemes, "Breeze")
            Test.same(breezePreview.length, 6, "Breeze participates in the common theme preview")
            Test.same(breezePreview[0], "#bdc3c7", "theme card previews the Breeze neutral border color")
            Test.same(breezePreview[1], "#3daee9", "theme card previews the Plasma blue accent")
            var config = clone(SettingsThemes.palette("14 Theme", {}))
            var independent = SettingsMetadata.independentThemeColorNames
            for (var i = 0; i < independent.length; ++i) config[independent[i]] = "#123456"
            Test.same(SettingsThemeManager.applyTheme(owner, SettingsThemes, config, "Breeze"), true, "Breeze applies through the normal theme manager")
            Test.same(config.accent, "#3daee9", "Breeze accent reaches Config")
            for (var j = 0; j < independent.length; ++j)
                Test.same(config[independent[j]], "#123456", independent[j] + " remains profile-scoped")
            Test.same(SettingsThemeManager.isCurrentThemeModified(owner, SettingsThemes, SettingsMetadata.colorNames, config),
                      false, "a freshly applied Breeze palette is not modified")

            Test.same(SettingsThemes.builtinThemeNames.indexOf("Breeze Dark") >= 0, true,
                      "Breeze Dark is listed as a separate built-in theme")
            Test.same(SettingsThemes.description("Breeze Dark"), "Тёмная палитра KDE Plasma Breeze",
                      "Breeze Dark has a localized description")
            var breezeDark = SettingsThemes.palette("Breeze Dark", {})
            Test.same(breezeDark.baseColor, "#393e43", "Breeze Dark uses the KDE QPalette Light shade for general outlines")
            Test.same(breezeDark.accent, "#3daee9", "Breeze Dark uses KDE DecorationFocus / Selection blue")
            Test.same(breezeDark.text, "#fcfcfc", "Breeze Dark uses KDE ForegroundNormal")
            Test.same(breezeDark.textMuted, "#a1a9b1", "Breeze Dark uses KDE ForegroundInactive")
            Test.same(breezeDark.textDim, "#a1a9b1", "Breeze Dark uses KDE inactive foreground for dim text")
            Test.same(breezeDark.textDisabled, "#606263", "Breeze Dark uses the KDE disabled QPalette Text role")
            Test.same(breezeDark.black, "#141618", "Breeze Dark uses the upstream View background as its dark ink")
            Test.same(breezeDark.background, "#e6202326", "Breeze Dark adapts the official Window background")
            Test.same(breezeDark.calendarBackground, "#f2141618", "Breeze Dark uses the official View background for calendar content")
            Test.same(breezeDark.settingsBackground, "#f2202326", "Breeze Dark uses the official Window background for Settings")
            Test.same(breezeDark.settingsBorder, "#2e3337", "Breeze Dark Settings border uses the KDE QPalette Midlight shade")
            Test.same(breezeDark.playerProgressTrack, "#661d1f22", "Breeze Dark progress track adapts KDE AlternateBase")
            Test.same(breezeDark.volumeTrack, "#991d1f22", "Breeze Dark volume track adapts KDE AlternateBase")
            Test.same(breezeDark.networkUpload, "#27ae60", "Breeze Dark maps upload to KDE ForegroundPositive")
            Test.same(breezeDark.networkDownload, "#1d99f3", "Breeze Dark maps download to KDE ForegroundLink")
            var breezeDarkKeys = Object.keys(breezeDark)
            Test.same(breezeDarkKeys.length, 51, "Breeze Dark supplies the complete 51-color palette schema")
            for (var d = 0; d < breezeDarkKeys.length; ++d) {
                var darkKey = breezeDarkKeys[d]
                Test.check(typeof breezeDark[darkKey] === "string" && /^#[0-9a-f]{6}([0-9a-f]{2})?$/.test(breezeDark[darkKey]),
                           "Breeze Dark supplies a canonical color for " + darkKey)
            }
            for (var dm = 0; dm < managed.length; ++dm) {
                if (managed[dm] === "settingsSubheading") continue
                Test.check(typeof breezeDark[managed[dm]] === "string", "managed Breeze Dark color exists: " + managed[dm])
            }
            var breezeDarkPreview = SettingsThemeManager.preview(owner, SettingsThemes, "Breeze Dark")
            Test.same(breezeDarkPreview.length, 6, "Breeze Dark participates in the common theme preview")
            Test.same(breezeDarkPreview[0], "#393e43", "theme card previews the Breeze Dark KDE QPalette Light shade")
            Test.same(breezeDarkPreview[1], "#3daee9", "theme card previews the Breeze Dark Plasma blue accent")
            var darkConfig = clone(SettingsThemes.palette("14 Theme", {}))
            for (var di = 0; di < independent.length; ++di) darkConfig[independent[di]] = "#123456"
            Test.same(SettingsThemeManager.applyTheme(owner, SettingsThemes, darkConfig, "Breeze Dark"), true,
                      "Breeze Dark applies through the normal theme manager")
            Test.same(darkConfig.accent, "#3daee9", "Breeze Dark accent reaches Config")
            for (var dj = 0; dj < independent.length; ++dj)
                Test.same(darkConfig[independent[dj]], "#123456", independent[dj] + " remains profile-scoped with Breeze Dark")
            Test.same(SettingsThemeManager.isCurrentThemeModified(owner, SettingsThemes, SettingsMetadata.colorNames, darkConfig),
                      false, "a freshly applied Breeze Dark palette is not modified")
        })

        Test.finish("appearance-theme-profile-colors", 7)
    }
}
