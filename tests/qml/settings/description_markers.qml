import Quickshell
import QtQuick
import QtQml
import "../../../"
import "../../../components/settings/primitives" as SettingsPrimitives
import "../lib/TestAssertions.js" as Test

ShellRoot {
    id: root
    width: 560
    height: 300

    Column {
        id: helpFields
        width: 520
        spacing: 6

        SettingsPrimitives.SettingsRow {
            id: numberRow
            width: helpFields.width
            height: 34
            labelWidth: 220
            label: "Интервал обновления"
        }
        SettingsPrimitives.SettingsDescription {
            id: numberHelp
            width: helpFields.width
            text: "Увеличение интервала снижает фоновую нагрузку."
        }

        SettingsPrimitives.SettingsRow {
            id: explicitTargetRow
            width: helpFields.width
            height: 34
            labelWidth: 220
            label: "Собирать статистику"
        }
        SettingsPrimitives.SettingsDescription {
            id: explicitTargetHelp
            width: helpFields.width
            targetItem: explicitTargetRow
            text: "Это пояснение привязано явно, хотя компонент расположен не сразу после строки."
        }
        SettingsPrimitives.SettingsDescription {
            id: groupNote
            width: helpFields.width
            text: "Общее пояснение группы без конкретного поля не получает значок рядом с произвольным местом."
        }

        SettingsPrimitives.SettingsCheckBox {
            id: persistentCheck
            width: helpFields.width
            height: 30
            text: "Сохранять общий трафик между перезагрузками ПК"
        }
        SettingsPrimitives.SettingsDescription {
            id: persistentHelp
            width: helpFields.width
            text: "По умолчанию счётчик сбрасывается после перезагрузки ПК."
        }
    }

    Timer {
        id: collapseWait
        interval: 240
        repeat: false
        onTriggered: root.runCollapsedCommentCases()
    }

    function runCollapsedCommentCases() {
        Test.runCase("hidden comments leave markers only above their field labels", function() {
            Test.same(numberHelp.visible, false, "collapsed field comment has no orphaned layout row")
            Test.same(explicitTargetHelp.visible, false, "explicitly targeted comment has no orphaned layout row")
            Test.same(persistentHelp.visible, false, "checkbox comment is hidden while collapsed")
            Test.same(groupNote.visible, false, "unattached group-level note does not create a misplaced info marker")
            Test.same(groupNote.height, 0, "unattached group-level note does not reserve hidden space")
            Test.same(numberRow.settingsHelpMarkerVisible, true, "row marker is displayed above the field label")
            Test.same(explicitTargetRow.settingsHelpMarkerVisible, true, "explicit target also displays its marker above the label")
            Test.same(persistentCheck.settingsHelpMarkerVisible, true, "checkbox marker is displayed above its label")
        })

        Test.runCase("field marker toggles its comment without hiding the marker", function() {
            numberRow.settingsHelpMarkerButton.clicked()
            Test.same(numberHelp.expanded, true, "clicking the row marker expands its own comment")
            Test.same(numberHelp.showText, true, "expanded row comment becomes visible")
            Test.same(numberHelp.visible, true, "expanded comment becomes a visible layout item")
            Test.same(numberRow.settingsHelpMarkerVisible, true, "row marker remains visible while its comment is expanded")
            Test.same(persistentCheck.settingsHelpMarkerVisible, true, "other field markers remain independent")
            Test.same(explicitTargetRow.settingsHelpMarkerVisible, true, "explicitly targeted field marker remains independent")
            numberRow.settingsHelpMarkerButton.clicked()
            Test.same(numberHelp.expanded, false, "second marker click collapses its comment")
            Test.same(numberRow.settingsHelpMarkerVisible, true, "collapsing keeps the marker in the same position")
            persistentCheck.settingsHelpMarkerButton.clicked()
            Test.same(persistentHelp.expanded, true, "checkbox marker expands its own comment")
            Test.same(persistentCheck.settingsHelpMarkerVisible, true, "checkbox marker remains visible while its own comment is expanded")
            persistentCheck.settingsHelpMarkerButton.clicked()
            Test.same(persistentHelp.expanded, false, "second checkbox marker click collapses its comment")
        })

        Test.runCase("global comment visibility replaces markers with inline explanations", function() {
            Config.settingsShowDescriptions = true
            Test.same(numberHelp.showText, true, "global mode shows the whole comment immediately")
            Test.same(numberHelp.visible, true, "global comment remains in the layout")
            Test.same(numberRow.settingsHelpMarkerVisible, false, "global mode hides the per-field marker")
            Test.same(persistentCheck.settingsHelpMarkerVisible, false, "checkbox marker is also hidden in global mode")
            Test.same(explicitTargetRow.settingsHelpMarkerVisible, false, "explicit marker is hidden when comments are globally visible")
            Test.same(groupNote.showText, true, "group-level notes remain visible in global mode")
        })

        Config.settingsShowDescriptions = originalShowDescriptions
        Test.finish("settings-description-markers", 5)
    }

    property bool originalShowDescriptions: Config.settingsShowDescriptions

    Component.onCompleted: Qt.callLater(function() {
        Test.begin()
        Test.runCase("field comments attach to the intended settings field", function() {
            Test.same(numberHelp.targetItem, numberRow, "adjacent SettingsDescription attaches to SettingsRow")
            Test.same(persistentHelp.targetItem, persistentCheck, "adjacent SettingsDescription attaches to SettingsCheckBox")
            Test.check(numberRow.settingsHelpDescription === numberHelp, "row owns its help paragraph")
            Test.check(persistentCheck.settingsHelpDescription === persistentHelp, "checkbox owns its help paragraph")
            Test.same(explicitTargetHelp.targetItem, explicitTargetRow, "an explicit target supports non-adjacent help")
            Test.check(explicitTargetRow.settingsHelpDescription === explicitTargetHelp, "explicit target owns its help paragraph")
            Test.same(groupNote.targetItem, null, "group-level note stays unattached")
        })
        Config.settingsShowDescriptions = false
        Test.runCase("markers appear when comments are hidden", function() {
            Test.same(numberRow.settingsHelpMarkerVisible, true, "SettingsRow exposes the field marker")
            Test.same(explicitTargetRow.settingsHelpMarkerVisible, true, "explicit target exposes the field marker")
            Test.same(persistentCheck.settingsHelpMarkerVisible, true, "SettingsCheckBox exposes the field marker")
        })
        collapseWait.start()
    })
}
