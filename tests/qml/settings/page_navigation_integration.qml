import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as Registry
import "../../../js/settings/SettingsSubTabScopes.js" as SubTabScopes
import "../../../js/settings/SettingsDirtyState.js" as DirtyState
import "../../../js/settings/SettingsSearchRouting.js" as SearchRouting
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: pageContent; path: Qt.resolvedUrl("../../../components/settings/SettingsPageContent.qml"); blockLoading: true; printErrors: false }
    FileView { id: generalSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsGeneralSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: windowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: notificationsSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: dndSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsDndSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: searchController; path: Qt.resolvedUrl("../../../components/settings/SettingsSearchController.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigationController; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: heading; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsPageHeading.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsButton; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsButton.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsTextField; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsTextField.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("canonical metadata retains General and Notifications route ownership", function() {
            var general = Registry.pageMetadataForId("general")
            var dnd = Registry.pageMetadataForId("notificationsDnd")
            var notifications = Registry.pageMetadataForId("notifications")
            Test.deepSame(general.subTabs.map(function(tab) { return tab.label }), ["Профили", "Хранилища"],
                          "General retains its two stable profile/storage subtabs")
            Test.same(general.saveScope, "", "General has no unrelated shared page Save scope")
            Test.same(Registry.saveScopeForPageId("general", 0), "", "General subtab zero has no shared profile scope")
            Test.same(Registry.saveScopeForPageId("notificationsDnd", 0), "notifications",
                      "DND Applications shares the Notifications profile scope")
            Test.same(Registry.saveScopeForPageId("notificationsDnd", 1), "notifications",
                      "DND History shares the Notifications profile scope")
            Test.deepSame(dnd.subTabs.map(function(tab) { return tab.label }), ["Приложения", "История"],
                          "DND keeps Applications and History subtabs")
            Test.same(notifications.subTabs.length, 4, "Notifications keeps four visible subtabs")
        })

        Test.runCase("extracted pages preserve route roots, ownership and search identities", function() {
            var page = pageContent.text()
            var general = generalSection.text()
            var window = windowSection.text()
            var notifications = notificationsSection.text()
            var dnd = dndSection.text()
            Test.check(page.indexOf('objectName: "settings-search-page:general"') >= 0
                       && page.indexOf("SettingsGeneralSection {") >= 0,
                       "General remains a mounted searchable page")
            Test.check(page.indexOf('objectName: "settings-search-page:notificationsDnd"') >= 0
                       && page.indexOf('pageId: "notificationsDnd"') >= 0,
                       "DND/history has its own stable searchable page root")
            Test.check(general.indexOf('visible: host && host.currentPageId === "general"') >= 0,
                       "General content is gated by its canonical route")
            Test.check(general.indexOf("settingsSearchSubTabIndex: 0") >= 0
                       && general.indexOf("settingsSearchSubTabIndex: 1") >= 0,
                       "profile and storage controls keep distinct search subtab routes")
            Test.check(general.indexOf("function syncProfileComboToActiveProfile()") >= 0
                       && general.indexOf("host.profileController.loadProfile(profileCombo.currentText)") >= 0
                       && general.indexOf("settings.resetAllSettings()") < 0,
                       "General owns profile lifecycle without a duplicate global reset action")
            Test.check(heading.text().indexOf('root.host.requestTotalResetConfirmation()') >= 0
                       && widget.text().indexOf('function performTotalReset()') >= 0,
                       "Total Reset is exposed from the shared page heading and confirmed by SettingsWidget")
            Test.check(window.indexOf("profileController") < 0 && window.indexOf("pendingDeleteProfileName") < 0,
                       "Settings Window no longer owns General profile state")
            Test.check(notifications.indexOf("SettingsNotificationsDndSection {") >= 0
                       && notifications.indexOf("pageId: root.pageId") >= 0
                       && notifications.indexOf("settings: root.settings") >= 0
                       && notifications.indexOf("host: root.host") >= 0,
                       "Notifications parent forwards route, settings and host contracts")
            Test.check(dnd.indexOf("visible: host && host.currentPageId === root.pageId") >= 0,
                       "DND/history content is gated by the stable page ID")
            Test.check(dnd.indexOf("notifications-dnd-sender-search") >= 0
                       && dnd.indexOf("notifications-history-limit") >= 0
                       && dnd.indexOf("notifications-history-retention") >= 0,
                       "DND and History controls keep explicit searchable identities")
        })

        Test.runCase("subtab selectors and sidebar dirty-state execute the production helpers", function() {
            var appSpec = SubTabScopes.changeSpec("notificationsDnd", 0)
            var historySpec = SubTabScopes.changeSpec("notificationsDnd", 1)
            Test.deepSame(appSpec.keys, ["notificationsDndAllowedApps", "notificationsDndBlockedApps", "notificationsHistoryIgnoredApps"],
                          "DND Applications selector covers only application rules")
            Test.deepSame(historySpec.keys, ["notificationsHistoryLimit", "notificationsHistoryRetentionDays"],
                          "DND History selector covers retention preferences")
            Test.same(SubTabScopes.changeSpec("notificationsDnd", 2), null,
                      "DND has no selector beyond its registered subtabs")
            Test.same(SubTabScopes.changeSpec("general", 0), null,
                      "General profile/storage subtabs do not claim unrelated dirty scopes")
            Test.check(navigationController.text().indexOf("return SettingsSubTabScopes.changeSpec(pageId, sub)") >= 0,
                       "navigation controller delegates to the same selector module")
            Test.check(navigationController.text().indexOf("return SettingsDirtyState.settingsTabHasChanges(root, settings, id)") >= 0,
                       "sidebar dirty-state delegates to the shared production helper")
            var calls = []
            var dirtyRoot = {
                host: { profileController: { hasActiveProfile: true } },
                launcherPageHasChanges: function(pageId) { return "launcher:" + pageId },
                settingsSubTabChangeSpec: function(pageId, index) { return SubTabScopes.changeSpec(pageId, index) }
            }
            var settings = { hasResetChanges: function(scope, spec) { calls.push([scope, spec]); return scope === "keys" && spec.keys[0] === "notificationsHistoryLimit" } }
            Test.same(DirtyState.settingsTabHasChanges(dirtyRoot, settings, "notificationsDnd"), true,
                      "DND page reports changes in its History subtab")
            Test.same(calls.length, 2, "DND evaluates Applications before History")
            Test.same(calls[0][0], "keys", "DND uses the narrow key selector path")
            Test.deepSame(calls[1][1], historySpec, "second dirty check uses the exact History selector")
            Test.same(DirtyState.settingsTabHasChanges(dirtyRoot, settings, "launcherActions"), "launcher:launcherActions",
                      "Launcher sidebar dirty state remains delegated to its local page selector")
            dirtyRoot.host.profileController.hasActiveProfile = false
            calls = []
            Test.same(DirtyState.settingsTabHasChanges(dirtyRoot, settings, "notificationsDnd"), false,
                      "sidebar dirty indicators remain hidden without an active profile")
            Test.same(calls.length, 0, "no sparse override diff is requested without an active profile")
        })

        Test.runCase("search page roots and subtab inheritance use the QML-importable route helper", function() {
            var pageRoot = { objectName: "settings-search-page:notificationsDnd" }
            var inherited = SearchRouting.pageInfo({ objectName: "" }, "notifications", null)
            var resolved = SearchRouting.pageInfo(pageRoot, "notifications", null)
            Test.same(inherited.id, "notifications", "ordinary descendants inherit their page ID")
            Test.same(resolved.id, "notificationsDnd", "a stable page root replaces the inherited ID")
            Test.same(resolved.root, pageRoot, "the resolved route keeps the matching page-root object")
            var nestedApplication = { settingsSearchSubTabIndex: 0, parent: pageRoot }
            var nestedHistory = { settingsSearchSubTabIndex: 1, parent: pageRoot }
            Test.same(SearchRouting.subTabIndex(nestedApplication, pageRoot), 0,
                      "nested application controls inherit their explicit subtab index")
            Test.same(SearchRouting.subTabIndex(nestedHistory, pageRoot), 1,
                      "nested history controls inherit their explicit subtab index")
            Test.same(SearchRouting.subTabIndex({ parent: pageRoot }, pageRoot), -1,
                      "controls without a local route remain unassigned")
            Test.check(typeof SearchRouting.pageInfo === "function" && typeof SearchRouting.subTabIndex === "function",
                       "the shared production route helper is directly QML-importable")
            Test.check(searchController.text().indexOf("SettingsSearchRouting.pageInfo(item, inheritedPageId, inheritedPageRoot)") >= 0
                       && searchController.text().indexOf("SettingsSearchRouting.subTabIndex(item, pageRoot)") >= 0,
                       "the controller's public wrappers delegate to that helper")
        })

        Test.runCase("page Reset and shared controls remain explicit and keyboard accessible", function() {
            var nav = navigationController.text()
            var resetStart = nav.indexOf("    function resetCurrentSettingsPage() {")
            var resetEnd = nav.indexOf("\n    function setSettingsTabLabel", resetStart)
            Test.check(resetStart >= 0 && resetEnd > resetStart,
                       "the canonical page Reset dispatcher remains present")
            var compactNav = nav.replace(/\s+/g, " ")
            Test.check(compactNav.indexOf('case "notificationsDnd": case "notifications": settings.resetNotificationsSettings(); break') >= 0,
                       "DND reset still targets the shared Notifications profile state")
            Test.check(widget.text().indexOf('root.currentPageId !== "general"') >= 0,
                       "General keeps explicit profile controls rather than a page-level Reset")
            Test.check(heading.text().indexOf('root.host.requestTotalResetConfirmation()') >= 0
                       && widget.text().indexOf('function performTotalReset()') >= 0
                       && generalSection.text().indexOf('settings.resetAllSettings()') < 0,
                       "Total Reset is a confirmed global action shared by every page heading")
            for (var pairIndex = 0; pairIndex < 2; ++pairIndex) {
                var source = pairIndex === 0 ? settingsButton.text() : settingsTextField.text()
                if (pairIndex === 0) {
                    Test.check(source.indexOf("activeFocusOnTab: root.enabled") >= 0
                               && source.indexOf("Accessible.role: Accessible.Button") >= 0
                               && source.indexOf("Qt.Key_Return") >= 0 && source.indexOf("Qt.Key_Space") >= 0,
                               "shared Settings buttons retain keyboard and accessibility behavior")
                } else {
                    Test.check(source.indexOf("accessibleLabel: root.settingsSearchLabel") >= 0,
                               "shared searchable text fields expose their accessible label")
                }
            }
            Test.check(generalSection.text().indexOf("activeFocusOnTab: true") >= 0,
                       "profile-name input remains keyboard focusable")
        })

        Test.finish("settings-page-navigation-integration", 5)
    }
}
