import QtQuick
import "../../.."

// Shared two-column settings row: a consistent label and one or more controls.
// Control objects are placed in the right-hand slot through the default alias.
Row {
    id: root

    property string label: ""
    // Exposes the visual row label to nested searchable controls without
    // turning this layout container into a search result itself.
    readonly property string settingsSearchRowLabel: root.label
    property int settingsSearchSubTabIndex: -1
    property real labelWidth: 210
    property real labelFontSize: 11
    // Keep the legacy 30px label box centered inside taller rows.
    property real labelHeight: 30
    property int labelElide: Text.ElideNone
    property color labelColor: Config.text
    property real controlSpacing: 0
    property var settingsHelpDescription: null
    property alias settingsHelpMarkerButton: helpMarkerButton
    readonly property bool settingsHelpMarkerVisible: !Config.settingsShowDescriptions
        && root.settingsHelpDescription !== null && root.settingsHelpDescription.available
    readonly property real settingsHelpMarkerSize: Config.settingsUiSize(Math.max(6, Math.min(16, Config.settingsDescriptionIconSize)))

    objectName: "SettingsRow"

    default property alias controlData: controlLayout.data

    Item {
        width: root.labelWidth
        height: root.height

        SettingsLabel {
            id: rowLabel
            anchors.left: parent.left
            anchors.right: parent.right
            y: Math.max(0, (root.height - root.labelHeight) / 2)
            height: root.labelHeight
            text: root.label
            settingsFontSize: root.labelFontSize
            color: root.enabled ? root.labelColor : Config.textMuted
            elide: root.labelElide
        }

        // Superscript-style info marker: it stays visible while the help text
        // is expanded and is positioned at the upper corner of the field label.
        SettingsButton {
            id: helpMarkerButton
            visible: root.settingsHelpMarkerVisible
            width: root.settingsHelpMarkerSize
            height: root.settingsHelpMarkerSize
            x: Math.max(0, Math.min(root.labelWidth - width,
                rowLabel.paintedWidth + Config.settingsUiSize(1) + Config.settingsDescriptionIconX))
            y: Math.max(0, rowLabel.y + (rowLabel.height - height) / 2
                - root.labelFontSize * 0.55 + Config.settingsDescriptionIconY)
            z: 5
            iconText: Config.settingsDescriptionIcon || ""
            iconFontFamily: "Symbols Nerd Font Mono"
            fontSize: Math.max(5, Math.min(16, Config.settingsDescriptionIconSize) - 1)
            textColor: Config.settingsDescriptionIconColor || Config.textMuted
            accentColor: Config.accent
            outlineColor: Config.baseColor
            backgroundColor: "transparent"
            borderOnHover: false
            fillOnHover: false
            borderEnabled: false
            tooltip: root.settingsHelpDescription && root.settingsHelpDescription.expanded
                ? "Скрыть пояснение" : "Показать пояснение"
            onClicked: {
                if (root.settingsHelpDescription)
                    root.settingsHelpDescription.expanded = !root.settingsHelpDescription.expanded
            }
        }
    }

    Item {
        width: Math.max(0, root.width - root.labelWidth - root.spacing)
        height: root.height

        Row {
            id: controlLayout
            width: parent.width
            height: parent.height
            spacing: root.controlSpacing
        }
    }
}
