import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsPageRegistry.js" as Registry
import "../../../js/settings/SettingsPersistence.js" as Persistence
import "../../../js/settings/SettingsMetadata.js" as Metadata
import "../../../js/settings/SettingsThemeManager.js" as ThemeManager
import "../../../js/settings/SettingsSubTabScopes.js" as SubTabScopes
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: navigationController; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigationController.qml"); blockLoading: true; printErrors: false }
    FileView { id: searchController; path: Qt.resolvedUrl("../../../components/settings/SettingsSearchController.qml"); blockLoading: true; printErrors: false }
    FileView { id: widget; path: Qt.resolvedUrl("../../../components/settings/SettingsWidget.qml"); blockLoading: true; printErrors: false }
    FileView { id: subtabScopes; path: Qt.resolvedUrl("../../../js/settings/SettingsSubTabScopes.js"); blockLoading: true; printErrors: false }
    FileView { id: resets; path: Qt.resolvedUrl("../../../js/settings/SettingsResets.js"); blockLoading: true; printErrors: false }
    FileView { id: themeManager; path: Qt.resolvedUrl("../../../js/settings/SettingsThemeManager.js"); blockLoading: true; printErrors: false }
    FileView { id: dependentTests; path: Qt.resolvedUrl("../../../tests/settings/test_settings_dependent_controls_consistency.sh"); blockLoading: true; printErrors: false }
    FileView { id: inputField; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsInputField.qml"); blockLoading: true; printErrors: false }
    FileView { id: comboBox; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsComboBox.qml"); blockLoading: true; printErrors: false }
    FileView { id: checkBox; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsCheckBox.qml"); blockLoading: true; printErrors: false }
    FileView { id: pageHost; path: Qt.resolvedUrl("../../../components/settings/SettingsPageHost.qml"); blockLoading: true; printErrors: false }
    FileView { id: pageHeading; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsPageHeading.qml"); blockLoading: true; printErrors: false }
    FileView { id: saveButton; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsSaveButton.qml"); blockLoading: true; printErrors: false }
    FileView { id: resetButton; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsResetButton.qml"); blockLoading: true; printErrors: false }
    FileView { id: modulesSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: colorsSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsColorsSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: windowSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsWindowSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: tabBase; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsTabBase.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigationFolder; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsNavigationFolder.qml"); blockLoading: true; printErrors: false }
    FileView { id: releaseGate; path: Qt.resolvedUrl("../../../CHECK.sh"); blockLoading: true; printErrors: false }

    function registeredTestCount(source, basename) {
        var lines = String(source).split("\n")
        var count = 0
        var prefix = 'run_test "$ROOT/tests/'
        var suffix = basename + '"'
        for (var i = 0; i < lines.length; ++i) {
            var line = lines[i]
            if (line.indexOf(prefix) === 0 && line.slice(-suffix.length) === suffix)
                count++
        }
        return count
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("canonical page catalog drives navigation and search metadata", function() {
            var pages = Registry.pageMetadataCatalog()
            var groups = Registry.navigationGroupDefinitions()
            var rows = Registry.navigationItemsForOrder(pages.map(function(page) { return page.id }), ({}))
            Test.same(pages.length, 27, "the page catalog retains 27 stable pages")
            Test.same(groups.length, 6, "six navigation groups remain canonical")
            Test.same(rows.length, pages.length, "navigation emits one row per stable page")
            var seen = ({})
            for (var i = 0; i < rows.length; ++i) {
                Test.check(!seen[rows[i].id], rows[i].id + " appears only once in navigation")
                seen[rows[i].id] = true
                Test.check(groups.some(function(group) { return group.id === rows[i].groupId }),
                           rows[i].id + " belongs to a registered navigation group")
            }
            var subTabCount = 0
            for (var p = 0; p < pages.length; ++p) {
                subTabCount += pages[p].subTabs.length
                Test.check(pages[p].keywords.length > 0, pages[p].id + " has page search keywords")
                for (var t = 0; t < pages[p].subTabs.length; ++t)
                    Test.check(Array.isArray(pages[p].subTabs[t].keywords), pages[p].id + " subtab " + t + " has keyword metadata")
            }
            Test.same(subTabCount, 72, "all 72 visible subtabs remain represented in metadata")
            Test.check(navigationController.text().indexOf("SettingsPageRegistry.navigationItemsForOrder(") >= 0,
                       "the navigation controller consumes canonical registry rows")
            Test.check(widget.text().indexOf("Config.settingsNavigationCollapsedGroups") >= 0,
                       "collapsed navigation groups are owned by UI configuration")
            Test.check(searchController.text().indexOf("SettingsPageRegistry.pageMetadataForId(activePageId)") >= 0,
                       "search resolves the same page metadata as navigation")
            Test.check(searchController.text().indexOf("subTabMetadata.keywords") >= 0,
                       "search includes canonical subtab aliases")
        })

        Test.runCase("navigation expansion and last-page selection persist outside profiles", function() {
            var collapsed = { appearance: true, modules: false, launcher: false, notifications: false }
            var config = { settingsNavigationCollapsedGroups: collapsed, settingsLastActivePageId: "weather" }
            var owner = {
                activeProfile: "", profiles: {}, customThemes: {}, profileDefaults: {}, config: config,
                snapshotObject: function() {
                    return { settingsNavigationCollapsedGroups: collapsed, settingsLastActivePageId: "weather",
                             modules: {}, colors: { accent: "#ffffff" } }
                }
            }
            var payload = Persistence.payloadObject(owner, config)
            Test.deepSame(payload.settingsNavigationCollapsedGroups, collapsed,
                          "collapsed group state remains at the settings root")
            Test.check(payload.profileOverrides.settingsNavigationCollapsedGroups === undefined,
                       "collapsed group state never becomes a profile override")
            Test.check(payload.managedKeys.indexOf("settingsNavigationCollapsedGroups") >= 0,
                       "collapsed group state remains a managed persisted key")
            Test.same(payload.settingsLastActivePageId, "weather", "last selected page persists at the root")
            Test.check(payload.profileOverrides.settingsLastActivePageId === undefined,
                       "last selected page is excluded from profile overrides")
        })

        Test.runCase("component palette colors remain independent during theme application", function() {
            var allColors = Metadata.colorNames
            var managed = Metadata.themeManagedColorNames
            var independent = Metadata.independentThemeColorNames
            Test.same(managed.length + independent.length, allColors.length,
                      "managed and independent theme colors partition the complete palette")
            var seen = ({})
            for (var i = 0; i < managed.length; ++i) {
                Test.check(!seen[managed[i]], managed[i] + " has one color owner")
                seen[managed[i]] = true
            }
            for (var j = 0; j < independent.length; ++j) {
                Test.check(!seen[independent[j]], independent[j] + " does not overlap managed palette colors")
                seen[independent[j]] = true
            }
            Test.same(Object.keys(seen).length, allColors.length, "every palette color has exactly one ownership class")
            var config = {
                accent: "#111111", text: "#222222", settingsBackground: "#333333",
                playerProgressTrack: "#444444", playerProgressFill: "#555555",
                topAppsCpuBarColor: "#666666", topAppsRamBarColor: "#777777",
                topAppsCpuBarTrackColor: "#888888", topAppsRamBarTrackColor: "#999999"
            }
            var originalIndependent = {
                settingsBackground: config.settingsBackground,
                playerProgressTrack: config.playerProgressTrack,
                playerProgressFill: config.playerProgressFill,
                topAppsCpuBarColor: config.topAppsCpuBarColor,
                topAppsRamBarColor: config.topAppsRamBarColor,
                topAppsCpuBarTrackColor: config.topAppsCpuBarTrackColor,
                topAppsRamBarTrackColor: config.topAppsRamBarTrackColor
            }
            var owner = {
                activeTheme: "Light", customThemes: {}, themeManagedColorNames: managed,
                independentThemeColorNames: independent, colorNames: allColors,
                themeDraft: ({}), themeDraftRevision: 0, themeStateRevision: 0,
                save: function() {}
            }
            var themes = {
                builtinThemeNames: ["Dark"],
                palette: function(name) {
                    return name === "Dark" ? { accent: "#eeeeee", text: "#dddddd" } : ({})
                }
            }
            Test.same(ThemeManager.applyTheme(owner, themes, config, "Dark"), true,
                      "built-in theme application succeeds")
            Test.same(config.accent, "#eeeeee", "managed palette color follows the selected theme")
            for (var colorName in originalIndependent)
                Test.same(config[colorName], originalIndependent[colorName],
                          colorName + " remains user-owned across theme changes")
            Test.same(owner.activeTheme, "Dark", "selected theme identity updates")
        })

        Test.runCase("Save and Reset actions stay connected to their exact scope owners", function() {
            var heading = pageHeading.text()
            var host = pageHost.text()
            var save = saveButton.text()
            var reset = resetButton.text()
            Test.check(save.indexOf('property string iconText: "\\uf0c7"') >= 0,
                       "shared Save button retains the compact save glyph")
            Test.check(save.indexOf("iconText: root.iconText") >= 0 && save.indexOf("SettingsButton {") >= 0,
                       "Save action delegates to the shared accessible button")
            Test.check(host.indexOf("SettingsPageHeading {") >= 0 && heading.indexOf("SettingsSaveButton {") >= 0
                       && heading.indexOf("SettingsResetButton {") >= 0,
                       "page host composes the shared page heading and its Save/Reset actions")
            Test.check(heading.indexOf("root.host.profileController.saveScope(root.resolvedSaveScope)") >= 0,
                       "Save uses the page's resolved profile scope")
            Test.check(host.indexOf("onResetRequested: if (root.host) root.host.resetCurrentSettingsPage()") >= 0,
                       "Reset requests flow back through the host page dispatcher")
            Test.check(heading.indexOf("root.host.profileController.canResetScope(root.resolvedSaveScope)") >= 0,
                       "Reset availability follows the resolved profile scope")
            Test.check(reset.indexOf("visible: enabled && actionAvailable") >= 0,
                       "Reset hides when its action is unavailable")
            Test.check(modulesSection.text().indexOf('host.profileController.saveScope(moduleRow.moduleName === "dashboard" ? "dashboardModule" : "module", moduleRow.moduleName)') >= 0,
                       "module rows save through module-specific scopes")
            Test.check(colorsSection.text().indexOf('host.profileController.saveScope("colors", modelData.colors)') >= 0,
                       "theme component palette saves through the color scope")
            var settingsWindow = windowSection.text()
            var spec = SubTabScopes.changeSpec("settingsWindow", 2)
            Test.check(settingsWindow.indexOf('hasResetChanges("keys", ({ keys: ["settingsNavigationOrder", "settingsTabLabels"] }))') >= 0,
                       "navigation-order editor owns one explicit Save/Reset scope")
            Test.deepSame(spec.keys, ["settingsNavigationOrder", "settingsTabLabels"],
                          "settingsWindow subtab selector matches its actual editor keys")
            var cpuSpec = SubTabScopes.changeSpec("cpuRam", 2)
            Test.deepSame(cpuSpec.nested.colors,
                          ["topAppsCpuBarColor", "topAppsCpuBarTrackColor", "topAppsRamBarColor", "topAppsRamBarTrackColor"],
                          "CPU/RAM selector includes all four nested Top Apps colors")
            for (var i = 0; i < cpuSpec.nested.colors.length; ++i)
                Test.check(resets.text().indexOf(cpuSpec.nested.colors[i]) >= 0,
                           cpuSpec.nested.colors[i] + " remains included in profile reset handling")
        })

        Test.runCase("dependent controls and compact navigation retain shared visual/search behavior", function() {
            var dependent = dependentTests.text()
            Test.check(dependent.indexOf("topAppsBarColorsMorph") >= 0, "Top Apps dependent color controls retain their morph contract")
            Test.check(dependent.indexOf("playerProgressOptionsMorph") >= 0, "player progress dependent controls retain their morph contract")
            Test.check(dependent.indexOf("volumeStreamTrackOffsetMorph") >= 0, "volume stream dependent controls retain their morph contract")
            var primitives = [inputField.text(), comboBox.text(), checkBox.text()]
            for (var i = 0; i < primitives.length; ++i)
                Test.check(primitives[i].indexOf("opacity: root.enabled ? 1 : 0.55") >= 0,
                           "shared disabled presentation remains on primitive " + i)
            Test.check(tabBase.text().indexOf("Config.settingsUiSize(Config.settingsSearchMatchCountFontSize)") >= 0,
                       "match counters use shared UI scaling")
            Test.check(tabBase.text().indexOf("ToolTip.text: root.settingsSearchMatched && root.settingsSearchMatchHint.length > 0") >= 0,
                       "matched tabs expose the explanatory tooltip")
            Test.check(navigationFolder.text().indexOf("root.compactNavigation") >= 0
                       && navigationFolder.text().indexOf("Math.max(7, Config.settingsSearchMatchCountFontSize - 1)") >= 0,
                       "compact navigation retains its constrained match-count sizing")
            Test.check(searchController.text().indexOf("SettingsSearch.explainMatch(entry, root.settingsSearchQuery)") >= 0,
                       "search result explanations use the shared matcher")
            var keyTests = [
                "test_settings_search_qml_suites.sh",
                "test_settings_dependent_controls_consistency.sh", "test_settings_save_button_primitive.sh",
                "test_settings_reset_button_primitive.sh",
                "test_settings_theme_editor_morph_batch.sh", "test_settings_ui_snapshot_preserves_unknown_fields.sh",
                "test_settings_focus_restore_page_transitions.sh"
            ]
            var checkText = releaseGate.text()
            for (var k = 0; k < keyTests.length; ++k)
                Test.same(registeredTestCount(checkText, keyTests[k]), 1,
                          keyTests[k] + " remains registered exactly once in CHECK")
            var retired = [
                "test_settings_navigation_collapsed_persistence.sh",
                "test_settings_last_active_page_persistence.sh",
                "test_settings_unified_page_metadata.sh",
                "test_profile_management_guardrails.sh",
                "test_theme_independent_colors_are_not_palette_state.sh"
            ]
            for (var r = 0; r < retired.length; ++r)
                Test.same(registeredTestCount(checkText, retired[r]), 0,
                          retired[r] + " remains outside the active Settings regression set")
        })

        Test.finish("settings-final-integration", 5)
    }
}
