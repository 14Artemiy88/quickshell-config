import QtQuick
import QtQuick.Controls
import QtQuick.Window
import "../.."
import "../primitives" as Primitives

Item {
    id: playlistDialogOverlay
    property var controller
    property var returnFocusItem: null
    z: 200
    anchors.fill: parent
    // Keep the overlay and its input shield alive until the full exit transition ends.
    visible: controller.playlistDialogVisible || dialogOverlayMorph.normalizedProgress > 0.001

    onVisibleChanged: {
        if (visible && controller.playlistDialogVisible) {
            if (!returnFocusItem && Window.window)
                returnFocusItem = Window.window.activeFocusItem
            Qt.callLater(function() {
                if (!playlistDialogOverlay.visible || !controller.playlistDialogVisible) return
                // Deletion is destructive, so begin on the safe Cancel action.
                if (controller.playlistDialogMode === "delete") {
                    playlistDialogCancelButton.forceActiveFocus()
                } else {
                    playlistDialogField.forceActiveFocus()
                    if (controller.playlistDialogMode === "rename")
                        playlistDialogField.selectAll()
                }
            })
            return
        }

        if (!visible && returnFocusItem) {
            var target = returnFocusItem
            returnFocusItem = null
            Qt.callLater(function() {
                if (target && target.visible && target.enabled)
                    target.forceActiveFocus()
            })
        }
    }

    Primitives.MorphGeometry {
        id: dialogOverlayMorph
        fromGeometry: Qt.rect(0, 0, parent.width, parent.height)
        toGeometry: fromGeometry
        progress: controller.playlistDialogVisible ? 1 : 0
        animationDuration: Config.animationDurationForProfile(Config.animationMopidyMorphEnabled, Config.animationMopidyMorphProfile, Config.animationMopidyMorphDuration, "appearance")
        animationProfile: Config.animationMopidyMorphProfile
        animationPhase: controller.playlistDialogVisible ? "enter" : "exit"

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.5333333 * dialogOverlayMorph.normalizedProgress)
        }

        MouseArea {
            anchors.fill: parent
            enabled: playlistDialogOverlay.visible
            onClicked: {}
        }

        FocusScope {
            id: dialogPanelHost
            focus: controller.playlistDialogVisible
            Accessible.role: Accessible.Dialog
            Accessible.name: controller.playlistDialogMode === "create" ? "Создать плейлист"
                : (controller.playlistDialogMode === "rename" ? "Переименовать плейлист" : "Удалить плейлист")
            Accessible.description: controller.playlistDialogMode === "delete"
                ? "Подтвердите удаление выбранного плейлиста или отмените действие"
                : "Введите название плейлиста и сохраните изменения или отмените действие"
            width: Math.min(parent.width - 20, 280)
            height: controller.playlistDialogMode === "delete" ? 88 : 104
            anchors.centerIn: parent
            opacity: dialogOverlayMorph.normalizedProgress
            scale: 0.96 + 0.04 * dialogOverlayMorph.normalizedProgress
            transformOrigin: Item.Center
            enabled: controller.playlistDialogVisible

            Rectangle {
                anchors.fill: parent
                radius: Config.scaledCornerRadius(Config.frameRadius)
                color: Config.settingsBackground
                border.width: Config.popupBordersEnabled ? Config.frameBorderWidth : 0
                border.color: Config.baseColor

                Column {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 7

                    Text {
                        width: parent.width
                        height: 18
                        text: controller.playlistDialogMode === "create" ? "Новый плейлист" : (controller.playlistDialogMode === "rename" ? "Переименовать плейлист" : "Удалить плейлист")
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(11)
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    TextField {
                        id: playlistDialogField
                        width: parent.width
                        height: 30
                        visible: controller.playlistDialogMode !== "delete"
                        text: controller.playlistDialogInput
                        color: Config.text
                        placeholderText: "Название"
                        placeholderTextColor: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(11)
                        selectByMouse: true
                        onTextChanged: controller.playlistDialogInput = text
                        onAccepted: controller.submitPlaylistDialog()
                        background: Rectangle {
                            color: Config.settingsBackground
                            border.color: playlistDialogField.activeFocus ? Config.accent : Config.baseColor
                            border.width: (Config.inputBordersEnabled || playlistDialogField.activeFocus) ? 1 : 0
                            radius: Config.scaledCornerRadius(Config.settingsUiSize(4))
                        }
                        Accessible.name: "Название плейлиста"
                        Keys.onPressed: function(event) {
                            if (event.key === Qt.Key_Escape) {
                                event.accepted = true
                                controller.closePlaylistDialog()
                            } else if (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier)) {
                                event.accepted = true
                                playlistDialogConfirmButton.forceActiveFocus()
                            }
                        }
                    }

                    Text {
                        width: parent.width
                        height: 26
                        visible: controller.playlistDialogMode === "delete"
                        text: "Удалить «" + controller.playlistManageTitle + "»?"
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(10)
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        width: parent.width
                        height: 16
                        visible: !!controller.playlistDialogError
                        text: controller.playlistDialogError
                        color: Config.accent
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(9)
                        elide: Text.ElideRight
                    }

                    Row {
                        width: parent.width
                        height: 28
                        spacing: 6

                        Item { width: Math.max(0, parent.width - 118); height: 1 }

                        Primitives.StyledTextButton {
                            id: playlistDialogCancelButton
                            width: 56
                            height: 28
                            text: "Отмена"
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: "Отмена"
                            Accessible.onPressAction: controller.closePlaylistDialog()
                            textColor: Config.text
                            textFontFamily: Config.settingsFont
                            textFontPixelSize: Config.settingsUiSize(9)
                            normalBackground: Config.settingsBackground
                            pressedBackground: hovered && Config.mopidyHoverMode === "background" ? Config.mopidyHoverColor : Config.settingsBackground
                            outlineColor: Config.baseColor
                            hoverMode: Config.mopidyHoverMode
                            hoverColor: Config.mopidyHoverColor
                            cornerRadius: 4
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Escape) {
                                    event.accepted = true
                                    controller.closePlaylistDialog()
                                } else if (controller.playlistDialogMode === "delete"
                                    && event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier)) {
                                    event.accepted = true
                                    playlistDialogConfirmButton.forceActiveFocus()
                                }
                            }
                            onClicked: controller.closePlaylistDialog()
                        }

                        Primitives.StyledTextButton {
                            id: playlistDialogConfirmButton
                            width: 56
                            height: 28
                            text: controller.playlistDialogMode === "create" ? "Создать" : (controller.playlistDialogMode === "rename" ? "Сохранить" : "Удалить")
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: text
                            Accessible.onPressAction: controller.submitPlaylistDialog()
                            textColor: Config.text
                            textFontFamily: Config.settingsFont
                            textFontPixelSize: Config.settingsUiSize(9)
                            normalBackground: Config.settingsBackground
                            pressedBackground: hovered && Config.mopidyHoverMode === "background" ? Config.mopidyHoverColor : Config.settingsBackground
                            outlineColor: Config.accent
                            hoverMode: Config.mopidyHoverMode
                            hoverColor: Config.mopidyHoverColor
                            cornerRadius: 4
                            enabled: !controller.playlistManageBusy
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Escape) {
                                    event.accepted = true
                                    controller.closePlaylistDialog()
                                } else if (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier)) {
                                    event.accepted = true
                                    if (controller.playlistDialogMode === "delete")
                                        playlistDialogCancelButton.forceActiveFocus()
                                    else
                                        playlistDialogField.forceActiveFocus()
                                }
                            }
                            onClicked: controller.submitPlaylistDialog()
                        }
                    }
                }
            }
        }
    }
}
