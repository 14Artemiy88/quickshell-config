import QtQuick
import QtQuick.Controls
import "../../.."

Item {
    id: root

    property string text: ""
    property bool selected: false
    property real cornerRadius: 4
    property int fontPixelSize: 10
    property bool leftAligned: false
    property int horizontalPadding: 6
    // Selection should read as a subtle state change, not a filled button.
    property bool boldWhenSelected: false
    // Horizontal page subtabs retain a distinct selected treatment even after
    // focus moves to the sidebar. Focus remains a separate keyboard indicator.
    property bool persistentSelectionHighlight: false
    property color persistentSelectedBackground: "transparent"
    property string persistentSelectionKind: "subtab"
    property color persistentSelectedTextColor: root.persistentSelectionColor
    property color persistentSelectedBorderColor: root.persistentSelectionColor
    readonly property bool persistentSelectionActive: root.persistentSelectionHighlight && root.selected
    readonly property string persistentSelectionStyle: String(
        root.persistentSelectionKind === "sidebar"
            ? Config.settingsSidebarActiveTabStyle : Config.settingsSubTabActiveTabStyle)
    readonly property color persistentSelectionColor: String(Config.settingsActiveTabColor || "").length > 0
        ? Config.settingsActiveTabColor : Config.accent
    // AARRGGBB alpha controls the background fill. Text, borders and underline
    // keep the chosen RGB fully opaque so a translucent fill does not make labels
    // or outlines hard to read. Theme-following keeps the historical 18% fill.
    readonly property color persistentSelectionOpaqueColor: Qt.rgba(
        root.persistentSelectionColor.r, root.persistentSelectionColor.g,
        root.persistentSelectionColor.b, 1)
    readonly property color persistentSelectionBackgroundColor: String(Config.settingsActiveTabColor || "").length > 0
        ? root.persistentSelectionColor
        : Qt.rgba(Config.accent.r, Config.accent.g, Config.accent.b, 0.18)
    readonly property color effectiveSelectedTextColor: root.persistentSelectionActive
        ? ((root.persistentSelectionStyle === "border_text" || root.persistentSelectionStyle === "text")
            ? root.persistentSelectionOpaqueColor
            : (root.persistentSelectionStyle === "background" ? Config.text : root.selectedTextColor))
        : root.selectedTextColor
    property color selectedBackground: "transparent"
    property color normalBackground: "transparent"
    property color selectedTextColor: Config.text
    property color normalTextColor: Config.text
    property color normalBorderColor: Config.baseColor
    property color hoverBorderColor: Config.accent
    property bool hovered: false
    property bool modified: false
    property bool settingsSearchMatched: false
    property string settingsSearchMatchHint: ""
    property int settingsSearchMatchCount: 0
    property color modifiedColor: Config.accent
    property bool settingsNavigationFocusTarget: false
    property string settingsNavigationPageId: ""
    property var settingsNavigationHost: null

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: root.text
    Accessible.description: {
        var details = root.selected ? "Текущая выбранная страница. " : "Открыть страницу настроек. "
        if (root.modified) details += "Есть несохранённые изменения. "
        if (root.settingsSearchMatchCount > 0)
            details += "Совпадений поиска: " + String(root.settingsSearchMatchCount) + ". "
        return details
    }
    Accessible.onPressAction: root.clicked()

    signal clicked()

    Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.clicked()
            event.accepted = true
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            if (root.settingsNavigationFocusTarget && root.settingsNavigationHost
                    && root.settingsNavigationHost.focusAdjacentSettingsNavigationItem) {
                root.settingsNavigationHost.focusAdjacentSettingsNavigationItem(root, event.key === Qt.Key_Down)
                event.accepted = true
            }
        }
    }

    SettingsToolTip {
        parent: root
        visible: root.hovered && (
            (root.settingsSearchMatched && root.settingsSearchMatchHint.length > 0)
            || tabLabel.implicitWidth > tabLabel.width + 1)
        text: root.settingsSearchMatched && root.settingsSearchMatchHint.length > 0
            ? root.settingsSearchMatchHint : root.text
        delay: 450
    }


    readonly property real visualBorderWidth: root.activeFocus ? 1
        : (root.settingsSearchMatched ? Config.settingsSearchHighlightBorderWidth
            : (root.persistentSelectionActive
                ? ((root.persistentSelectionStyle === "border" || root.persistentSelectionStyle === "border_text") ? 1 : 0)
                : (Config.buttonBordersEnabled ? 1 : 0)))

    // The selected fill sits inside the frame. A custom AARRGGBB color supplies
    // its own alpha; theme-following uses the legacy subtle 18% fill by default.
    Rectangle {
        anchors.fill: parent
        anchors.margins: root.selected ? root.visualBorderWidth : 0
        radius: Math.max(0, Config.scaledCornerRadius(root.cornerRadius) - (root.selected ? root.visualBorderWidth : 0))
        color: root.persistentSelectionActive && root.persistentSelectionStyle === "background"
            ? root.persistentSelectionBackgroundColor
            : (root.persistentSelectionActive ? root.persistentSelectedBackground
                : (root.selected ? root.selectedBackground : root.normalBackground))
        border.width: 0
        antialiasing: true
    }

    Rectangle {
        anchors.fill: parent
        radius: Config.scaledCornerRadius(root.cornerRadius)
        color: "transparent"
        border.color: root.activeFocus ? Config.accent
            : (root.hovered ? root.hoverBorderColor
                : (root.settingsSearchMatched ? Config.settingsSearchHighlightColor
                    : (root.persistentSelectionActive
                        ? ((root.persistentSelectionStyle === "border" || root.persistentSelectionStyle === "border_text")
                            ? root.persistentSelectionOpaqueColor : "transparent")
                        : root.normalBorderColor)))
        border.width: root.visualBorderWidth
        antialiasing: true

        Text {
            id: tabLabel
            anchors.fill: parent
            anchors.leftMargin: root.horizontalPadding
            anchors.rightMargin: root.horizontalPadding
                + (root.modified ? 10 : 0)
                + (root.settingsSearchMatchCount > 0 ? 30 : 0)
            text: root.text
            color: root.selected ? root.effectiveSelectedTextColor : root.normalTextColor
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(root.fontPixelSize)
            font.bold: root.selected && (root.boldWhenSelected || (root.persistentSelectionActive && root.persistentSelectionStyle === "text"))
            horizontalAlignment: root.leftAligned ? Text.AlignLeft : Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
        }

        Text {
            visible: root.settingsSearchMatchCount > 0
            anchors.right: parent.right
            anchors.rightMargin: root.horizontalPadding + (root.modified ? 10 : 0)
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 14
            text: root.settingsSearchMatchCount > 99 ? "99+" : String(root.settingsSearchMatchCount)
            color: root.selected ? root.effectiveSelectedTextColor : Config.settingsSearchHighlightColor
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(Config.settingsSearchMatchCountFontSize)
            font.bold: true
            horizontalAlignment: Text.AlignRight
            verticalAlignment: Text.AlignVCenter
        }

        Rectangle {
            visible: root.modified
            width: 5
            height: 5
            radius: width / 2
            x: parent.width - width - 5
            y: 5
            color: root.selected ? root.effectiveSelectedTextColor : root.modifiedColor
            border.width: 0
            antialiasing: true
        }

        HoverHandler {
            onHoveredChanged: root.hovered = hovered
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                root.forceActiveFocus(Qt.MouseFocusReason)
                root.clicked()
            }
        }
    }

    Rectangle {
        visible: root.persistentSelectionActive && root.persistentSelectionStyle === "underline"
        x: 6
        width: Math.max(0, parent.width - 12)
        height: 2
        y: parent.height - height
        radius: height / 2
        color: root.persistentSelectionOpaqueColor
        antialiasing: true
    }
}
