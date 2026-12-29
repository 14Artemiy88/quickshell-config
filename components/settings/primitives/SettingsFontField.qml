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

    // An empty family delegates font selection to the system/application default.
    property string label: ""
    property string value: ""
    property var targetObject: null
    property string targetProperty: ""
    property var settingsObject: null
    property bool saveOnEdit: false
    property string externalValueRevision: ""
    property string lastCommittedValue: ""
    // The draft is the single owner of the visible input text. Avoid toggling a
    // TextField.text Binding on focus: restoring that binding could resurrect
    // a pre-Reset value after the field is focused again.
    property string draftValue: ""
    property bool initialized: false
    property int labelWidth: 210
    property int fieldWidth: 160
    property int fieldHeight: 30
    property int fieldFontSize: 11
    property bool compact: false
    property bool showResetButton: true
    property string placeholderText: "Системный шрифт"
    property string resetTooltip: "Сбросить на системный шрифт"
    readonly property bool pointerHovered: field.pointerHovered

    signal valueEdited(string value)

    width: root.compact
        ? root.fieldWidth + (root.showResetButton ? 8 + 30 : 0)
        : (parent ? parent.width : root.labelWidth + 8 + root.fieldWidth + 8 + 30)
    height: root.fieldHeight

    function normalizedFamily(raw) {
        return String(raw ?? "")
            .replace(/[\r\n\t]/g, " ")
            .trim()
            .slice(0, 128)
    }

    function commit(raw) {
        var family = root.normalizedFamily(raw)

        root.draftValue = family
        root.lastCommittedValue = family
        field.text = family

        if (root.targetObject && root.targetProperty !== "")
            root.targetObject[root.targetProperty] = family

        root.valueEdited(family)

        if (
            root.saveOnEdit &&
            root.settingsObject &&
            root.settingsObject.save
        ) {
            root.settingsObject.save()
        }
    }

    function syncFromValue() {
        if (!root.initialized) return
        // Dynamic Config lookups can refresh their outward value binding after
        // the Reset/profile revision signal in the same event turn. Prefer the
        // target property itself when available so the editor never restores a
        // stale draft or commit baseline from the previous profile.
        var sourceValue = root.value
        if (root.targetObject && root.targetProperty !== "") {
            var targetValue = root.targetObject[root.targetProperty]
            if (targetValue !== undefined && targetValue !== null)
                sourceValue = targetValue
        }
        var next = root.normalizedFamily(sourceValue)
        root.draftValue = next
        root.lastCommittedValue = next
        field.text = next
    }

    Component.onCompleted: {
        root.draftValue = root.normalizedFamily(root.value)
        root.lastCommittedValue = root.draftValue
        field.text = root.draftValue
        root.initialized = true
    }

    onValueChanged: root.syncFromValue()
    onExternalValueRevisionChanged: root.syncFromValue()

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
            visible: !root.compact && root.label !== ""
            text: root.label
            settingsFontSize: root.fieldFontSize
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        SettingsInputField {
            id: field
            width: root.fieldWidth
            height: root.fieldHeight
            color: Config.text
            selectionColor: Config.accent
            selectedTextColor: Config.black
            placeholderText: root.placeholderText
            placeholderTextColor: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
            accessibleLabel: root.label || root.settingsSearchLabel
            activeFocusOnTab: true
            selectByMouse: true

            onTextEdited: root.draftValue = text

            onEditingFinished: {
                var next = root.normalizedFamily(text)
                if (next !== root.lastCommittedValue)
                    root.commit(next)
                else
                    root.syncFromValue()
            }
        }

        SettingsResetButton {
            visible: root.showResetButton
            width: visible ? 30 : 0
            height: root.fieldHeight
            tooltip: root.resetTooltip
            actionAvailable: root.normalizedFamily(root.value) !== ""
            onClicked: root.commit("")
        }
    }
}
