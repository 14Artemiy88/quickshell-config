import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/hotkeys/HotkeyRegistry.js" as HotkeyRegistry
import "../../../js/settings/SettingsPageRegistry.js" as SettingsPageRegistry
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: managerSource; path: Qt.resolvedUrl("../../../components/hotkeys/HotkeyManager.qml"); blockLoading: true; printErrors: false }
    FileView { id: dashboardSource; path: Qt.resolvedUrl("../../../components/Dashboard.qml"); blockLoading: true; printErrors: false }
    FileView { id: shellSource; path: Qt.resolvedUrl("../../../shell.qml"); blockLoading: true; printErrors: false }
    FileView { id: hotkeySettingsSource; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsHotkeysSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigationSource; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("Dashboard history and card-edit actions keep stable context and opt-in defaults", function() {
            var ids = ["dashboard.openNotificationHistory", "dashboard.toggleCardEditMode"]
            for (var i = 0; i < ids.length; ++i) {
                var action = HotkeyRegistry.actionById(ids[i])
                Test.check(!!action, ids[i] + " is registered")
                Test.same(action.context, "dashboard", ids[i] + " is limited to Dashboard context")
                Test.same(action.defaultSequence, "", ids[i] + " has no unsolicited default binding")
                Test.same(HotkeyRegistry.sequenceFor({}, ids[i]), "", ids[i] + " is unbound by default")
            }
            Test.same(HotkeyRegistry.setBinding({}, ids[0], "Meta+H").ok, true, "history shortcut accepts a valid chord")
            Test.same(HotkeyRegistry.setBinding({}, ids[1], "Meta+E").ok, true, "card edit accepts a valid chord")
            Test.same(HotkeyRegistry.setBinding({ "dashboard.openNotificationHistory": "Meta+H" }, ids[1], "Meta+H").ok, false,
                      "overlapping Dashboard actions cannot share a shortcut")
        })

        Test.runCase("Dashboard action scope remains separate from Settings and shell-only defaults", function() {
            Test.same(HotkeyRegistry.contextFor("dashboard.openNotificationHistory"), "dashboard", "history action uses Dashboard context")
            Test.same(HotkeyRegistry.contextFor("dashboard.backOrClose"), "dashboard", "back/close action uses Dashboard context")
            Test.same(HotkeyRegistry.sequenceFor({}, "dashboard.backOrClose"), "Esc", "Escape is the default Dashboard back/close binding")
            Test.same(HotkeyRegistry.contextFor("settings.close"), "settings", "Settings close uses Settings context")
            Test.same(HotkeyRegistry.contextsOverlap("dashboard", "settings"), false, "Dashboard and Settings may reuse context-specific bindings")
            Test.same(HotkeyRegistry.contextsOverlap("dashboard", "shell"), false,
                      "Dashboard and shell bindings are mutually exclusive while Dashboard is open")
            Test.same(HotkeyRegistry.conflictFor({}, "dashboard.backOrClose", "Esc"), null, "Dashboard Escape may coexist with Settings close")
            Test.same(HotkeyRegistry.conflictFor({}, "dashboard.toggleCardEditMode", "Esc").id, "dashboard.backOrClose",
                      "Dashboard Escape conflicts with another action in the same context")
        })

        Test.runCase("Dashboard shortcuts remain visible in the canonical hotkey Settings page", function() {
            var hotkeysPage = SettingsPageRegistry.pageMetadataForId("hotkeys")
            Test.check(!!hotkeysPage, "Hotkeys page metadata is registered")
            Test.same(hotkeysPage.groupId, "general", "Hotkeys page remains in General folder")
            Test.same(SettingsPageRegistry.saveScopeForPageId("hotkeys", 0), "hotkeys", "Hotkeys page retains its save scope")
            var managerText = managerSource.text()
            Test.check(managerText.indexOf("dashboard.openNotificationHistory") >= 0,
                       "HotkeyManager knows the notification-history action")
            Test.check(managerText.indexOf("dashboard.toggleCardEditMode") >= 0,
                       "HotkeyManager knows the card-edit action")
            var settingsContextStart = managerText.indexOf("function inSettingsContext()")
            var dashboardContextStart = managerText.indexOf("function inDashboardContext()")
            var launcherContextStart = managerText.indexOf("function inLauncherContext()")
            var settingsContext = managerText.slice(settingsContextStart, dashboardContextStart)
            var dashboardContext = managerText.slice(dashboardContextStart, launcherContextStart)
            Test.check(settingsContext.indexOf("!shellHost.dashboardVisible") >= 0,
                       "Settings shortcuts yield while Dashboard is the active overlay")
            Test.check(dashboardContext.indexOf("shellHost.settingsVisible") < 0,
                       "Dashboard shortcuts remain active while Settings is retained underneath")
            Test.check(dashboardContext.indexOf("dashboardHost.open") >= 0,
                       "Dashboard shortcut ownership still requires the Dashboard to be open")
            var backRouteStart = managerText.indexOf('case "dashboard.backOrClose":')
            var backRouteEnd = managerText.indexOf('case "dashboard.toggleCardEditMode":', backRouteStart)
            var backRoute = managerText.slice(backRouteStart, backRouteEnd)
            Test.check(backRoute.indexOf("dashboardHost.historyViewActive") >= 0
                       && backRoute.indexOf("dashboardHost.historyViewActive = false") >= 0,
                       "Escape returns from notification history to Dashboard")
            Test.check(backRoute.indexOf("shellHost.dashboardVisible = false") >= 0,
                       "Escape closes Dashboard after leaving notification history")
            var dashboardQml = dashboardSource.text()
            Test.check(dashboardQml.indexOf('context: Qt.WindowShortcut') >= 0
                       && dashboardQml.indexOf('sequence: root.backOrCloseSequence') >= 0,
                       "Escape shortcut belongs to the Dashboard window so focused child controls cannot starve it")
            Test.check(dashboardQml.indexOf('onActivated: root.backOrCloseRequested()') >= 0,
                       "Dashboard window forwards Escape to the central back/close route")
            Test.check(shellSource.text().indexOf('backOrCloseShortcutEnabled: hotkeyManager.inDashboardContext()') >= 0,
                       "Dashboard window shortcut respects the registered Dashboard context")
            Test.check(shellSource.text().indexOf('onBackOrCloseRequested: hotkeyManager.activate("dashboard.backOrClose")') >= 0,
                       "Dashboard Escape still uses the central hotkey dispatcher")
            Test.check(hotkeySettingsSource.text().indexOf("dashboard.openNotificationHistory") >= 0,
                       "Settings expose the history shortcut")
            Test.check(hotkeySettingsSource.text().indexOf("dashboard.toggleCardEditMode") >= 0,
                       "Settings expose the card-edit shortcut")
            var dashboardPage = SettingsPageRegistry.pageMetadataForId("dashboard")
            var dashboardTabs = SettingsPageRegistry.tabDefinitions().filter(function(page) { return page.id === "dashboard" })
            var dashboardRoutes = SettingsPageRegistry.otherPageDefinitions().filter(function(page) { return page.id === "dashboard" })
            Test.check(!!dashboardPage, "Dashboard retains its canonical Settings page")
            Test.same(dashboardTabs.length, 1, "Dashboard has exactly one canonical navigation page")
            Test.same(dashboardRoutes.length, 1, "Dashboard has exactly one shared Settings route")
            Test.same(dashboardPage.saveScope, "dashboard", "Dashboard retains its existing Settings save route")
            Test.check(navigationSource.text().indexOf('case "dashboard.openNotificationHistory"') < 0
                       && navigationSource.text().indexOf('case "dashboard.toggleCardEditMode"') < 0,
                       "Dashboard hotkey actions do not create duplicate Settings navigation routes")
        })

        Test.finish("dashboard-notification-history-hotkeys", 3)
    }
}
