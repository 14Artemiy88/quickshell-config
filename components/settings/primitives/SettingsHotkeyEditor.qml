import QtQuick
import "../../.."

// Reusable editor for one registered hotkey action. The component owns only
// presentation; chord capture, validation, conflict handling and persistence
// remain in the caller so a page can enforce one active capture at a time.
Column {
    id: root

    property string actionId: ""
    property string actionLabel: ""
    property string sequence: ""
    property bool recording: false
    property bool hasOverride: false
    property var backendState: ({ state: "", message: "" })
    property color backendStatusColor: Config.textMuted

    readonly property string sequenceLabel: root.sequence.length > 0 ? root.sequence : "Не назначено"

    signal assignRequested(string actionId)
    signal clearRequested(string actionId)
    signal resetRequested(string actionId)

    width: parent ? parent.width : 0
    spacing: 1

    SettingsRow {
        width: root.width
        height: 34
        spacing: 4
        labelWidth: 126
        labelFontSize: 10
        labelElide: Text.ElideRight
        label: root.actionLabel

        SettingsButton {
            width: 72
            height: 28
            text: root.recording ? "Нажми…" : "Назначить"
            emphasized: root.recording
            onClicked: root.assignRequested(root.actionId)
        }

        // Preserve the established action/assign/clear/reset/chord columns.
        Item {
            width: 78
            height: 28
        }

        SettingsButton {
            width: 28
            height: 28
            visible: root.sequence.length > 0
            iconText: "×"
            tooltip: "Очистить сочетание"
            onClicked: root.clearRequested(root.actionId)
        }

        SettingsButton {
            width: 28
            height: 28
            visible: root.hasOverride
            iconText: "↺"
            tooltip: "Сбросить к сочетанию по умолчанию"
            onClicked: root.resetRequested(root.actionId)
        }

        Text {
            width: 78
            height: parent.height
            text: root.sequenceLabel
            color: root.sequence.length > 0 ? Config.accent : Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    Text {
        x: 130
        width: Math.max(0, parent.width - x)
        // Let the Column use Text's natural implicit height. Binding height
        // back to implicitHeight while wrapping can create a QQuickText height
        // loop when the backend message changes.
        visible: root.sequence.length > 0 && String(root.backendState.message || "").length > 0
        text: String(root.backendState.message || "")
        color: root.backendStatusColor
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(8)
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }
}
