import QtQuick
import "../../.."
import "../primitives"
import "../../../js/hotkeys/HotkeyRegistry.js" as HotkeyRegistry

Column {
    id: root

    property var controller: null
    property var actionIds: []

    width: parent ? parent.width : 0
    spacing: 5

    Repeater {
        model: HotkeyRegistry.actionsForIds(root.actionIds)

        delegate: Column {
            width: root.width
            spacing: 1

            SettingsRow {
                width: root.width
                height: 34
                spacing: 4
                labelWidth: 126
                labelFontSize: 10
                labelElide: Text.ElideRight
                label: modelData.label

                SettingsButton {
                    width: 72
                    height: 28
                    text: root.controller && root.controller.recordingActionId === modelData.id
                        ? "Нажми…" : "Назначить"
                    emphasized: root.controller && root.controller.recordingActionId === modelData.id
                    onClicked: if (root.controller) root.controller.toggleRecording(modelData.id)
                }

                // Preserve the established action/assign/clear/reset/chord columns.
                Item {
                    width: 78
                    height: 28
                }

                SettingsButton {
                    width: 28
                    height: 28
                    visible: root.controller && root.controller.currentSequence(modelData.id).length > 0
                    iconText: "×"
                    tooltip: "Очистить сочетание"
                    onClicked: if (root.controller) root.controller.applySequence(modelData.id, "")
                }

                SettingsButton {
                    width: 28
                    height: 28
                    visible: root.controller && root.controller.hasOverride(modelData.id)
                    iconText: "↺"
                    tooltip: "Сбросить к сочетанию по умолчанию"
                    onClicked: if (root.controller) root.controller.resetAction(modelData.id)
                }

                Text {
                    width: 78
                    height: parent.height
                    text: root.controller ? root.controller.sequenceLabel(modelData.id) : "Не назначено"
                    color: root.controller && root.controller.currentSequence(modelData.id).length > 0
                        ? Config.accent : Config.textMuted
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(9)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
            }

            Text {
                property var backendState: root.controller
                    ? root.controller.backendStatusForAction(modelData.id) : ({ state: "", message: "" })
                x: 130
                width: Math.max(0, parent.width - x)
                height: visible ? implicitHeight : 0
                visible: root.controller
                    && root.controller.currentSequence(modelData.id).length > 0
                    && String(backendState.message || "").length > 0
                text: String(backendState.message || "")
                color: root.controller ? root.controller.backendStatusColor(backendState.state) : Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(8)
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }
    }
}
