import QtQuick
import QtQuick.Controls
import "../.."
import "../primitives" as Primitives
import "../settings/primitives" as SettingsPrimitives
import "../../js/player/PlayerImage.js" as PlayerImage
import "../../js/mopidy/BrowseCoverMode.js" as BrowseCoverMode
import Quickshell
import "../../js/mouse/MouseActions.js" as MouseActions

Item {
    id: fileBrowser
    property var controller

    function focusPanel() {
        if (visible) forceActiveFocus()
    }

    function focusFilter() {
        if (fileFilterField && controller.fileFilterOpen) {
            fileFilterField.text = ""
            fileFilterField.forceActiveFocus()
        }
    }

    function clearFilterField() {
        if (fileFilterField) fileFilterField.text = ""
    }

    width: parent.width
    height: Math.max(0, parent.height - 35)
    visible: controller.libraryMode === "browse"
    focus: visible && !controller.fileFilterOpen

    Keys.onPressed: function(event) {
        if (controller.searchOpen && controller.libraryMode === "browse" && !controller.fileFilterOpen && event.text === "/" && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            controller.openFileFilter()
            event.accepted = true
        }
    }

    onVisibleChanged: {
        if (visible && controller.searchOpen && controller.libraryMode === "browse")
            Qt.callLater(function() { if (fileBrowser.visible && !controller.fileFilterOpen) fileBrowser.forceActiveFocus() })
    }

    Column {
        anchors.fill: parent
        spacing: 0

        Row {
            id: browseFolderHeaderRow
            width: parent.width
            height: controller.browseFolderCover ? 38 : 22
            spacing: controller.browseFolderCover ? 8 : 0

            Image {
                id: folderCoverImage
                width: controller.browseFolderCover ? 38 : 0
                height: 38
                visible: status === Image.Ready
                source: PlayerImage.imageSourceForPath(controller.browseFolderCover, Quickshell.shellDir)
                asynchronous: true
                cache: true
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 76
                sourceSize.height: 76
            }

            Primitives.StyledText {
                       styleId: "mopidyAlbumFont"
                id: browseFolderTitle
                width: Math.max(0, parent.width - folderCoverImage.width - parent.spacing)
                height: parent.height
                text: controller.browseBusy ? "Загрузка…" : controller.browseTitle
                color: String(Config.mopidyAlbumColor || "").trim().length > 0 ? Config.mopidyAlbumColor : Config.accent
                font.family: Config.mopidyAlbumFont
                transform: Translate { x: Config.mopidyAlbumX; y: Config.mopidyAlbumY }
                font.pixelSize: Config.uiFontSize(controller.mopidyFontSize(Config.mopidyAlbumFontSize))
                font.bold: Config.mopidyAlbumBold
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter

                HoverHandler {
                    id: browseFolderTitleHover
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                }
                SettingsPrimitives.SettingsToolTip {
                    parent: browseFolderHeaderRow
                    visible: browseFolderTitleHover.hovered
                    text: controller.browseTitle || ""
                    delay: 450
                }
            }
        }

        // Keep the title-to-list spacing fixed; the filter slot owns its own
        // trailing gap so the list height can counter-animate without a jump.
        Item { width: parent.width; height: 4 }

        Primitives.MorphGeometry {
            id: fileFilterMorph
            width: parent.width
            clip: true
            visible: controller.fileFilterOpen || normalizedProgress > 0.001
            fromGeometry: Qt.rect(0, 0, parent.width, 0)
            toGeometry: Qt.rect(0, 0, parent.width, 31)
            progress: controller.fileFilterOpen ? 1 : 0
            animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")
            animationProfile: Config.animationMopidyMorphProfile
            animationPhase: controller.fileFilterOpen ? "enter" : "exit"

            Column {
                width: parent.width
                height: 31
                spacing: 0

                Row {
                    width: parent.width
                    height: 27
                    spacing: 5

                    Text {
                        width: 16
                        height: parent.height
                        text: "/"
                        color: Config.accent
                        font.family: Config.font
                        font.pixelSize: Config.uiFontSize(Config.fontSize)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    TextField {
                        id: fileFilterField
                        width: Math.max(0, parent.width - 21)
                        height: parent.height
                        text: controller.fileFilterQuery
                        placeholderText: "Фильтр файлов…"
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(10)
                        selectByMouse: true
                        leftPadding: 6
                        rightPadding: 6
                        topPadding: 2
                        bottomPadding: 2
                        background: Rectangle {
                            color: Config.settingsBackground
                            radius: Config.scaledCornerRadius(Config.settingsUiSize(4))
                            border.width: (Config.inputBordersEnabled || fileFilterField.activeFocus) ? 1 : 0
                            border.color: fileFilterField.activeFocus ? Config.accent : Config.baseColor
                        }
                        onTextChanged: controller.fileFilterQuery = text
                        Keys.onEscapePressed: {
                            controller.closeFileFilter(true)
                        }
                        Keys.onReturnPressed: {
                            controller.closeFileFilter(false)
                        }
                        Keys.onEnterPressed: {
                            controller.closeFileFilter(false)
                        }
                    }
                }
                Item { width: parent.width; height: 4 }
            }
        }

        ListView {
            id: browseListView
            width: parent.width
            height: Math.max(0, parent.height - 26 - fileFilterMorph.geometryHeight)
            clip: true
            spacing: controller.effectiveQueueRowSpacing
            model: controller.filteredBrowseDisplayEntries
            cacheBuffer: 0
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                id: browseRow
                width: parent ? parent.width : 0
                height: controller.effectiveTrackRowHeight
                radius: Config.scaledCornerRadius(4)
                property bool rowInViewport: y + height > browseListView.contentY && y < browseListView.contentY + browseListView.height
                property bool coverWanted: fileBrowser.visible && !controller.browseBusy
                    && BrowseCoverMode.shouldLoad(Config.mopidyBrowseCoverMode, modelData.type, rowInViewport, browseMouse.containsMouse)
                property string rowCoverPath: controller.browseEntryCoverPath(modelData.uri)
                function syncCoverRequest() {
                    if (coverWanted) controller.requestBrowseEntryCover(modelData.uri)
                    else controller.releaseBrowseEntryCover(modelData.uri)
                }
                onCoverWantedChanged: syncCoverRequest()
                Component.onCompleted: syncCoverRequest()
                Component.onDestruction: controller.releaseBrowseEntryCover(modelData.uri)
                property bool addButtonVisible: Config.mopidyShowAddIcon && (modelData.type === "directory" || modelData.type === "track")
                property bool rowHovered: browseMouse.containsMouse
                readonly property bool parentEntry: modelData.type === "parent"
                readonly property bool directoryEntry: modelData.type === "directory"
                readonly property string browseIconGlyph: parentEntry ? Config.mopidyBrowseParentIcon : (directoryEntry ? Config.mopidyBrowseFolderIcon : Config.mopidyBrowseTrackIcon)
                readonly property int browseIconSize: parentEntry ? Config.mopidyBrowseParentIconSize : (directoryEntry ? Config.mopidyBrowseFolderIconSize : Config.mopidyBrowseTrackIconSize)
                readonly property string browseIconCustomColor: parentEntry ? Config.mopidyBrowseParentIconColor : (directoryEntry ? Config.mopidyBrowseFolderIconColor : Config.mopidyBrowseTrackIconColor)
                readonly property real browseIconOffsetX: parentEntry ? Config.mopidyBrowseParentIconX : (directoryEntry ? Config.mopidyBrowseFolderIconX : Config.mopidyBrowseTrackIconX)
                readonly property real browseIconOffsetY: parentEntry ? Config.mopidyBrowseParentIconY : (directoryEntry ? Config.mopidyBrowseFolderIconY : Config.mopidyBrowseTrackIconY)
                readonly property bool browseIconEnabled: parentEntry ? Config.mopidyShowBrowseParentIcon : (directoryEntry ? Config.mopidyShowBrowseFolderIcon : Config.mopidyShowBrowseTrackIcon)
                color: Config.transparent

                Rectangle {
                    id: browseHoverFrame
                    x: addButtonVisible ? 33 : 0
                    y: 0
                    width: Math.max(0, parent.width - x)
                    height: parent.height
                    radius: Config.scaledCornerRadius(4)
                    color: rowHovered && modelData.type !== "parent" ? controller.hoverBackgroundColor(true) : Config.transparent
                    border.width: rowHovered && modelData.type !== "parent" ? controller.hoverBorderWidth(true) : 0
                    border.color: controller.hoverBorderColor(rowHovered && modelData.type !== "parent")
                    z: 0
                }

                Image {
                    id: browseFolderCoverThumb
                    z: 1
                    x: 34
                    width: 28
                    height: 28
                    visible: BrowseCoverMode.shouldDisplay(Config.mopidyBrowseCoverMode, modelData.type, browseRow.rowInViewport, browseRow.rowHovered, Config.mopidyBrowseCoverKeepSelectedVisible, !!browseRow.rowCoverPath) && status === Image.Ready
                    source: PlayerImage.imageSourceForPath(browseRow.rowCoverPath, Quickshell.shellDir)
                    asynchronous: true
                    cache: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 56
                    sourceSize.height: 56
                }

                Text {
                    id: browseIcon
                    z: 1
                    visible: !browseFolderCoverThumb.visible && browseRow.browseIconEnabled
                    x: 34
                    width: 28
                    height: parent.height
                    text: browseRow.browseIconGlyph
                    color: controller.hoverTextColor(rowHovered && !browseRow.parentEntry,
                        String(browseRow.browseIconCustomColor || "").trim().length > 0
                            ? browseRow.browseIconCustomColor
                            : (browseRow.parentEntry || browseRow.directoryEntry ? Config.accent : Config.textMuted))
                    font.family: Config.font
                    font.pixelSize: Config.uiFontSize(browseRow.browseIconSize)
                    transform: Translate { x: browseRow.browseIconOffsetX; y: browseRow.browseIconOffsetY }
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                Primitives.StyledText {
                       styleId: (modelData.type === "parent" || modelData.type === "directory") ? "mopidyAlbumFont" : "mopidyTrackFont"
                    id: browseEntryTitle
                    x: modelData.type === "parent" ? 66 : (addButtonVisible ? 66 : 38)
                    z: 1
                    width: Math.max(0, parent.width - x - 5)
                    height: parent.height
                    text: modelData.name || "Без названия"
                    color: (modelData.type === "parent" || modelData.type === "directory")
                        ? (String(Config.mopidyAlbumColor || "").trim().length > 0 ? Config.mopidyAlbumColor : controller.hoverTextColor(rowHovered && modelData.type !== "parent", Config.text))
                        : (String(Config.mopidyTrackColor || "").trim().length > 0 ? Config.mopidyTrackColor : controller.hoverTextColor(rowHovered, Config.text))
                    font.family: modelData.type === "parent" || modelData.type === "directory" ? Config.mopidyAlbumFont : Config.mopidyTrackFont
                    transform: Translate {
                        x: modelData.type === "parent" || modelData.type === "directory" ? Config.mopidyAlbumX : Config.mopidyTrackX
                        y: modelData.type === "parent" || modelData.type === "directory" ? Config.mopidyAlbumY : Config.mopidyTrackY
                    }
                    font.pixelSize: Config.uiFontSize(controller.mopidyFontSize(modelData.type === "parent" || modelData.type === "directory" ? Config.mopidyAlbumFontSize : Config.mopidyTrackFontSize))
                    font.bold: false
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter

                    SettingsPrimitives.SettingsToolTip {
                        id: browseEntryTooltip
                        parent: browseRow
                        visible: browseMouse.containsMouse && modelData.type !== "parent"
                        text: modelData.name || "Без названия"
                        delay: 450
                    }

                    // The first Files entry sits at the very top of the browse
                    // viewport. Its normal above-row tooltip is collision-flipped
                    // below the row with a larger gap; keep only this first-row
                    // case close to its anchor without changing other tooltips.
                    Binding {
                        target: browseEntryTooltip
                        property: "y"
                        value: browseRow.height + Config.settingsUiSize(3)
                        when: index === 0 && browseListView.atYBeginning
                    }
                }

                Rectangle {
                    id: browseAddButton
                    z: 2
                    visible: addButtonVisible
                    x: 1
                    y: 1
                    width: 30
                    height: parent.height - 2
                    radius: Config.scaledCornerRadius(3)
                    color: controller.hoverBackgroundColor(browseAddMouse.containsMouse)
                    border.width: controller.hoverBorderWidth(browseAddMouse.containsMouse)
                    border.color: controller.hoverBorderColor(browseAddMouse.containsMouse)

                    Text {
                        x: (parent.width - width) / 2 + Config.mopidyAddIconX
                        y: (parent.height - height) / 2 + Config.mopidyAddIconY
                        width: Math.max(1, implicitWidth)
                        height: Math.max(1, implicitHeight)
                        text: Config.mopidyAddIcon
                        color: controller.hoverTextColor(browseAddMouse.containsMouse, Config.mopidyAddIconColor || Config.mopidyControlIconColor)
                        font.family: Config.font
                        font.pixelSize: Config.uiFontSize(Config.mopidyAddIconSize)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    MouseArea {
                        id: browseAddMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.type === "directory")
                                controller.addBrowseFolder(modelData.uri, modelData.name)
                            else if (modelData.type === "track")
                                controller.addSearchResult(modelData.uri, modelData.name)
                        }
                    }
                }

                MouseArea {
                    id: browseMouse
                    x: addButtonVisible ? 33 : 0
                    hoverEnabled: true
                    y: 0
                    width: Math.max(0, parent.width - x)
                    height: parent.height
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onPressed: fileBrowser.forceActiveFocus()
                    onClicked: function(mouse) {
                        var action = MouseActions.actionForButton(mouse.button,
                            Config.mopidyBrowseItemMouseLeftAction, Config.mopidyBrowseItemMouseMiddleAction, Config.mopidyBrowseItemMouseRightAction)
                        if (modelData.type === "parent") {
                            if (action === "navigate") controller.browseBack()
                            return
                        }
                        if (modelData.type === "directory") {
                            if (action === "navigate") controller.browseUriAt(modelData.uri, modelData.name)
                            else if (action === "add_item") controller.addBrowseFolder(modelData.uri, modelData.name)
                            return
                        }
                        if (modelData.type === "track" && action === "add_item")
                            controller.addSearchResult(modelData.uri, modelData.name)
                    }
                }
            }
        }
    }

}
