import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsApplySystemVisual.js" as ApplyVisual
import "../../../js/settings/SettingsResets.js" as Resets
import "../../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaultsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: persistenceSource; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }
    FileView { id: resetsSource; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: settingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherSource; path: Qt.resolvedUrl("../../../components/launcher/Launcher.qml"); blockLoading: true; printErrors: false }


    Component.onCompleted: {
        Test.begin()

        // Port of test_launcher_navigation_hints_style_settings.sh.
        Test.runCase("Launcher navigation hints clamp profiles, retain zero height, reset correctly and own their dirty state", function() {
            var config = {
                launcherNavigationHintsHeight: 24,
                launcherNavigationHintsFont: "",
                launcherNavigationHintsFontSize: 11,
                launcherNavigationHintsColor: "",
                launcherNavigationHintsTextX: 0,
                launcherNavigationHintsTextY: 0
            }
            ApplyVisual.apply(config, {
                launcherNavigationHintsHeight: 99,
                launcherNavigationHintsFont: "Noto Sans",
                launcherNavigationHintsFontSize: 2,
                launcherNavigationHintsColor: "#aabbcc",
                launcherNavigationHintsTextX: 99,
                launcherNavigationHintsTextY: -99
            })
            Test.same(config.launcherNavigationHintsHeight, 48, "height clamps to its upper bound")
            Test.same(config.launcherNavigationHintsFont, "Noto Sans", "configured hint font is preserved")
            Test.same(config.launcherNavigationHintsFontSize, 8, "font size clamps to its lower bound")
            Test.same(config.launcherNavigationHintsColor, "#aabbcc", "configured hint color is preserved")
            Test.same(config.launcherNavigationHintsTextX, 48, "text X offset clamps to its upper bound")
            Test.same(config.launcherNavigationHintsTextY, -48, "text Y offset clamps to its lower bound")
            ApplyVisual.apply(config, {
                launcherNavigationHintsHeight: 0,
                launcherNavigationHintsFont: "Sans Serif",
                launcherNavigationHintsFontSize: 15,
                launcherNavigationHintsColor: "",
                launcherNavigationHintsTextX: -12,
                launcherNavigationHintsTextY: 12
            })
            Test.same(config.launcherNavigationHintsHeight, 0, "zero height remains valid")
            Test.same(config.launcherNavigationHintsFont, "Sans Serif", "valid hint font is preserved")
            Test.same(config.launcherNavigationHintsFontSize, 15, "valid font size is preserved")
            Test.same(config.launcherNavigationHintsColor, "", "empty hint color keeps theme inheritance")
            Test.same(config.launcherNavigationHintsTextX, -12, "valid text X offset is preserved")
            Test.same(config.launcherNavigationHintsTextY, 12, "valid text Y offset is preserved")

            var owner = {
                activeProfile: "legacy",
                profiles: { legacy: {} },
                saveCount: 0,
                save: function() { this.saveCount += 1 }
            }
            var resetConfig = { launcherNavigationHintsHeight: 40, launcherNavigationHintsFont: "Other", launcherNavigationHintsFontSize: 16, launcherNavigationHintsColor: "#ffffff", launcherNavigationHintsTextX: 20, launcherNavigationHintsTextY: 20 }
            Resets.resetLauncherSettings(owner, resetConfig)
            Test.same(resetConfig.launcherShowNavigationHints, true, "legacy profiles retain visible navigation hints")
            Test.same(resetConfig.launcherNavigationHintsHeight, 24, "legacy profiles receive default hint height")
            Test.same(resetConfig.launcherNavigationHintsFont, "", "legacy profiles inherit the system UI font")
            Test.same(resetConfig.launcherNavigationHintsFontSize, 11, "legacy profiles receive default hint font size")
            Test.same(resetConfig.launcherNavigationHintsColor, "", "legacy profiles inherit the theme hint color")
            Test.same(resetConfig.launcherNavigationHintsTextX, 0, "legacy profiles receive default hint X offset")
            Test.same(resetConfig.launcherNavigationHintsTextY, 0, "legacy profiles receive default hint Y offset")

            var configText = configSource.text(), defaultsText = defaultsSource.text()
            var persistText = persistenceSource.text(), resetText = resetsSource.text()
            var launcherHintScope = SettingsSubTabScopes.changeSpec("launcher", 1)
            var uiText = settingsSource.text(), launcherText = launcherSource.text()
            var keys = ["launcherNavigationHintsHeight", "launcherNavigationHintsFont", "launcherNavigationHintsFontSize", "launcherNavigationHintsColor", "launcherNavigationHintsTextX", "launcherNavigationHintsTextY"]
            Test.includesText(configText, "property bool launcherShowNavigationHints", "Config declares hint visibility")
            Test.includesText(defaultsText, "launcherShowNavigationHints: true", "new profiles show navigation hints by default")
            Test.includesText(persistText, "launcherShowNavigationHints: config.launcherShowNavigationHints", "hint visibility is persisted")
            Test.includesText(resetText, '"launcherShowNavigationHints"', "launcher reset scope includes hint visibility")
            Test.check(launcherHintScope.keys.indexOf("launcherShowNavigationHints") >= 0, "Launcher subtab selector tracks hint visibility")
            Test.includesText(uiText, 'label: "Отображать панель подсказок"', "settings UI exposes hint visibility")
            Test.includesText(uiText, "checked: Config.launcherShowNavigationHints", "visibility checkbox binds the Config property")
            for (var i = 0; i < keys.length; ++i) {
                var key = keys[i]
                var configType = key === "launcherNavigationHintsFont" || key === "launcherNavigationHintsColor" ? "string" : "int"
                Test.includesText(configText, "property " + configType + " " + key, "Config declares " + key)
                Test.includesText(defaultsText, key + ":", "profile defaults include " + key)
                if (key === "launcherNavigationHintsColor")
                    Test.includesText(persistText, key + ": String(config." + key + ")", "profile persistence includes " + key)
                else
                    Test.includesText(persistText, key + ": config." + key, "profile persistence includes " + key)
                Test.includesText(resetText, '"' + key + '"', "launcher reset scope includes " + key)
                Test.check(launcherHintScope.keys.indexOf(key) >= 0, "Launcher subtab selector tracks " + key)
                if (key === "launcherNavigationHintsHeight") {
                    Test.includesText(uiText, "value: Config." + key, "settings UI binds " + key)
                    Test.includesText(uiText, 'targetProperty: "' + key + '"', "settings UI writes " + key)
                } else {
                    Test.includesText(uiText, '"' + key + '"', "shared text editor maps " + key)
                }
            }
            Test.includesText(uiText, 'heading: "Панель подсказок"', "hints have a dedicated framed group")
            Test.includesText(uiText, 'label: "Отображать панель подсказок"', "visibility checkbox is present")
            Test.includesText(uiText, 'changeKeys: ({ keys: ["launcherShowNavigationHints", "launcherNavigationHintsHeight"] })', "visibility group owns only visibility and panel height")
            Test.includesText(uiText, 'changeKeys: ({ keys: ["launcherNavigationHintsFont", "launcherNavigationHintsFontSize", "launcherNavigationHintsColor", "launcherNavigationHintsTextX", "launcherNavigationHintsTextY"] })', "shared text editor owns all five style keys")
            Test.includesText(uiText, "minimum: 0", "hint height accepts zero")
            Test.includesText(uiText, "maximum: 48", "hint height upper bound is exposed")
            Test.includesText(uiText, "minimum: 8", "hint font lower bound is exposed")
            Test.includesText(uiText, "maximum: 18", "hint font upper bound is exposed")
            Test.includesText(uiText, "offsetMinimum: -48", "hint offset lower bound is exposed")
            Test.includesText(uiText, "offsetMaximum: 48", "hint offset upper bound is exposed")
            Test.includesText(uiText, "id: launcherNavigationHintsControlsClip", "hint controls are clipped as a group")
            Test.includesText(uiText, "height: Config.launcherShowNavigationHints ? launcherNavigationHintsControls.implicitHeight : 0", "hidden controls collapse to zero height")
            Test.includesText(uiText, "opacity: Config.launcherShowNavigationHints ? 1 : 0", "hidden controls fade out")
            Test.includesText(uiText, "Behavior on height", "height transition is animated")
            Test.includesText(uiText, "Behavior on opacity", "opacity transition is animated")
            Test.includesText(uiText, 'changeKeys: ({ keys: ["launcherVimKeybinds"] })', "keyboard navigation dirty state remains separate")
            Test.includesText(launcherText, "Layout.preferredHeight: Config.launcherNavigationHintsHeight", "footer uses configured height")
            Test.includesText(launcherText, "Layout.minimumHeight: 0", "footer may collapse completely")
            Test.includesText(launcherText, "font.family: Config.resolveFontFamily(Config.launcherNavigationHintsFont)", "footer uses configured font family")
            Test.includesText(launcherText, "font.pixelSize: Config.uiFontSize(Config.launcherNavigationHintsFontSize)", "footer uses configured font size")
            Test.includesText(launcherText, "Config.launcherNavigationHintsColor : theme.textVeryDim", "footer preserves theme color inheritance")
            Test.includesText(launcherText, "transform: Translate { x: Config.launcherNavigationHintsTextX; y: Config.launcherNavigationHintsTextY }", "footer uses configured X/Y text offsets")
            Test.includesText(resetText, "profile.launcherNavigationHintsHeight === undefined", "legacy reset fallback is present")
        })

        Test.runCase("all Launcher text roles apply and reset their shared five-field style", function() {
            var config = {
                launcherTitleFont: "", launcherTitleFontSize: 18, launcherTitleColor: "#ffffff", launcherTitleX: 0, launcherTitleY: 0,
                launcherSearchFont: "", launcherSearchFontSize: 16, launcherSearchTextColor: "", launcherSearchTextX: 0, launcherSearchTextY: 0,
                launcherNavigationHintsFont: "", launcherNavigationHintsFontSize: 11, launcherNavigationHintsColor: "", launcherNavigationHintsTextX: 0, launcherNavigationHintsTextY: 0
            }
            ApplyVisual.apply(config, {
                launcherTitleFont: "Noto Sans", launcherTitleFontSize: 80, launcherTitleColor: "#112233", launcherTitleX: -99, launcherTitleY: 15,
                launcherSearchFont: "JetBrains Mono", launcherSearchFontSize: 22, launcherSearchTextColor: "#223344", launcherSearchTextX: 99, launcherSearchTextY: -99,
                launcherNavigationHintsFont: "Inter", launcherNavigationHintsFontSize: 13, launcherNavigationHintsColor: "#334455", launcherNavigationHintsTextX: -20, launcherNavigationHintsTextY: 20
            })
            Test.same(config.launcherTitleFont, "Noto Sans", "title font applies")
            Test.same(config.launcherTitleFontSize, 40, "title font size is clamped")
            Test.same(config.launcherTitleColor, "#112233", "title color applies")
            Test.same(config.launcherTitleX, -40, "title X is clamped")
            Test.same(config.launcherTitleY, 15, "title Y applies")
            Test.same(config.launcherSearchFont, "JetBrains Mono", "search font applies")
            Test.same(config.launcherSearchFontSize, 22, "search font size applies")
            Test.same(config.launcherSearchTextColor, "#223344", "search color applies")
            Test.same(config.launcherSearchTextX, 100, "search X is clamped")
            Test.same(config.launcherSearchTextY, -100, "search Y is clamped")
            Test.same(config.launcherNavigationHintsFont, "Inter", "navigation hint font applies")
            Test.same(config.launcherNavigationHintsFontSize, 13, "navigation hint font size applies")
            Test.same(config.launcherNavigationHintsColor, "#334455", "navigation hint color applies")
            Test.same(config.launcherNavigationHintsTextX, -20, "navigation hint X applies")
            Test.same(config.launcherNavigationHintsTextY, 20, "navigation hint Y applies")

            var owner = { activeProfile: "legacy", profiles: { legacy: {} }, save: function() {} }
            Resets.resetLauncherSettings(owner, config)
            Test.same(config.launcherTitleFont, "", "legacy profile restores title font default")
            Test.same(config.launcherTitleFontSize, 18, "legacy profile restores title font-size default")
            Test.same(config.launcherTitleColor, "#ffffff", "legacy profile restores title color default")
            Test.same(config.launcherTitleX, 0, "legacy profile restores title X default")
            Test.same(config.launcherTitleY, 0, "legacy profile restores title Y default")
            Test.same(config.launcherSearchFont, "", "legacy profile restores search font default")
            Test.same(config.launcherSearchFontSize, 16, "legacy profile restores search font-size default")
            Test.same(config.launcherSearchTextColor, "", "legacy profile restores search theme color")
            Test.same(config.launcherSearchTextX, 0, "legacy profile restores search X default")
            Test.same(config.launcherSearchTextY, 0, "legacy profile restores search Y default")
            Test.same(config.launcherNavigationHintsFont, "", "legacy profile restores hint font default")
            Test.same(config.launcherNavigationHintsColor, "", "legacy profile restores hint theme color")
            Test.same(config.launcherNavigationHintsTextX, 0, "legacy profile restores hint X default")
            Test.same(config.launcherNavigationHintsTextY, 0, "legacy profile restores hint Y default")
        })

        Test.finish("launcher-navigation-hints", 2)
    }
}
