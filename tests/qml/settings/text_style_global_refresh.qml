import Quickshell
import Quickshell.Io
import QtQml
import "../lib/TestAssertions.js" as Test
import "../../../components/settings/primitives" as SettingsPrimitives

ShellRoot {
    FileView { id: fontFieldSource; path: Qt.resolvedUrl("../../../components/settings/primitives/SettingsFontField.qml"); blockLoading: true; printErrors: false }

    QtObject {
        id: styleTarget
        property string fontFamily: "Temporary Font"
        property int fontSize: 31
        property string color: "#ff112233"
        property int offsetX: 22
        property int offsetY: -17
    }

    QtObject {
        id: settingsState
        property int textStyleResetRevision: 0
        property int profilesRevision: 0
        property int resetOverridesRevision: 0
    }

    SettingsPrimitives.SettingsFontField {
        id: fontDraftProbe
        x: 0
        y: 0
        width: 360
        value: styleTarget.fontFamily
        targetObject: styleTarget
        targetProperty: "fontFamily"
        externalValueRevision: settingsState.textStyleResetRevision + ":" + settingsState.profilesRevision
        saveOnEdit: false
    }

    QtObject {
        id: styleProbe
        readonly property string externalValueRevision: [
            settingsState.textStyleResetRevision,
            settingsState.profilesRevision
        ].join(":")
        readonly property var values: {
            var revision = externalValueRevision
            if (revision === "__never__") return ({})
            return ({
                fontFamily: styleTarget["fontFamily"],
                fontSize: styleTarget["fontSize"],
                color: styleTarget["color"],
                offsetX: styleTarget["offsetX"],
                offsetY: styleTarget["offsetY"]
            })
        }
    }

    Component.onCompleted: {
        Test.begin()

        Test.runCase("global Reset refreshes all five dynamic text fields", function() {
            styleTarget.fontFamily = "Work Font"
            styleTarget.fontSize = 34
            styleTarget.color = "#ffabcdef"
            styleTarget.offsetX = 7
            styleTarget.offsetY = -4
            settingsState.textStyleResetRevision++

            Test.same(styleProbe.values.fontFamily, "Work Font", "font follows global Reset")
            Test.same(styleProbe.values.fontSize, 34, "size follows global Reset")
            Test.same(styleProbe.values.color, "#ffabcdef", "color follows global Reset")
            Test.same(styleProbe.values.offsetX, 7, "X follows global Reset")
            Test.same(styleProbe.values.offsetY, -4, "Y follows global Reset")
        })

        Test.runCase("switching active profile refreshes all five text fields", function() {
            styleTarget.fontFamily = "Minimal Font"
            styleTarget.fontSize = 22
            styleTarget.color = "#ff445566"
            styleTarget.offsetX = -3
            styleTarget.offsetY = 9
            settingsState.profilesRevision++

            Test.same(styleProbe.values.fontFamily, "Minimal Font", "font follows the active profile")
            Test.same(styleProbe.values.fontSize, 22, "size follows the active profile")
            Test.same(styleProbe.values.color, "#ff445566", "color follows the active profile")
            Test.same(styleProbe.values.offsetX, -3, "X follows the active profile")
            Test.same(styleProbe.values.offsetY, 9, "Y follows the active profile")
        })

        Test.runCase("ordinary dirty-state refresh does not fan out to text editors", function() {
            var beforeRevision = styleProbe.externalValueRevision
            styleTarget.fontFamily = "Edited by its own field"
            settingsState.resetOverridesRevision++
            Test.same(styleProbe.externalValueRevision, beforeRevision,
                      "dirty-state updates do not invalidate unrelated text editors")
            Test.same(styleProbe.values.fontFamily, "Edited by its own field",
                      "the editor continues to display its own current field value")
            settingsState.textStyleResetRevision++
            Test.check(styleProbe.externalValueRevision !== beforeRevision,
                       "explicit global Reset invalidation refreshes dynamic Config reads")
        })


        // QML bindings and change handlers are delivered after the current
        // Component.onCompleted JavaScript turn. Defer the Reset assertion to
        // the next turn so this test verifies the visible result after the
        // revision notification has actually propagated, rather than racing it.
        Qt.callLater(function() {
            Test.runCase("font field draft follows profile Reset without stale focus binding", function() {
                fontDraftProbe.commit("Edited Font")
                Test.same(styleTarget.fontFamily, "Edited Font", "font input commits the edited family")
                Test.same(fontDraftProbe.draftValue, "Edited Font", "commit updates the visible draft")
                styleTarget.fontFamily = "Profile Restored"
                settingsState.textStyleResetRevision++

                Qt.callLater(function() {
                    Test.same(fontDraftProbe.draftValue, "Profile Restored", "profile Reset replaces the visible draft")
                    Test.same(fontDraftProbe.lastCommittedValue, "Profile Restored", "profile Reset replaces the commit baseline")

                    var source = fontFieldSource.text()
                    Test.includesText(source, 'property string draftValue: ""', "visible font text has one draft owner")
                    Test.includesText(source, "var targetValue = root.targetObject[root.targetProperty]",
                                      "external Reset reads the current target property instead of a potentially stale value binding")
                    Test.includesText(source, "root.draftValue = next", "external Reset/profile values replace the draft")
                    Test.includesText(source, "field.text = next", "external values update the visible input")
                    Test.includesText(source, "onTextEdited: root.draftValue = text", "user edits update the same draft")
                    Test.includesText(source, "root.draftValue = family", "commit updates the draft before writing Config")
                    Test.check(source.indexOf("Binding {") < 0, "focus does not toggle a second text binding")
                    Test.check(source.indexOf("onActiveFocusChanged:") < 0, "focus gain cannot reapply stale cached text")
                    Test.finish("settings-text-style-global-refresh", 4)
                })
            })
        })
    }
}
