import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/utils/DragReorder.js" as DragReorder
import "../../../js/settings/SettingsPageRegistry.js" as SettingsPageRegistry
import "../../../js/settings/SettingsSubTabScopes.js" as SettingsSubTabScopes
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: cavaSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsCavaSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigationSource; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: configSource; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        // Port of test_drag_reorder_primitive.sh.
        Test.runCase("shared drag reorder helpers preserve index and insertion rules", function() {
            Test.same(DragReorder.validIndex(0, 3), true, "first index is valid")
            Test.same(DragReorder.validIndex(3, 3), false, "count itself is not a valid index")
            Test.same(DragReorder.validIndex(1.5, 3), false, "fractional index is invalid")
            Test.same(DragReorder.destinationIndex(0, 2, true, 4), 2, "forward drop after target resolves after removal")
            Test.same(DragReorder.destinationIndex(3, 0, false, 4), 0, "backward drop before target resolves to front")
            Test.deepSame(DragReorder.move(["left", "middle", "right"], 0, 2), ["middle", "right", "left"], "array move preserves item order")
            Test.same(DragReorder.insertionGapCenter(4, 20, 2, "before"), 19, "insertion center uses previous bottom and spacing")
            Test.same(DragReorder.pointerInsideSourceRow(10, 20, 20, 0), true, "pointer inside source row is recognized")
            Test.same(DragReorder.nearestInsertionSlot([10, 30, 50], 34), 1, "nearest insertion slot selected")
        })

        // Port of test_launcher_builtin_action_subtabs.sh.
        Test.runCase("Launcher built-in action categories are peer subtabs", function() {
            Test.deepSame(SettingsPageRegistry.subtabsForPageId("launcherActions"),
                          ["Переходы", "Инструменты", "Пользовательские"], "Launcher Actions exposes three peer subtabs")
            var launcherMetadata = SettingsPageRegistry.pageMetadataForId("launcherActions")
            Test.check(!!launcherMetadata, "Launcher Actions metadata exists")
            Test.same(SettingsPageRegistry.saveScopeForPageId("launcherActions", 0), "launcher", "built-in actions share Launcher save scope")
            var section = navigationSource.text()
            Test.check(section.indexOf("settingsSubTabChangeSpec") >= 0, "navigation controller provides subtab change scopes")
            var transitionsSelector = SettingsSubTabScopes.changeSpec("launcherActions", 0)
            var toolsSelector = SettingsSubTabScopes.changeSpec("launcherActions", 1)
            Test.check(!!transitionsSelector && !!toolsSelector,
                       "built-in action dirty state defines separate transition and tools selectors")
            var transitionActions = transitionsSelector.arrayContains.launcherDisabledBuiltinActions
            var toolActions = toolsSelector.arrayContains.launcherDisabledBuiltinActions
            Test.check(transitionActions.indexOf("tab.apps") >= 0 && transitionActions.indexOf("tab.calculator") >= 0,
                       "transition dirty selector covers the first and last built-in tabs")
            Test.check(toolActions.indexOf("tool.colorSchemes") >= 0 && toolActions.indexOf("tool.dashboard") >= 0,
                       "tools dirty selector covers the first and last built-in tools")
        })

        // Port of test_cava_settings_placement.sh.
        Test.runCase("CAVA controls and dirty markers follow their subtabs", function() {
            Test.deepSame(SettingsPageRegistry.subtabsForPageId("cava"), ["Основные", "Полосы", "Анимация"],
                          "CAVA page exposes main, bars and animation subtabs")
            var source = cavaSource.text()
            var labels = ["Режим CAVA", "Скрывать полоски без звука", "Скрывать пустые полоски",
                          "Частота обновления CAVA (FPS)", "Количество полос CAVA", "Зазор между слотами CAVA", "Ширина полоски (% слота)"]
            for (var i = 0; i < labels.length; ++i)
                Test.same(source.indexOf('label: "' + labels[i] + '"') >= 0, true, "CAVA control exists: " + labels[i])
            Test.check(source.indexOf('host.currentPageId === "cava" && host.currentPageSubTabIndex === 0') >= 0,
                       "main controls are scoped to first subtab")
            Test.check(source.indexOf('host.currentPageId === "cava" && host.currentPageSubTabIndex === 1') >= 0,
                       "bar controls are scoped to second subtab")
            Test.check(source.indexOf('changeKeys: ({ keys: ["cavaFramerate", "cavaHideWhenSilent", "cavaHideZeroBars", "cavaMode"] })') >= 0,
                       "main frame dirty keys match controls")
            Test.check(source.indexOf('changeKeys: ({ keys: ["cavaBars", "cavaBarWidthRatio", "cavaRowSpacing"] })') >= 0,
                       "bars frame dirty keys match controls")
            var config = configSource.text()
            Test.check(config.indexOf("property string cavaMode:") >= 0 && config.indexOf("property int cavaBars:") >= 0,
                       "CAVA persisted properties exist in Config")
            var cavaMainScope = SettingsSubTabScopes.changeSpec("cava", 0)
            var cavaBarsScope = SettingsSubTabScopes.changeSpec("cava", 1)
            Test.deepSame(cavaMainScope.keys, ["cavaMode", "cavaFramerate", "cavaHideWhenSilent", "cavaHideZeroBars"],
                          "CAVA main selector owns its four controls")
            Test.deepSame(cavaBarsScope.keys, ["cavaBars", "cavaRowSpacing", "cavaBarWidthRatio"],
                          "CAVA bars selector owns its three controls")
        })

        Test.finish("settings-reorder-navigation-helpers", 3)
    }
}
