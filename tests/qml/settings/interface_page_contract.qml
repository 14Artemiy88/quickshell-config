import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as Registry
import "../../../js/settings/SettingsDirtyState.js" as DirtyState
import "../../../js/settings/SettingsApplyCore.js" as ApplyCore
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: content; path: Qt.resolvedUrl("../../../components/settings/SettingsPageContent.qml"); blockLoading: true; printErrors: false }
    FileView { id: interfaceSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsInterfaceSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: generalSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsGeneralSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: windowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: config; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: defaults; path: Qt.resolvedUrl("../../../js/settings/SettingsDefaults.js"); blockLoading: true; printErrors: false }
    FileView { id: dirtyState; path: Qt.resolvedUrl("../../../js/settings/SettingsDirtyState.js"); blockLoading: true; printErrors: false }
    FileView { id: applyCore; path: Qt.resolvedUrl("../../../js/settings/SettingsApplyCore.js"); blockLoading: true; printErrors: false }
    FileView { id: persistence; path: Qt.resolvedUrl("../../../js/settings/SettingsPersistence.js"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("Interface is a first-class Appearance page with its legacy profile scope", function() {
            var page = Registry.pageMetadataForId("interface")
            var general = Registry.pageMetadataForId("general")
            var order = ApplyCore.fallbackNavigationOrder(null)
            Test.same(page.groupId, "appearance", "Interface belongs to the Appearance navigation folder")
            Test.same(page.defaultLabel, "Интерфейс", "Interface retains its localized default label")
            Test.same(page.saveScope, "general", "moving the page preserves the legacy General profile key scope")
            Test.deepSame(page.subTabs, [], "Interface remains a direct page instead of a General subtab")
            Test.same(general.saveScope, "", "General profile/storage page has no unrelated shared Save scope")
            Test.deepSame(general.subTabs.map(function(tab) { return tab.label }), ["Профили", "Хранилища"],
                          "General keeps its own Profiles and Storage subtabs")
            Test.deepSame(order.pagesByGroup.appearance, ["themes", "interface", "settingsWindow"],
                          "default Appearance order includes Interface between Themes and Settings Window")
            Test.deepSame(order.pagesByGroup.general, ["general", "hotkeys"],
                          "default General order remains limited to General and Hotkeys")
            Test.check(page.keywords.indexOf("масштаб шрифта") >= 0, "Interface remains searchable by font scale")
            Test.check(page.keywords.indexOf("масштаб интерфейса") >= 0, "Interface remains searchable by UI scale")
        })

        Test.runCase("moved controls have one searchable page owner and no duplicate General controls", function() {
            var pageContent = content.text()
            var moved = interfaceSection.text()
            var general = generalSection.text()
            var settingsWindow = windowSection.text()
            Test.check(pageContent.indexOf('objectName: "settings-search-page:interface"') >= 0,
                       "Interface owns a stable searchable page root")
            Test.check(pageContent.indexOf("SettingsInterfaceSection {") >= 0,
                       "page content mounts the dedicated Interface section")
            Test.check(moved.indexOf('host.currentPageId === "interface"') >= 0,
                       "moved controls are gated by the stable Interface page ID")
            var keys = ["font", "fontSize", "ledFont", "uiScale", "fontScale", "backgroundBlurRadius",
                        "frameBorderWidth", "frameRadius", "cornerRadiusScale"]
            for (var i = 0; i < keys.length; ++i)
                Test.check(moved.indexOf('targetProperty: "' + keys[i] + '"') >= 0
                           || moved.indexOf('changeKeys: ({ keys: ["' + keys[i] + '"') >= 0,
                           keys[i] + " remains editable from Interface")
            Test.check(general.indexOf("Шрифты интерфейса") < 0 && general.indexOf("Масштаб интерфейса модулей") < 0,
                       "General no longer duplicates moved Interface controls")
            Test.check(general.indexOf("currentPageSubTabIndex === 1") >= 0
                       && general.indexOf("storagePathEntries") >= 0,
                       "storage paths remain under General > Storage")
            Test.check(general.indexOf('currentPageId === "general" && host.currentPageSubTabIndex === 0') >= 0
                       && general.indexOf("settingsSearchSubTabIndex: 0") >= 0
                       && general.indexOf("id: profileCombo") >= 0,
                       "profile management remains under General > Profiles")
            Test.check(settingsWindow.indexOf("id: profileCombo") < 0
                       && settingsWindow.indexOf("id: profileActionFeedback") < 0,
                       "Settings Window no longer owns General profile controls")
            Test.check(widget.text().indexOf('currentPageResetAvailable: root.currentPageId !== "general"') >= 0,
                       "Interface keeps its own scoped page Reset action")
        })

        Test.runCase("Interface sidebar dirty state still resolves through the legacy General scope", function() {
            var calls = []
            var root = { host: { profileController: { hasActiveProfile: true } } }
            var settings = { hasResetChanges: function(scope) { calls.push(scope); return scope === "general" } }
            Test.same(DirtyState.settingsTabHasChanges(root, settings, "interface"), true,
                      "Interface dirty indicator reads the historical General profile scope")
            Test.deepSame(calls, ["general"], "the shared helper performs exactly one General-scope check")
            root.host.profileController.hasActiveProfile = false
            calls = []
            Test.same(DirtyState.settingsTabHasChanges(root, settings, "interface"), false,
                      "Interface dirty indicator stays hidden without an active profile")
            Test.same(calls.length, 0, "no reset-scope diff is requested without an active profile")
            Test.check(dirtyState.text().indexOf('interface: "general"') >= 0,
                       "the production helper retains the explicit Interface-to-General scope mapping")
            Test.check(navigation.text().indexOf('case "interface": settings.resetGeneralSettings(); break') >= 0,
                       "Interface Reset dispatches to the existing General settings reset implementation")
        })

        Test.runCase("configuration defaults and persistence keep Interface as the first-run fallback", function() {
            Test.check(config.text().indexOf('interface: "Интерфейс"') >= 0,
                       "Config exposes the localized Interface label")
            Test.check(defaults.text().indexOf('interface:"Интерфейс"') >= 0,
                       "profile defaults expose the same localized Interface label")
            Test.check(config.text().indexOf('property string settingsLastActivePageId: SettingsDefaults.value("settingsLastActivePageId")') >= 0,
                       "fresh installations open Interface by default")
            Test.same(ApplyCore.normalizeSettingsLastActivePageId("unknown-page"), "interface",
                      "unknown persisted page IDs fall back to Interface")
            Test.same(ApplyCore.normalizeSettingsLastActivePageId("weather"), "weather",
                      "valid persisted page IDs remain unchanged")
            Test.same(ApplyCore.normalizeSettingsLastActivePageId("bar"), "bar",
                      "Bar General remains a valid persisted active page")
            Test.check(ApplyCore.SETTINGS_TAB_IDS.indexOf("bar") >= 0,
                       "Bar is included in the fallback page-ID registry")
            Test.same(ApplyCore.DEFAULT_SETTINGS_TAB_LABELS.bar, "Bar",
                      "Bar keeps its label in the fallback settings metadata")
            Test.deepSame(order.pagesByGroup.bar,
                          ["bar", "barApplications", "barKeyboard", "barUpdates", "barGmail", "barTray", "barWidgets"],
                          "the defensive navigation fallback includes every Bar child page")
            Test.check(order.groupOrder.indexOf("bar") === order.groupOrder.indexOf("launcher") + 1,
                       "fallback navigation places Bar beside Launcher")
            var v2268Navigation = ApplyCore.fallbackNavigationOrder({
                groupOrder: ["general", "appearance", "modules", "dashboard", "launcher", "notifications"],
                pagesByGroup: { general: ["general", "hotkeys"], launcher: ["launcher"] }
            })
            Test.same(v2268Navigation.groupOrder.join(","),
                      "general,appearance,modules,dashboard,launcher,bar,notifications",
                      "fallback navigation migrates a v2268 custom order without losing its relative order")
            Test.check(applyCore.text().indexOf('return SETTINGS_TAB_IDS.indexOf(pageId) >= 0 ? pageId : "interface"') >= 0,
                       "production page normalizer uses the same Interface fallback")
            var payload = Persistence.payloadObject({ profileDefaults: {}, snapshotObject: function() { return ({}) },
                                                       activeProfile: "", profiles: {}, customThemes: {} }, ({}))
            Test.same(payload.settingsLastActivePageId, "interface",
                      "settings persistence uses Interface when no explicit last page is stored")
            Test.check(persistence.text().indexOf('settingsLastActivePageId: String(config.settingsLastActivePageId || "interface")') >= 0,
                       "the persisted root-level UI field uses the Interface fallback")
        })

        Test.finish("settings-interface-page-contract", 4)
    }
}
