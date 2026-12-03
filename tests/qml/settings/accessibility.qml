import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsAccessibility.js" as Accessibility
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: row; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsRow.qml"); blockLoading: true; printErrors: false }
    FileView { id: input; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsInputField.qml"); blockLoading: true; printErrors: false }
    FileView { id: fontField; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsFontField.qml"); blockLoading: true; printErrors: false }
    FileView { id: config; path: Qt.resolvedUrl("../../../Config.qml"); blockLoading: true; printErrors: false }
    FileView { id: interfaceSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsInterfaceSection.qml"); blockLoading: true; printErrors: false }
    FileView { id: launcherSection; path: Qt.resolvedUrl("../../../components/settings/sections/SettingsLauncherSection.qml"); blockLoading: true; printErrors: false }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("accessible control name prioritizes explicit label, then nearest row, then placeholder", function() {
            var root = { parent: null }
            var rowItem = { settingsSearchRowLabel: "Размер времени", parent: root }
            var field = { parent: rowItem }
            Test.same(Accessibility.ancestorRowLabel(field), "Размер времени", "nearest row label is resolved")
            Test.same(Accessibility.controlName(field, "Явная подпись", "Подсказка"), "Явная подпись", "explicit label has priority")
            Test.same(Accessibility.controlName(field, "", "Подсказка"), "Размер времени", "row label takes priority over placeholder")
            Test.same(Accessibility.controlName({ parent: null }, "", "Плейсхолдер"), "Плейсхолдер", "placeholder is fallback when no row exists")
            Test.same(Accessibility.controlName({ parent: null }, "", ""), "", "helper does not invent a generic name")
        })

        Test.runCase("nested labels walk ancestors and ignore empty row labels", function() {
            var outer = { settingsSearchRowLabel: "Внешний размер", parent: null }
            var empty = { settingsSearchRowLabel: "  ", parent: outer }
            var child = { parent: empty }
            Test.same(Accessibility.ancestorRowLabel(child), "Внешний размер", "empty nearer label is skipped")
            var detached = { parent: { parent: null } }
            Test.same(Accessibility.ancestorRowLabel(detached), "", "missing row label returns empty string")
            Test.same(Accessibility.ancestorRowLabel(null), "", "null control is safe")
        })

        Test.runCase("SettingsRow publishes the same visible label used by accessible controls", function() {
            Test.check(row.text().indexOf("property string label: \"\"") >= 0, "row retains its visible label property")
            Test.check(row.text().indexOf("readonly property string settingsSearchRowLabel: root.label") >= 0, "row publishes the label to nested controls")
            Test.check(input.text().indexOf("SettingsAccessibility.controlName(") >= 0, "input delegates its name resolution")
            Test.check(input.text().indexOf("Accessible.name: root.resolvedAccessibleName") >= 0, "resolved name reaches Qt accessibility")
            Test.check(fontField.text().indexOf("accessibleLabel: root.label || root.settingsSearchLabel") >= 0, "font control supplies an explicit label")
        })

        Test.runCase("system font fallback uses generic Sans Serif and preserves explicit choices", function() {
            var source = config.text()
            Test.check(source.indexOf("function resolveFontFamily(overrideFamily)") >= 0, "shared resolver exists")
            Test.check(source.indexOf('return family.length > 0 ? family : "Sans Serif"') >= 0, "empty override resolves to generic UI family")
            Test.check(source.indexOf("readonly property string settingsFontFamily: resolveFontFamily(settingsFont)") >= 0, "settings family passes through resolver")
            Test.check(source.indexOf('property string settingsFont: "JetBrainsMono Nerd Font"') >= 0, "explicit default selection remains intact")
            Test.check(source.indexOf('families()[0]') < 0 && source.indexOf('availableFamilies()[0]') < 0, "system does not choose arbitrary first installed face")
            Test.check(source.indexOf('"Arrows"') < 0, "resolver does not special-case one icon font")
        })

        Test.runCase("settings control labels retain useful visual and accessible source", function() {
            Test.check(row.text().indexOf("labelHeight: 30") >= 0, "row label box keeps vertical alignment")
            Test.check(row.text().indexOf("anchors.verticalCenter: parent.verticalCenter") >= 0, "row label remains vertically centered")
            Test.check(input.text().indexOf("Accessible.name") >= 0, "input has an accessible name")
            Test.check(interfaceSection.text().indexOf("SettingsRow {") >= 0, "Interface settings keep shared row primitives")
            Test.check(launcherSection.text().indexOf("accessibleLabel:") >= 0, "section controls may override accessible labels")
        })

        Test.finish("settings-accessibility", 5)
    }
}
