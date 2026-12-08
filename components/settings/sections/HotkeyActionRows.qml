import QtQuick
import "../../.."
import "../primitives"
import "../../../js/hotkeys/HotkeyRegistry.js" as HotkeyRegistry

// List adapter for the reusable single-action SettingsHotkeyEditor primitive.
// Keyboard capture, validation and persistence stay in the shared page
// controller; each delegate owns only the presentation of one action.
Column {
    id: root

    property var controller: null
    property var actionIds: []

    width: parent ? parent.width : 0
    spacing: 5

    Repeater {
        model: HotkeyRegistry.actionsForIds(root.actionIds)

        delegate: SettingsHotkeyEditor {
            width: root.width
            actionId: modelData.id
            actionLabel: modelData.label
            sequence: root.controller ? root.controller.currentSequence(modelData.id) : ""
            recording: root.controller && root.controller.recordingActionId === modelData.id
            hasOverride: root.controller && root.controller.hasOverride(modelData.id)
            backendState: root.controller
                ? root.controller.backendStatusForAction(modelData.id) : ({ state: "", message: "" })
            backendStatusColor: root.controller
                ? root.controller.backendStatusColor(backendState.state) : Config.textMuted

            onAssignRequested: function(actionId) {
                if (root.controller) root.controller.toggleRecording(actionId)
            }
            onClearRequested: function(actionId) {
                if (root.controller) root.controller.applySequence(actionId, "")
            }
            onResetRequested: function(actionId) {
                if (root.controller) root.controller.resetAction(actionId)
            }
        }
    }
}
