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

    function has(source, token, label) { Test.check(String(source).indexOf(token) >= 0, label || token) }

    Component.onCompleted: {
        Test.begin()

        // Port of test_launcher_navigation_hints_style_settings.sh.
        Test.runCase("Launcher navigation hints clamp profiles, retain zero height, reset correctly and own their dirty state", function() {
            var config = {
                launcherNavigationHintsHeight: 24,
                launcherNavigationHintsFontSize: 11,
                launcherNavigationHintsTextY: 0
            }
            ApplyVisual.apply(config, {
                launcherNavigationHintsHeight: 99,
                launcherNavigationHintsFontSize: 2,
                launcherNavigationHintsTextY: -99
            })
            Test.same(config.launcherNavigationHintsHeight, 48, "height clamps to its upper bound")
            Test.same(config.launcherNavigationHintsFontSize, 8, "font size clamps to its lower bound")
            Test.same(config.launcherNavigationHintsTextY, -48, "text offset clamps to its lower bound")
            ApplyVisual.apply(config, {
                launcherNavigationHintsHeight: 0,
                launcherNavigationHintsFontSize: 15,
                launcherNavigationHintsTextY: 12
            })
            Test.same(config.launcherNavigationHintsHeight, 0, "zero height remains valid")
            Test.same(config.launcherNavigationHintsFontSize, 15, "valid font size is preserved")
            Test.same(config.launcherNavigationHintsTextY, 12, "valid text offset is preserved")

            var owner = {
                activeProfile: "legacy",
                profiles: { legacy: {} },
                saveCount: 0,
                save: function() { this.saveCount += 1 }
            }
            var resetConfig = { launcherNavigationHintsHeight: 40, launcherNavigationHintsFontSize: 16, launcherNavigationHintsTextY: 20 }
            Resets.resetLauncherSettings(owner, resetConfig)
            Test.same(resetConfig.launcherShowNavigationHints, true, "legacy profiles retain visible navigation hints")
            Test.same(resetConfig.launcherNavigationHintsHeight, 24, "legacy profiles receive default hint height")
            Test.same(resetConfig.launcherNavigationHintsFontSize, 11, "legacy profiles receive default hint font size")
            Test.same(resetConfig.launcherNavigationHintsTextY, 0, "legacy profiles receive default hint text offset")

            var configText = configSource.text(), defaultsText = defaultsSource.text()
            var persistText = persistenceSource.text(), resetText = resetsSource.text()
            var launcherHintScope = SettingsSubTabScopes.changeSpec("launcher", 1)
            var uiText = settingsSource.text(), launcherText = launcherSource.text()
            var keys = ["launcherNavigationHintsHeight", "launcherNavigationHintsFontSize", "launcherNavigationHintsTextY"]
            has(configText, "property bool launcherShowNavigationHints", "Config declares hint visibility")
            has(defaultsText, "launcherShowNavigationHints: true", "new profiles show navigation hints by default")
            has(persistText, "launcherShowNavigationHints: config.launcherShowNavigationHints", "hint visibility is persisted")
            has(resetText, '"launcherShowNavigationHints"', "launcher reset scope includes hint visibility")
            Test.check(launcherHintScope.keys.indexOf("launcherShowNavigationHints") >= 0, "Launcher subtab selector tracks hint visibility")
            has(uiText, 'label: "Отображать панель подсказок"', "settings UI exposes hint visibility")
            has(uiText, "checked: Config.launcherShowNavigationHints", "visibility checkbox binds the Config property")
            for (var i = 0; i < keys.length; ++i) {
                var key = keys[i]
                has(configText, "property int " + key, "Config declares " + key)
                has(defaultsText, key + ":", "profile defaults include " + key)
                has(persistText, key + ": config." + key, "profile persistence includes " + key)
                has(resetText, '"' + key + '"', "launcher reset scope includes " + key)
                Test.check(launcherHintScope.keys.indexOf(key) >= 0, "Launcher subtab selector tracks " + key)
                has(uiText, "value: Config." + key, "settings UI binds " + key)
                has(uiText, 'targetProperty: "' + key + '"', "settings UI writes " + key)
            }
            has(uiText, 'heading: "Панель подсказок"', "hints have a dedicated framed group")
            has(uiText, 'label: "Отображать панель подсказок"', "visibility checkbox is present")
            has(uiText, 'changeKeys: ({ keys: ["launcherShowNavigationHints", "launcherNavigationHintsHeight", "launcherNavigationHintsFontSize", "launcherNavigationHintsTextY"] })', "hint controls own all four dirty keys")
            has(uiText, "minimum: 0", "hint height accepts zero")
            has(uiText, "maximum: 48", "hint height upper bound is exposed")
            has(uiText, "minimum: 8", "hint font lower bound is exposed")
            has(uiText, "maximum: 18", "hint font upper bound is exposed")
            has(uiText, "minimum: -48", "hint offset lower bound is exposed")
            has(uiText, "maximum: 48", "hint offset upper bound is exposed")
            has(uiText, "id: launcherNavigationHintsControlsClip", "hint controls are clipped as a group")
            has(uiText, "height: Config.launcherShowNavigationHints ? launcherNavigationHintsControls.implicitHeight : 0", "hidden controls collapse to zero height")
            has(uiText, "opacity: Config.launcherShowNavigationHints ? 1 : 0", "hidden controls fade out")
            has(uiText, "Behavior on height", "height transition is animated")
            has(uiText, "Behavior on opacity", "opacity transition is animated")
            has(uiText, 'changeKeys: ({ keys: ["launcherVimKeybinds"] })', "keyboard navigation dirty state remains separate")
            has(launcherText, "Layout.preferredHeight: Config.launcherNavigationHintsHeight", "footer uses configured height")
            has(launcherText, "Layout.minimumHeight: 0", "footer may collapse completely")
            has(launcherText, "font.pixelSize: Config.uiFontSize(Config.launcherNavigationHintsFontSize)", "footer uses configured font size")
            has(launcherText, "transform: Translate { y: Config.launcherNavigationHintsTextY }", "footer uses configured text offset")
            has(resetText, "profile.launcherNavigationHintsHeight === undefined", "legacy reset fallback is present")
        })

        Test.finish("launcher-navigation-hints", 1)
    }
}
