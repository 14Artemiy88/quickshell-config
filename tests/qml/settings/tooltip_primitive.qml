import Quickshell
import Quickshell.Io
import QtQml
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: tooltip; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsToolTip.qml"); blockLoading: true; printErrors: false }
    FileView { id: searchHighlight; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsSearchHighlight.qml"); blockLoading: true; printErrors: false }
    FileView { id: searchInput; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsInputField.qml"); blockLoading: true; printErrors: false }
    FileView { id: searchTab; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsTabBase.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsGroup; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsGroup.qml"); blockLoading: true; printErrors: false }
    FileView { id: navFolder; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsNavigationFolder.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsButton; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsButton.qml"); blockLoading: true; printErrors: false }
    FileView { id: navigation; path: Qt.resolvedUrl("../../../components/settings/SettingsNavigation.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: dndSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsNotificationsDndSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: playerSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsPlayerSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: modulesSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsModulesSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("shared Settings tooltip uses the project palette and clean frame", function() {
            var source = tooltip.text()
            Test.includesText(source, "ToolTip {", "shared tooltip derives from Qt ToolTip")
            Test.includesText(source, "Config.settingsBackground", "tooltip uses Settings surface color")
            Test.includesText(source, "Config.settingsBorder", "tooltip uses Settings outline color")
            Test.check(source.indexOf("Config.accent") < 0, "tooltip has no accent stripe")
            Test.check(source.indexOf("accentColor") < 0, "tooltip exposes no accent marker property")
            Test.check(source.indexOf("anchors.left: parent.left") < 0, "tooltip has no left-edge accent strip")
            Test.same(Test.countLiteral(source, "background: Rectangle {"), 1, "tooltip retains one standard background surface")
            Test.includesText(source, "Config.settingsFontFamily", "tooltip uses Settings font")
            Test.includesText(source, "Text.WordWrap", "long help wraps within the shared width")
            Test.includesText(source, "maximumTextWidth", "tooltip width is bounded")
            Test.includesText(source, "focus: false", "tooltip cannot steal keyboard focus")
            Test.includesText(source, "Popup.NoAutoClose", "Escape and pointer routing remain with Settings")
        })

        Test.runCase("search match overlays and editable fields use the shared tooltip", function() {
            Test.includesText(searchHighlight.text(), "SettingsToolTip {", "search highlight uses styled tooltip")
            Test.includesText(searchInput.text(), "SettingsToolTip {", "search input uses styled tooltip")
            Test.includesText(searchInput.text(), "root.settingsSearchMatchHint", "search match explanation is preserved")
            Test.includesText(searchInput.text(), "root.pointerHovered", "tooltip remains hover-triggered")
        })

        Test.runCase("tabs, groups and navigation folders retain search-route explanations", function() {
            Test.includesText(searchTab.text(), "SettingsToolTip {", "tab uses shared tooltip")
            Test.includesText(settingsGroup.text(), "SettingsToolTip {", "group heading uses shared tooltip")
            Test.includesText(navFolder.text(), "SettingsToolTip {", "navigation folder uses shared tooltip")
            Test.includesText(navFolder.text(), "root.searchMatchHint", "folder match hint text remains intact")
        })

        Test.runCase("action controls and Settings navigation use the shared visual primitive", function() {
            Test.includesText(settingsButton.text(), "SettingsToolTip {", "SettingsButton uses shared tooltip")
            Test.includesText(navigation.text(), "SettingsToolTip {", "search status uses shared tooltip")
            Test.includesText(navigation.text(), "Shift+F3", "search keyboard hint remains intact")
        })

        Test.runCase("section-level explanatory tips use the same primitive", function() {
            var sections = [launcherSection.text(), dndSection.text(), playerSection.text(), modulesSection.text()]
            for (var i = 0; i < sections.length; ++i)
                Test.includesText(sections[i], "SettingsToolTip {", "Settings section uses shared tooltip style " + i)
            Test.includesText(launcherSection.text(), "Добавить в избранное", "Launcher action tooltip text remains intact")
            Test.includesText(dndSection.text(), "Нельзя однозначно определить отправителя", "DND warning tooltip remains intact")
            Test.includesText(playerSection.text(), "Показывать обложку этого плеера", "Player cover tooltip remains intact")
            Test.includesText(modulesSection.text(), "geometryTooltip(moduleRow.moduleName, index)", "geometry explanation remains intact")
        })

        Test.finish("settings-tooltip-primitive", 5)
    }
}
