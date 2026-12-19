import QtQuick
import QtQuick.Controls
import "." as MopidyWidgets
import "../primitives" as Primitives
import "../settings/primitives" as SettingsPrimitives
import "../.."
import "../../js/mopidy/MopidyPresentation.js" as MopidyPresentation
import "../../js/mouse/MouseActions.js" as MouseActions

Column {
    id: libraryRoot
    property var controller

    function focusBrowsePanel() { if (fileBrowser) fileBrowser.focusPanel() }
    function focusFileFilter() { if (fileBrowser) fileBrowser.focusFilter() }
    function clearFileFilterField() { if (fileBrowser) fileBrowser.clearFilterField() }
    function focusSearchField() { if (searchField) searchField.forceActiveFocus() }

    anchors.fill: parent
    spacing: 5
    visible: controller.searchOpen

    Row {
        width: parent.width
        height: 30
        spacing: 5

        Primitives.StyledTextButton {
            width: 72
            height: 30
            text: "Папки"
            textColor: Config.text
            textFontFamily: Config.settingsFont
            textFontPixelSize: Config.settingsUiSize(10)
            normalBackground: controller.libraryMode === "browse" ? Config.activeNetworkBackground : Config.settingsBackground
            pressedBackground: hovered && Config.mopidyHoverMode === "background" ? Config.mopidyHoverColor : normalBackground
            outlineColor: controller.libraryMode === "browse" ? Config.accent : Config.baseColor
            hoverMode: Config.mopidyHoverMode
            hoverColor: Config.mopidyHoverColor
            cornerRadius: 4
            enabled: !controller.browseBusy && !controller.reorderInteractionLocked
            onClicked: controller.showBrowse()
        }

        Primitives.StyledTextButton {
            width: 82
            height: 30
            text: "Плейлисты"
            textColor: Config.text
            textFontFamily: Config.settingsFont
            textFontPixelSize: Config.settingsUiSize(10)
            normalBackground: (controller.libraryMode === "playlists" || controller.libraryMode === "playlistItems") ? Config.activeNetworkBackground : Config.settingsBackground
            pressedBackground: hovered && Config.mopidyHoverMode === "background" ? Config.mopidyHoverColor : normalBackground
            outlineColor: (controller.libraryMode === "playlists" || controller.libraryMode === "playlistItems") ? Config.accent : Config.baseColor
            hoverMode: Config.mopidyHoverMode
            hoverColor: Config.mopidyHoverColor
            cornerRadius: 4
            enabled: !controller.playlistsBusy && !controller.reorderInteractionLocked
            onClicked: controller.showPlaylists()
        }

        Primitives.StyledTextButton {
            width: 72
            height: 30
            text: "Поиск"
            textColor: Config.text
            textFontFamily: Config.settingsFont
            textFontPixelSize: Config.settingsUiSize(10)
            normalBackground: controller.libraryMode === "search" ? Config.activeNetworkBackground : Config.settingsBackground
            pressedBackground: hovered && Config.mopidyHoverMode === "background" ? Config.mopidyHoverColor : normalBackground
            outlineColor: controller.libraryMode === "search" ? Config.accent : Config.baseColor
            hoverMode: Config.mopidyHoverMode
            hoverColor: Config.mopidyHoverColor
            cornerRadius: 4
            enabled: !controller.reorderInteractionLocked
            onClicked: controller.showSearch()
        }

        Item { width: Math.max(0, parent.width - 236); height: 1 }

        MopidyWidgets.MopidyHoverIcon {
            width: 32
            height: 30
            visible: (controller.libraryMode === "browse" && controller.browseStack.length > 0) || (controller.libraryMode === "playlistItems")
            iconText: "‹"
            accessibleName: "Назад по медиатеке"
            iconSize: 22
            baseColor: (controller.browseBusy || controller.playlistsBusy) ? Config.textDisabled : Config.mopidyControlIconColor
            enabledState: !controller.browseBusy && !controller.playlistsBusy
                && !controller.reorderInteractionLocked
            onClicked: controller.libraryMode === "playlistItems" ? controller.backToPlaylists() : controller.browseBack()
        }
    }

    MopidyWidgets.MopidyFileBrowser {
        id: fileBrowser
        width: parent.width
        height: Math.max(0, parent.height - 35)
        visible: libraryRoot.controller.libraryMode === "browse"
        controller: libraryRoot.controller
    }

    Text {
        width: parent.width
        height: parent.height
        visible: controller.libraryMode === "browse" && !controller.browseBusy && controller.browseEntries.length === 0 && !controller.fileFilterQuery.trim()
        text: "Папка пуста"
        color: Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(10)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    Text {
        width: parent.width
        height: parent.height
        visible: controller.libraryMode === "browse" && !controller.browseBusy && controller.fileFilterQuery.trim().length > 0 && controller.filteredBrowseDisplayEntries.length === 0
        text: "Совпадений нет"
        color: Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(10)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    Column {
        width: parent.width
        height: Math.max(0, parent.height - 35)
        spacing: 5
        visible: controller.libraryMode === "playlists"

        Row {
            width: parent.width
            height: 22
            spacing: 4

            Primitives.StyledText {
                       styleId: "mopidyAlbumFont"
                width: Math.max(0, parent.width - 28)
                height: parent.height
                text: controller.playlistsBusy ? "Загрузка…" : "Плейлисты"
                color: String(Config.mopidyAlbumColor || "").trim().length > 0 ? Config.mopidyAlbumColor : Config.accent
                font.family: Config.mopidyAlbumFont
                transform: Translate { x: Config.mopidyAlbumX; y: Config.mopidyAlbumY }
                font.pixelSize: Config.uiFontSize(controller.mopidyFontSize(Config.mopidyAlbumFontSize))
                font.bold: Config.mopidyAlbumBold
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter
            }

            MopidyWidgets.MopidyHoverIcon {
                width: 24
                height: parent.height
                visible: Config.mopidyShowAddIcon
                iconText: Config.mopidyAddIcon
                accessibleName: "Создать плейлист"
                iconSize: Config.mopidyAddIconSize
                iconX: Config.mopidyAddIconX
                iconY: Config.mopidyAddIconY
                baseColor: Config.mopidyAddIconColor || Config.mopidyControlIconColor
                enabledState: !controller.playlistsBusy && !controller.reorderInteractionLocked
                onClicked: controller.openCreatePlaylistDialog()
            }
        }

        ListView {
            width: parent.width
            height: Math.max(0, parent.height - 26)
            clip: true
            spacing: controller.effectiveQueueRowSpacing
            model: controller.playlists
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                width: parent ? parent.width : 0
                height: controller.effectiveTrackRowHeight
                radius: Config.scaledCornerRadius(4)
                property bool addButtonVisible: Config.mopidyShowAddIcon
                property bool switchButtonVisible: Config.mopidyShowSwitchPlaylistIcon
                property int leftButtonCount: (addButtonVisible ? 1 : 0) + (switchButtonVisible ? 1 : 0)
                property int leftButtonsWidth: leftButtonCount * 33
                color: Config.transparent

                Rectangle {
                    id: playlistHoverFrame
                    x: leftButtonsWidth
                    y: 0
                    width: Math.max(0, parent.width - x)
                    height: parent.height
                    radius: Config.scaledCornerRadius(4)
                    color: controller.hoverBackgroundColor(playlistMouse.containsMouse)
                    border.width: controller.hoverBorderWidth(playlistMouse.containsMouse)
                    border.color: controller.hoverBorderColor(playlistMouse.containsMouse)
                    z: 0
                }

                Primitives.StyledText {
                       styleId: "mopidyTrackFont"
                    id: playlistListTitle
                    x: leftButtonCount > 0 ? leftButtonsWidth + 5 : 5
                    z: 1
                    width: Math.max(0, parent.width - x - (Config.mopidyShowPlaylistDeleteIcon ? 38 : 5))
                    height: parent.height
                    text: modelData.name || "Без названия"
                    color: String(Config.mopidyTrackColor || "").trim().length > 0 ? Config.mopidyTrackColor : controller.hoverTextColor(playlistMouse.containsMouse, Config.text)
                    font.family: Config.mopidyTrackFont
                    transform: Translate { x: Config.mopidyTrackX; y: Config.mopidyTrackY }
                    font.pixelSize: Config.uiFontSize(controller.mopidyFontSize(Config.mopidyTrackFontSize))
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter

                    SettingsPrimitives.SettingsToolTip {
                        parent: playlistListTitle
                        visible: playlistMouse.containsMouse
                        text: modelData.name || "Без названия"
                        delay: 450
                    }
                }

                Primitives.HoverButtonSurface {
                    id: playlistListDeleteButton
                    z: 3
                    visible: Config.mopidyShowPlaylistDeleteIcon
                    x: parent.width - 31
                    y: 1
                    width: 30
                    height: parent.height - 2
                    cornerRadius: 3
                    hoverBackgroundEnabled: Config.mopidyHoverMode === "background"
                    hoverBackgroundColor: Config.mopidyHoverColor
                    hoverBorderEnabled: Config.mopidyHoverMode === "frame"
                    hoverBorderColor: Config.mopidyHoverColor
                    hoverBorderWidth: 1
                    interactionEnabled: !controller.reorderInteractionLocked
                    onClicked: controller.openDeletePlaylistFromListDialog(modelData.uri, modelData.name)

                    Text {
                        x: (parent.width - width) / 2 + Config.mopidyPlaylistDeleteIconX
                        y: (parent.height - height) / 2 + Config.mopidyPlaylistDeleteIconY
                        width: Math.max(1, implicitWidth)
                        height: Math.max(1, implicitHeight)
                        text: Config.mopidyPlaylistDeleteIcon
                        color: controller.playlistDeleteIconColor(playlistListDeleteButton.hovered, Config.mopidyPlaylistDeleteIconColor || Config.mopidyControlIconColor)
                        font.family: Config.font
                        font.pixelSize: Config.uiFontSize(Config.mopidyPlaylistDeleteIconSize)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                Primitives.HoverButtonSurface {
                    id: playlistSwitchButton
                    z: 2
                    visible: switchButtonVisible
                    x: 1
                    y: 1
                    width: 30
                    height: parent.height - 2
                    cornerRadius: 3
                    hoverBackgroundEnabled: Config.mopidyHoverMode === "background"
                    hoverBackgroundColor: Config.mopidyHoverColor
                    hoverBorderEnabled: Config.mopidyHoverMode === "frame"
                    hoverBorderColor: Config.mopidyHoverColor
                    hoverBorderWidth: 1
                    interactionEnabled: !controller.reorderInteractionLocked
                    onClicked: controller.switchPlaylist(modelData.uri, modelData.name)

                    Text {
                        x: (parent.width - width) / 2 + Config.mopidySwitchPlaylistIconX
                        y: (parent.height - height) / 2 + Config.mopidySwitchPlaylistIconY
                        width: Math.max(1, implicitWidth)
                        height: Math.max(1, implicitHeight)
                        text: Config.mopidySwitchPlaylistIcon
                        color: controller.hoverTextColor(playlistSwitchButton.hovered, Config.mopidySwitchPlaylistIconColor || Config.mopidyControlIconColor)
                        font.family: Config.font
                        font.pixelSize: Config.uiFontSize(Config.mopidySwitchPlaylistIconSize)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                Primitives.HoverButtonSurface {
                    id: playlistAddButton
                    z: 2
                    visible: addButtonVisible
                    x: switchButtonVisible ? 34 : 1
                    y: 1
                    width: 30
                    height: parent.height - 2
                    cornerRadius: 3
                    hoverBackgroundEnabled: Config.mopidyHoverMode === "background"
                    hoverBackgroundColor: Config.mopidyHoverColor
                    hoverBorderEnabled: Config.mopidyHoverMode === "frame"
                    hoverBorderColor: Config.mopidyHoverColor
                    hoverBorderWidth: 1
                    interactionEnabled: !controller.reorderInteractionLocked
                    onClicked: controller.addPlaylist(modelData.uri, modelData.name)

                    Text {
                        x: (parent.width - width) / 2 + Config.mopidyAddIconX
                        y: (parent.height - height) / 2 + Config.mopidyAddIconY
                        width: Math.max(1, implicitWidth)
                        height: Math.max(1, implicitHeight)
                        text: Config.mopidyAddIcon
                        color: controller.hoverTextColor(playlistAddButton.hovered, Config.mopidyAddIconColor || Config.mopidyControlIconColor)
                        font.family: Config.font
                        font.pixelSize: Config.uiFontSize(Config.mopidyAddIconSize)
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                MouseArea {
                    id: playlistMouse
                    x: leftButtonsWidth
                    y: 0
                    width: Math.max(0, parent.width - x - (Config.mopidyShowPlaylistDeleteIcon ? 33 : 0))
                    height: parent.height
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    hoverEnabled: true
                    enabled: !controller.reorderInteractionLocked && !controller.playlistsBusy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(mouse) {
                        var action = MouseActions.actionForButton(mouse.button,
                            Config.mopidyPlaylistMouseLeftAction, Config.mopidyPlaylistMouseMiddleAction, Config.mopidyPlaylistMouseRightAction)
                        if (action === "delete_playlist")
                            controller.openDeletePlaylistFromListDialog(modelData.uri, modelData.name)
                        else if (action === "add_playlist")
                            controller.addPlaylist(modelData.uri, modelData.name)
                        else if (action === "open_playlist")
                            controller.openPlaylist(modelData.uri, modelData.name)
                    }
                }
            }
        }

    }

    Text {
        width: parent.width
        height: parent.height
        visible: controller.libraryMode === "playlists" && !controller.playlistsBusy && controller.playlists.length === 0
        text: "Плейлистов нет"
        color: Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(10)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    MopidyWidgets.MopidyPlaylistContents {
        width: parent.width
        height: Math.max(0, parent.height - 35)
        visible: libraryRoot.controller.libraryMode === "playlistItems"
        controller: libraryRoot.controller
    }
    Rectangle {
        id: emptyPlaylistArea
        width: parent.width
        height: parent.height
        z: 50
        visible: controller.libraryMode === "playlistItems" && !controller.playlistsBusy && controller.playlistItems.length === 0
        objectName: "mopidyEmptyPlaylistArea"
        MouseArea {
            id: emptyPlaylistClickArea
            anchors.fill: parent
            enabled: !controller.playlistsBusy && !!controller.playlistUri
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: controller.openPlaylistAddMode()
        }
        color: controller.hoverBackgroundColor(emptyPlaylistHover.containsMouse)
        border.width: controller.hoverBorderWidth(emptyPlaylistHover.containsMouse)
        border.color: controller.hoverBorderColor(emptyPlaylistHover.containsMouse)
        radius: Config.scaledCornerRadius(4)

        Text {
            anchors.fill: parent
            text: "Плейлист пуст"
            color: controller.hoverTextColor(emptyPlaylistHover.containsMouse, Config.textMuted)
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            enabled: false
        }

        HoverHandler {
            id: emptyPlaylistHover
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        }
    }

    Column {
        width: parent.width
        height: Math.max(0, parent.height - 35)
        spacing: 5
        visible: controller.libraryMode === "search"

        Row {
            width: parent.width
            height: 30
            spacing: 5

            TextField {
                id: searchField
                width: parent.width - 42
                height: 30
                text: controller.searchQuery
                color: Config.text
                placeholderText: "Поиск в Mopidy…"
                placeholderTextColor: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(11)
                selectByMouse: true
                background: Rectangle {
                    color: Config.settingsBackground
                    border.color: searchField.activeFocus ? Config.accent : Config.baseColor
                    border.width: (Config.inputBordersEnabled || searchField.activeFocus) ? 1 : 0
                    radius: Config.scaledCornerRadius(Config.settingsUiSize(4))
                }
                onTextChanged: controller.searchQuery = text
                onAccepted: controller.searchLibrary()
            }

            MopidyWidgets.MopidyHoverIcon {
                width: 37
                height: 30
                iconText: controller.searchBusy ? "…" : Config.mopidyRefreshIcon
                accessibleName: "Обновить поиск медиатеки"
                iconSize: Config.mopidyRefreshIconSize
                baseColor: controller.searchBusy ? Config.textMuted : (Config.mopidyRefreshIconColor || Config.mopidyControlIconColor)
                enabledState: !controller.searchBusy
                onClicked: controller.searchLibrary()
            }
        }

        ListView {
            width: parent.width
            height: Math.max(0, parent.height - 35)
            clip: true
            spacing: controller.effectiveQueueRowSpacing
            model: controller.searchResults
            visible: controller.searchResults.length > 0
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                width: parent ? parent.width : 0
                height: controller.effectiveTrackRowHeight
                radius: Config.scaledCornerRadius(4)
                color: controller.hoverBackgroundColor(resultMouse.containsMouse)
                border.width: controller.hoverBorderWidth(resultMouse.containsMouse)
                border.color: controller.hoverBorderColor(resultMouse.containsMouse)

                Item {
                    id: searchResultTextArea
                    x: 5
                    width: Math.max(0, parent.width - 55)
                    height: parent.height
                    readonly property string metadataText: [modelData.artist || "", MopidyPresentation.trackAlbumName(modelData.album, modelData.uri)].filter(function(v) { return !!v }).join(" · ")

                    Primitives.StyledText {
                       styleId: "mopidyTrackFont"
                        id: searchResultTitle
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: Math.max(1, searchResultMetadataMorph.geometryY)
                        text: modelData.name || "Без названия"
                        color: String(Config.mopidyTrackColor || "").trim().length > 0 ? Config.mopidyTrackColor : Config.text
                        font.family: Config.mopidyTrackFont
                        transform: Translate { x: Config.mopidyTrackX; y: Config.mopidyTrackY }
                        font.pixelSize: Config.uiFontSize(controller.mopidyFontSize(Config.mopidyTrackFontSize))
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter

                        SettingsPrimitives.SettingsToolTip {
                            parent: searchResultTitle
                            visible: resultMouse.containsMouse
                            text: modelData.name || "Без названия"
                            delay: 450
                        }
                    }

                    Primitives.MorphGeometry {
                        id: searchResultMetadataMorph
                        width: parent.width
                        clip: true
                        visible: searchResultTextArea.metadataText.length > 0 || normalizedProgress > 0.001
                        fromGeometry: Qt.rect(0, parent.height - 6, parent.width, 0)
                        toGeometry: Qt.rect(0,
                            parent.height - 6 - Math.min(14, Math.max(0, parent.height - 6)),
                            parent.width, Math.min(14, Math.max(0, parent.height - 6)))
                        progress: searchResultTextArea.metadataText.length > 0 ? 1 : 0
                        animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")
                        animationProfile: Config.animationMopidyMorphProfile
                        animationPhase: searchResultTextArea.metadataText.length > 0 ? "enter" : "exit"

                        Primitives.StyledText {
                       styleId: "mopidyArtistFont"
                            anchors.fill: parent
                            text: searchResultTextArea.metadataText
                            color: String(Config.mopidyArtistColor || "").trim().length > 0 ? Config.mopidyArtistColor : Config.textMuted
                            font.family: Config.mopidyArtistFont
                            transform: Translate { x: Config.mopidyArtistX; y: Config.mopidyArtistY }
                            font.pixelSize: Config.uiFontSize(controller.mopidyFontSize(Config.mopidyArtistFontSize))
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                Primitives.StyledText {
                       styleId: "mopidyDurationFont"
                    width: 45
                    anchors.right: parent.right
                    anchors.rightMargin: 1
                    anchors.verticalCenter: parent.verticalCenter
                    text: controller.formatDuration(modelData.duration)
                    color: String(Config.mopidyDurationColor || "").trim().length > 0 ? Config.mopidyDurationColor : controller.hoverTextColor(resultMouse.containsMouse, Config.textMuted)
                    font.family: Config.mopidyDurationFont
                    transform: Translate { x: Config.mopidyDurationX; y: Config.mopidyDurationY }
                    font.pixelSize: Config.uiFontSize(controller.mopidyFontSize(Config.mopidyDurationFontSize))
                    horizontalAlignment: Text.AlignRight
                }

                MouseArea {
                    id: resultMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: function(mouse) {
                        var action = MouseActions.actionForButton(mouse.button,
                            Config.mopidySearchResultMouseLeftAction, Config.mopidySearchResultMouseMiddleAction, Config.mopidySearchResultMouseRightAction)
                        if (action === "add_track")
                            controller.addSearchResult(modelData.uri, modelData.name)
                    }
                }
            }
        }

        Text {
            width: parent.width
            height: Math.max(0, parent.height - 35)
            visible: !controller.searchBusy && controller.searchQuery.trim().length > 0 && controller.searchResults.length === 0
            text: "Ничего не найдено"
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
