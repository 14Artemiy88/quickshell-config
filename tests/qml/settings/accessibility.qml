import Quickshell
import Quickshell.Io
import QtQml
import "../../../js/settings/SettingsAccessibility.js" as Accessibility
import "../lib/TestAssertions.js" as Test

ShellRoot {
    FileView { id: row; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsRow.qml"); blockLoading: true; printErrors: false }
    FileView { id: input; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsInputField.qml"); blockLoading: true; printErrors: false }
    FileView { id: fontField; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsFontField.qml"); blockLoading: true; printErrors: false }
    FileView { id: numberField; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsNumberField.qml"); blockLoading: true; printErrors: false }
    FileView { id: colorField; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsColorField.qml"); blockLoading: true; printErrors: false }
    FileView { id: textField; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsTextField.qml"); blockLoading: true; printErrors: false }
    FileView { id: comboBox; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsComboBox.qml"); blockLoading: true; printErrors: false }
    FileView { id: checkBox; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsCheckBox.qml"); blockLoading: true; printErrors: false }
    FileView { id: textStyle; path: Qt.resolvedUrl("../../../components/settings/groups/SettingsTextStyleEditor.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsButton; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsButton.qml"); blockLoading: true; printErrors: false }
    FileView { id: settingsTab; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsTabBase.qml"); blockLoading: true; printErrors: false }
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
            Test.check(source.indexOf('property string settingsFont: SettingsDefaults.value("settingsFont")') >= 0, "explicit default selection remains intact")
            Test.check(source.indexOf('families()[0]') < 0 && source.indexOf('availableFamilies()[0]') < 0, "system does not choose arbitrary first installed face")
            Test.check(source.indexOf('"Arrows"') < 0, "resolver does not special-case one icon font")
        })

        Test.runCase("settings control labels retain useful visual and accessible source", function() {
            Test.check(row.text().indexOf("labelHeight: 30") >= 0, "row label box keeps vertical alignment")
            Test.check(row.text().indexOf("y: Math.max(0, (root.height - root.labelHeight) / 2)") >= 0,
                       "row label remains vertically centered with clamped positioning")
            Test.check(input.text().indexOf("Accessible.name") >= 0, "input has an accessible name")
            Test.check(interfaceSection.text().indexOf("SettingsRow {") >= 0, "Interface settings keep shared row primitives")
            Test.check(launcherSection.text().indexOf("accessibleLabel:") >= 0, "section controls may override accessible labels")
        })

        Test.runCase("numeric, color and font controls inherit row names and remain tab-focusable", function() {
            var fields = [
                { name: "number", source: numberField.text() },
                { name: "color", source: colorField.text() },
                { name: "font", source: fontField.text() }
            ]
            for (var i = 0; i < fields.length; ++i) {
                var source = fields[i].source
                Test.includesText(source, "SettingsInputField {", fields[i].name + " control uses shared accessible input")
                Test.includesText(source, "accessibleLabel: root.label || root.settingsSearchLabel", fields[i].name + " control supplies explicit/search label")
                Test.includesText(source, "activeFocusOnTab: true", fields[i].name + " control participates in tab navigation")
            }
            Test.includesText(textField.text(), "accessibleLabel: root.settingsSearchLabel", "plain text field forwards its search label")
            Test.includesText(input.text(), "Accessible.name: root.resolvedAccessibleName", "shared TextField publishes its resolved accessible name")
        })

        Test.runCase("combo boxes and checkboxes expose accessible names", function() {
            var combo = comboBox.text()
            var check = checkBox.text()
            Test.includesText(combo, "Accessible.name: root.resolvedAccessibleName", "combo box publishes its resolved name")
            Test.includesText(combo, "SettingsAccessibility.controlName(", "combo box falls back to its nearest row label")
            Test.includesText(combo, "Accessible.name: comboDelegate.text", "combo popup options expose their visible text")
            Test.includesText(check, "Accessible.name: SettingsAccessibility.controlName(", "checkbox derives an accessible name")
            Test.includesText(check, "root.accessibleLabel || root.settingsSearchLabel || root.text", "checkbox label follows explicit, search and visible text priority")
        })

        Test.runCase("the five shared text-style columns each have a distinct accessible label", function() {
            var source = textStyle.text()
            var labels = [
                "settingsSearchLabel: root.fontFamilyLabel",
                "settingsSearchLabel: root.fontSizeLabel",
                "settingsSearchLabel: root.colorLabel",
                "settingsSearchLabel: root.offsetXLabel",
                "settingsSearchLabel: root.offsetYLabel"
            ]
            for (var i = 0; i < labels.length; ++i)
                Test.includesText(source, labels[i], "text style field exposes " + labels[i])
            Test.same(Test.countLiteral(source, "settingsSearchLabel:"), 8, "five base columns and three outline controls expose search labels")
            Test.includesText(source, "settingsSearchLabel: root.outlineEnabledLabel", "outline toggle exposes a search label")
            Test.includesText(source, "settingsSearchLabel: root.outlineColorLabel", "outline color exposes a search label")
            Test.includesText(source, "settingsSearchLabel: root.outlineWidthLabel", "outline width exposes a search label")
        })

        Test.runCase("Settings buttons and tabs expose keyboard and assistive-technology actions", function() {
            var button = settingsButton.text()
            var tab = settingsTab.text()
            Test.includesText(button, "activeFocusOnTab: root.enabled", "settings buttons enter tab order when enabled")
            Test.includesText(button, "Accessible.role: Accessible.Button", "settings button exposes button role")
            Test.includesText(button, "Accessible.onPressAction: root.clicked()", "assistive press invokes the shared click signal")
            Test.includesText(button, "Qt.Key_Return", "settings button handles Return")
            Test.includesText(button, "Qt.Key_Space", "settings button handles Space")
            Test.includesText(tab, "activeFocusOnTab: true", "settings tabs enter tab order")
            Test.includesText(tab, "Accessible.role: Accessible.Button", "settings tab exposes button role")
            Test.includesText(tab, "Accessible.name: root.text", "settings tab name matches visible text")
        })

        Test.finish("settings-accessibility", 9)
    }
}
