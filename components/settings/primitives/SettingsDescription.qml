import QtQuick
import "../../.."

// Optional help for a concrete settings field. When comments are hidden, the
// target field shows a compact info marker above its label. The paragraph is
// expanded in its own layout slot and animated; unattached group-level notes
// simply follow the global comment visibility preference.
Item {
    id: root

    property string text: ""
    property color color: Config.textMuted
    property font font: Qt.font({ family: Config.settingsFontFamily, pixelSize: Config.settingsUiSize(9) })
    property alias wrapMode: descriptionText.wrapMode
    property alias verticalAlignment: descriptionText.verticalAlignment
    property alias horizontalAlignment: descriptionText.horizontalAlignment
    property alias elide: descriptionText.elide
    property bool descriptionConditionVisible: true
    property bool expanded: false
    property real rowSpacing: 5
    // Optional explicit target for descriptions that are not placed directly
    // after their SettingsRow/SettingsCheckBox in the QML child order.
    property var targetItem: null

    readonly property bool available: root.descriptionConditionVisible && root.text.trim().length > 0
    readonly property bool showText: root.available && (Config.settingsShowDescriptions || root.expanded)

    objectName: "SettingsDescription"
    visible: root.showText || root.height > 0.5
    clip: true
    implicitHeight: root.showText ? descriptionText.implicitHeight + root.rowSpacing : 0
    height: implicitHeight

    function attachToPreviousField() {
        if (root.targetItem) {
            if (root.targetItem.settingsHelpDescription !== root)
                root.targetItem.settingsHelpDescription = root
            return
        }
        if (!root.parent || !root.parent.children)
            return
        var siblings = root.parent.children
        var ownIndex = siblings.indexOf(root)
        if (ownIndex <= 0)
            return
        var candidate = siblings[ownIndex - 1]
        if (!candidate)
            return
        var typeName = String(candidate.objectName || "")
        if (typeName !== "SettingsRow" && typeName !== "SettingsCheckBox")
            return
        root.targetItem = candidate
        candidate.settingsHelpDescription = root
    }

    function detachFromTarget() {
        if (root.targetItem && root.targetItem.settingsHelpDescription === root)
            root.targetItem.settingsHelpDescription = null
        root.targetItem = null
    }

    Component.onCompleted: Qt.callLater(root.attachToPreviousField)
    Component.onDestruction: root.detachFromTarget()

    onAvailableChanged: {
        if (!available)
            expanded = false
    }
    Connections {
        target: Config
        function onSettingsShowDescriptionsChanged() {
            if (Config.settingsShowDescriptions)
                root.expanded = false
        }
    }

    Behavior on height {
        NumberAnimation {
            duration: Config.animationDuration(170, "appearance")
            easing.type: Easing.OutCubic
        }
    }

    Text {
        id: descriptionText
        x: 0
        y: root.rowSpacing
        width: root.width
        text: root.text
        color: root.color
        font: root.font
        wrapMode: Text.WordWrap
        visible: root.visible
        opacity: root.showText ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Config.animationDuration(130, "appearance")
                easing.type: Easing.OutCubic
            }
        }
    }
}
