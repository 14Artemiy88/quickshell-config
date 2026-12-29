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
    FileView { id: modulesSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: barSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsBarSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: barRendererSource; path: Qt.resolvedUrl("../../../components/Bar.qml"); blockLoading: true; printErrors: false }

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
            var forwardDrop = DragReorder.rowDropDestination(0, 1, 2)
            var backwardDrop = DragReorder.rowDropDestination(1, 0, 2)
            Test.same(forwardDrop, 1, "dropping the first compact row on the second row moves to its index")
            Test.same(backwardDrop, 0, "dropping the second compact row on the first row moves to its index")
            Test.deepSame(DragReorder.move(["upload", "download"], 0, forwardDrop), ["download", "upload"], "forward row drop swaps the saved order")
            Test.deepSame(DragReorder.move(["upload", "download"], 1, backwardDrop), ["download", "upload"], "backward row drop swaps the saved order")
            Test.same(DragReorder.rowDropDestination(1, 1, 2), -1, "dropping onto the source row remains a no-op")
            var compactRows = [
                { x: 8, y: 0, width: 260, height: 30 },
                { x: 8, y: 34, width: 260, height: 30 }
            ]
            Test.same(DragReorder.nearestRowDropDestination(0, compactRows, 250, 33, 120), 1,
                      "a forward drag released in the row gap selects the row crossed toward")
            Test.same(DragReorder.nearestRowDropDestination(1, compactRows, 250, 31, 120), 0,
                      "a backward drag released in the row gap selects the row crossed toward")
            Test.same(DragReorder.nearestRowDropDestination(0, compactRows, 400, 50, 20), -1,
                      "compact row drop ignores pointers outside the horizontal target band")
            Test.same(DragReorder.nearestRowDropDestination(0, compactRows, 250, 20, 120), -1,
                      "pointer closer to the source center remains a no-op")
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

        Test.runCase("Modules Bottom order is isolated in its own searchable subtab", function() {
            Test.deepSame(SettingsPageRegistry.subtabsForPageId("modules"), ["Основные", "Порядок"],
                          "Modules page exposes exactly two subtabs")
            var orderScope = SettingsSubTabScopes.changeSpec("modules", 1)
            Test.deepSame(orderScope.keys, ["moduleBottomOrder"],
                          "Order subtab dirty state tracks only the saved Bottom order")
            Test.same(SettingsSubTabScopes.changeSpec("modules", 0), null,
                      "General module controls do not inherit the Order subtab dirty scope")
            var source = modulesSource.text()
            Test.check(source.indexOf('host.currentPageSubTabIndex === 0') >= 0,
                       "normal module controls are hidden outside General subtab")
            Test.check(source.indexOf('host.currentPageSubTabIndex === 1') >= 0,
                       "Bottom order group is hidden outside Order subtab")
            Test.check(source.indexOf('settingsSearchSubTabIndex: 1') >= 0,
                       "order editor is explicitly routed to the Order subtab from search")
            Test.check(source.indexOf('host.currentPageSubTabs') >= 0,
                       "Modules page renders the shared SettingsSubTab model")
        })

        // Port of test_cava_settings_placement.sh.
        Test.runCase("CAVA controls and dirty markers follow their subtabs", function() {
            Test.deepSame(SettingsPageRegistry.subtabsForPageId("cava"), ["Основные", "Полосы", "Анимация"],
                          "CAVA page exposes main, bars and animation subtabs")
            var source = cavaSource.text()
            var labels = ["Режим CAVA", "Скрывать полоски без звука", "Скрывать пустые полоски",
                          "Частота обновления CAVA (FPS)", "Количество полос CAVA", "Зазор между слотами CAVA", "Ширина полоски (% слота)",
                          "Цвет полос", "Цвет обводки", "Толщина обводки"]
            for (var i = 0; i < labels.length; ++i)
                Test.same(source.indexOf('label: "' + labels[i] + '"') >= 0, true, "CAVA control exists: " + labels[i])
            Test.check(source.indexOf('host.currentPageId === "cava" && host.currentPageSubTabIndex === 0') >= 0,
                       "main controls are scoped to first subtab")
            Test.check(source.indexOf('host.currentPageId === "cava" && host.currentPageSubTabIndex === 1') >= 0,
                       "CAVA bar controls are scoped to second subtab")
            Test.check(source.indexOf('changeKeys: ({ keys: ["cavaFramerate", "cavaHideWhenSilent", "cavaHideZeroBars", "cavaMode"] })') >= 0,
                       "main frame dirty keys match controls")
            Test.check(source.indexOf('changeKeys: ({ keys: ["cavaBars", "cavaBarWidthRatio", "cavaRowSpacing", "cavaBarColor", "cavaBarOutlineColor", "cavaBarOutlineWidth"] })') >= 0,
                       "bars frame dirty keys match controls")
            var config = configSource.text()
            Test.check(config.indexOf("property string cavaMode: SettingsDefaults.value(\"cavaMode\")") >= 0
                       && config.indexOf("property int cavaBars: SettingsDefaults.value(\"cavaBars\")") >= 0
                       && config.indexOf("property string cavaBarColor: SettingsDefaults.value(\"cavaBarColor\")") >= 0
                       && config.indexOf("property string cavaBarOutlineColor: SettingsDefaults.value(\"cavaBarOutlineColor\")") >= 0
                       && config.indexOf("property int cavaBarOutlineWidth: SettingsDefaults.value(\"cavaBarOutlineWidth\")") >= 0,
                       "CAVA geometry, fill and outline properties exist in Config")
            var cavaMainScope = SettingsSubTabScopes.changeSpec("cava", 0)
            var cavaBarsScope = SettingsSubTabScopes.changeSpec("cava", 1)
            Test.deepSame(cavaMainScope.keys, ["cavaMouseLeftAction", "cavaMouseMiddleAction", "cavaMouseRightAction", "cavaMode", "cavaFramerate", "cavaHideWhenSilent", "cavaHideZeroBars"],
                          "CAVA main selector owns its mode, display and mouse controls")
            Test.deepSame(cavaBarsScope.keys, ["cavaBars", "cavaRowSpacing", "cavaBarWidthRatio", "cavaBarColor", "cavaBarOutlineColor", "cavaBarOutlineWidth"],
                          "CAVA bars selector owns geometry and appearance controls")
        })


        Test.runCase("Bar settings are separated into navigation pages and Gmail count supports outline", function() {
            Test.same(SettingsPageRegistry.subtabsForPageId("bar").length, 0,
                      "Bar General has no horizontal subtabs")
            var general = SettingsSubTabScopes.changeSpec("bar", 0)
            var applications = SettingsSubTabScopes.changeSpec("barApplications", 0)
            var keyboard = SettingsSubTabScopes.changeSpec("barKeyboard", 0)
            var updates = SettingsSubTabScopes.changeSpec("barUpdates", 0)
            var gmail = SettingsSubTabScopes.changeSpec("barGmail", 0)
            var tray = SettingsSubTabScopes.changeSpec("barTray", 0)
            var widgets = SettingsSubTabScopes.changeSpec("barWidgets", 0)
            Test.deepSame(general.nested.barSettings, ["orientation", "widgetOrder"],
                          "General page owns orientation and widget order")
            Test.check(applications.nested.barSettings.indexOf("showApplications") >= 0
                       && applications.nested.barSettings.indexOf("currentDesktopOnly") >= 0,
                       "Applications page owns its visibility and task list settings")
            Test.check(keyboard.nested.barSettings.indexOf("showKeyboardLayout") >= 0,
                       "Keyboard page owns its visibility toggle")
            Test.check(updates.nested.barSettings.indexOf("showUpdates") >= 0,
                       "Updates page owns its visibility toggle")
            Test.check(gmail.nested.barSettings.indexOf("showGmail") >= 0
                       && gmail.nested.textStyleOutlineSettings.indexOf("gmailCountFont") >= 0,
                       "Gmail page owns its visibility and count outline settings")
            Test.check(tray.nested.barSettings.indexOf("showSystemTray") >= 0,
                       "System Tray page owns its visibility and menu settings")
            Test.check(widgets.nested.barSettings.indexOf("customWidgets") >= 0,
                       "Custom Widgets page owns its definitions")
            var settingsQml = barSource.text()
            var renderQml = barRendererSource.text()
            Test.check(settingsQml.indexOf('showOutlineSettings: true') >= 0,
                       "Gmail unread-count editor exposes the outline controls")
            Test.check(renderQml.indexOf('styleId: "gmailCountFont"') >= 0,
                       "Gmail unread-count renderer consumes the configured outline role")
        })

        Test.finish("settings-reorder-navigation-helpers", 5)
    }
}
