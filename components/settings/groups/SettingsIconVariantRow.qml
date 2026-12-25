import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"

// One independently editable glyph/font variant belonging to a shared icon
// style (for example, the nine compass directions of the Weather wind arrow).
Item {
    id: root

    property var targetObject: Config
    property var settingsObject: Settings
    property var variant: ({})
    property var iconValueReader: null
    property var iconValueWriter: null
    property var fontValueReader: null
    property var fontValueWriter: null
    property int labelWidth: 130
    property int iconWidth: 54
    property int fontWidth: 194
    property int columnSpacing: 6
    property int rowHeight: 30
    property int fieldFontSize: 10
    property bool saveOnEdit: true
    property string searchPrefix: ""
    property string searchKeywords: ""
    property string externalValueRevision: ""

    readonly property string iconProperty: String(root.variant && root.variant.iconProperty || "")
    readonly property string fontProperty: String(root.variant && root.variant.fontProperty || "")
    readonly property string iconValue: {
        var revision = root.externalValueRevision
        if (typeof root.iconValueReader === "function") {
            var customValue = root.iconValueReader(root.variant)
            return customValue === undefined || customValue === null ? "" : String(customValue)
        }
        if (!root.targetObject || !root.iconProperty) return ""
        var value = root.targetObject[root.iconProperty]
        return value === undefined || value === null ? "" : String(value)
    }
    readonly property string fontValue: {
        var revision = root.externalValueRevision
        if (typeof root.fontValueReader === "function") {
            var customValue = root.fontValueReader(root.variant)
            return customValue === undefined || customValue === null ? "" : String(customValue)
        }
        if (!root.targetObject || !root.fontProperty) return ""
        var value = root.targetObject[root.fontProperty]
        return value === undefined || value === null ? "" : String(value)
    }

    width: parent ? parent.width : root.labelWidth + root.iconWidth + root.fontWidth + 16
    height: root.rowHeight

    function save() {
        if (root.saveOnEdit && root.settingsObject && root.settingsObject.save)
            root.settingsObject.save()
    }

    function normalizedIcon(value) {
        return String(value === undefined || value === null ? "" : value)
            .replace(/[\r\n\t]/g, " ").slice(0, 32)
    }

    Row {
        anchors.fill: parent
        spacing: root.columnSpacing

        Text {
            width: root.labelWidth
            height: root.rowHeight
            text: String(root.variant && root.variant.label || "")
            color: Config.text
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(root.fieldFontSize)
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        SettingsTextField {
            id: iconField
            width: root.iconWidth
            height: root.rowHeight
            text: root.iconValue
            color: Config.text
            font.family: root.fontValue || Config.font
            font.pixelSize: Config.settingsUiSize(12)
            horizontalAlignment: Text.AlignHCenter
            activeFocusOnTab: true
            selectByMouse: true
            settingsSearchId: root.searchPrefix + "-glyph"
            settingsSearchLabel: "Glyph: " + String(root.variant && root.variant.label || "")
            settingsSearchKeywords: root.searchKeywords + " icon glyph symbol значок иконка символ"
            background: Rectangle {
                color: "transparent"
                border.color: (iconField.activeFocus || iconField.pointerHovered) ? Config.accent : Config.baseColor
                border.width: (Config.inputBordersEnabled || iconField.activeFocus) ? 1 : 0
                radius: Config.scaledCornerRadius(Config.settingsUiSize(4))
            }
            Binding {
                target: iconField
                property: "text"
                value: root.iconValue
                when: !iconField.activeFocus
            }
            onEditingFinished: {
                var next = root.normalizedIcon(text)
                if (typeof root.iconValueWriter === "function") {
                    root.iconValueWriter(root.variant, next)
                    text = next
                    root.save()
                } else if (root.targetObject && root.iconProperty) {
                    root.targetObject[root.iconProperty] = next
                    text = next
                    root.save()
                }
            }
        }

        SettingsFontField {
            width: root.fontWidth
            height: root.rowHeight
            compact: true
            fieldWidth: Math.max(80, root.fontWidth - 38)
            fieldFontSize: root.fieldFontSize
            targetObject: typeof root.fontValueWriter === "function" ? null : root.targetObject
            targetProperty: root.fontProperty
            settingsObject: root.settingsObject
            value: root.fontValue
            saveOnEdit: root.saveOnEdit
            externalValueRevision: root.externalValueRevision
            settingsSearchId: root.searchPrefix + "-font"
            settingsSearchLabel: "Шрифт Glyph: " + String(root.variant && root.variant.label || "")
            settingsSearchKeywords: root.searchKeywords + " font шрифт family семейство"
            onValueEdited: function(value) {
                if (typeof root.fontValueWriter === "function") {
                    root.fontValueWriter(root.variant, value)
                    root.save()
                }
            }
        }
    }
}
