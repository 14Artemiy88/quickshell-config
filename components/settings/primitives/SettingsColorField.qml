import QtQuick
import QtQuick.Controls

import "../../.."

Item {
    id: root

    // Settings search metadata is intentionally independent from displayed labels.
    property bool settingsSearchable: true
    property bool settingsSearchHighlighted: false
    property bool settingsSearchCurrentMatch: false
    property string settingsSearchMatchHint: ""
    property string settingsSearchId: ""
    property string settingsSearchLabel: ""
    property string settingsSearchKeywords: ""
    property int settingsSearchSubTabIndex: -1

    property string label: ""
    property string value: ""
    property var targetObject: null
    property string targetProperty: ""
    property var settingsObject: null
    property bool saveOnEdit: false
    property string externalValueRevision: ""
    property bool allowAlpha: true
    property bool allowTransparent: true
    property int labelWidth: 210
    property int fieldWidth: 120
    property int fieldHeight: 30
    property int fieldFontSize: 11
    property int swatchSize: 24
    property bool compact: false

    signal valueEdited(string value)

    width: root.compact
        ? root.swatchSize + 8 + root.fieldWidth
        : (parent ? parent.width : root.labelWidth + 8 + root.swatchSize + 8 + root.fieldWidth)
    height: root.fieldHeight

    function validate(raw) {
        var v = String(raw ?? "").trim()
        // Qt color strings with alpha use #AARRGGBB. Accept exactly RGB or ARGB,
        // never a malformed seven-digit value.
        // The shared color field accepts both #RRGGBB and RRGGBB. The
        // leading hash is added on commit so users do not have to type it.
        var hexValue = v.charAt(0) === "#" ? v.slice(1) : v
        var hexPattern = root.allowAlpha
            ? /^(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/
            : /^[0-9a-fA-F]{6}$/

        if (hexPattern.test(hexValue))
            return "#" + hexValue

        if (root.allowTransparent && v === "transparent")
            return v

        return ""
    }

    function syncFromValue() {
        field.text = String(root.value)
        field.userEdited = false
    }

    onValueChanged: root.syncFromValue()
    onExternalValueRevisionChanged: root.syncFromValue()

    function commit(raw) {
        var v = root.validate(raw)

        if (v === "") {
            field.text = String(root.value)
            return
        }

        if (root.targetObject && root.targetProperty !== "")
            root.targetObject[root.targetProperty] = v

        field.userEdited = false
        field.text = v
        root.valueEdited(v)

        if (
            root.saveOnEdit &&
            root.settingsObject &&
            root.settingsObject.save
        ) {
            root.settingsObject.save()
        }
    }

    SettingsSearchHighlight {
        anchors.fill: parent
        overlayZ: 5
        highlighted: root.settingsSearchHighlighted
        currentMatch: root.settingsSearchCurrentMatch
        matchHint: root.settingsSearchMatchHint
        cornerRadius: 4
    }

    Row {
        anchors.fill: parent
        spacing: 8

        SettingsLabel {
            width: root.compact ? 0 : root.labelWidth
            height: root.fieldHeight
            visible: !root.compact
            text: root.label
            settingsFontSize: root.fieldFontSize
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        Rectangle {
            width: root.swatchSize
            height: root.swatchSize
            radius: Config.scaledCornerRadius(4)
            color: root.value || "transparent"
            border.color: Config.baseColor
            border.width: Config.inputBordersEnabled ? 1 : 0
            anchors.verticalCenter: parent.verticalCenter
        }

        SettingsInputField {
            id: field
            width: root.fieldWidth
            height: root.fieldHeight
            text: String(root.value)
            color: Config.text
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
            horizontalAlignment: Text.AlignHCenter
            accessibleLabel: root.label || root.settingsSearchLabel
            activeFocusOnTab: true

            // Keep the editor synchronized with profile loads and either Reset
            // action. Programmatic updates are never treated as user edits.
            property bool userEdited: false
            onTextEdited: userEdited = true
            onActiveFocusChanged: {
                if (activeFocus) root.syncFromValue()
            }
            onEditingFinished: {
                if (!userEdited) {
                    field.text = String(root.value)
                    return
                }
                userEdited = false
                root.commit(text)
            }
        }
    }

}
