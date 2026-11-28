import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../.."
import "../primitives"

Column {
    id: root

    property var host
    property var settings: Settings
    property string pendingDeleteProfileName: ""

    function syncProfileComboToActiveProfile() {
        var idx = root.host && root.host.profileController
            ? root.host.profileController.indexOfProfile(String(root.settings.activeProfile || "")) : -1
        profileCombo.currentIndex = idx >= 0 ? idx : -1
    }

    Connections {
        target: root.settings
        function onProfilesRevisionChanged() {
            Qt.callLater(function() {
                root.syncProfileComboToActiveProfile()
                if (root.pendingDeleteProfileName.length > 0
                        && root.host && root.host.profileController
                        && root.host.profileController.indexOfProfile(root.pendingDeleteProfileName) < 0)
                    root.pendingDeleteProfileName = ""
            })
        }
        function onActiveProfileChanged() { Qt.callLater(root.syncProfileComboToActiveProfile) }
    }

    Connections {
        target: root.host
        function onCurrentPageIdChanged() { root.pendingDeleteProfileName = "" }
        function onCurrentPageSubTabIndexChanged() { root.pendingDeleteProfileName = "" }
    }
    property var storagePathEntries: []
    property var storagePathGroups: [
        { title: "Настройки и профили", entryIds: ["settings", "profiles", "settingsBackup", "configDir"] },
        { title: "Календарь", entryIds: ["calendarNotes", "calendarMarks", "dataDir"] },
        { title: "Данные модулей и кэши", entryIds: ["stateDir", "cacheDir", "weatherCache", "mopidyCovers", "launcherHistory"] },
        { title: "Временные данные", entryIds: ["timerRuntimeDir"] }
    ]
    property bool storagePathsLoaded: false
    property string storagePathsError: ""
    property string storagePathEditId: ""
    property string storagePathEditValue: ""
    property var storagePathDrafts: ({})
    property string storagePathApplyMessage: ""
    property bool storagePathApplyError: false

    Component.onCompleted: {
        storagePathsProcess.running = true
        Qt.callLater(root.syncProfileComboToActiveProfile)
    }

    Process {
        id: storagePathsProcess
        command: [Quickshell.shellDir + "/scripts/storage_paths"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(this.text)
                    root.storagePathEntries = Array.isArray(parsed.entries) ? parsed.entries : []
                    root.storagePathsLoaded = true
                    root.storagePathsError = ""
                } catch (e) {
                    root.storagePathsLoaded = true
                    root.storagePathsError = "Не удалось прочитать список путей."
                }
            }
        }
        onExited: function(exitCode) {
            if (exitCode !== 0 && !root.storagePathsLoaded) {
                root.storagePathsLoaded = true
                root.storagePathsError = "Не удалось определить пути (код " + exitCode + ")."
            }
        }
    }

    Process {
        id: storagePathApplyProcess
        command: [
            Quickshell.shellDir + "/scripts/storage_paths",
            "set",
            root.storagePathEditId,
            root.storagePathEditValue
        ]
        running: false
        stdout: StdioCollector { id: storagePathApplyCollector }
        onExited: function(exitCode) {
            var result = {}
            try { result = JSON.parse(storagePathApplyCollector.text) } catch (e) {}
            root.storagePathApplyError = exitCode !== 0 || result.ok !== true
            root.storagePathApplyMessage = String(result.message || ("Операция завершилась с кодом " + exitCode + "."))
            if (!root.storagePathApplyError) {
                var completedId = root.storagePathEditId
                root.clearStoragePathDraft(completedId)
                root.storagePathEditId = ""
                root.storagePathEditValue = ""
                storagePathsProcess.running = true
            }
        }
    }

    function updateStoragePathDraft(id, value) {
        var updated = {}
        var keys = Object.keys(root.storagePathDrafts)
        for (var i = 0; i < keys.length; i++) updated[keys[i]] = root.storagePathDrafts[keys[i]]
        var key = String(id || "")
        var valueText = String(value || "")
        if (valueText.length > 0) updated[key] = valueText
        root.storagePathDrafts = updated
    }

    function clearStoragePathDraft(id) {
        var updated = {}
        var keys = Object.keys(root.storagePathDrafts)
        for (var i = 0; i < keys.length; i++) {
            if (keys[i] !== String(id || "")) updated[keys[i]] = root.storagePathDrafts[keys[i]]
        }
        root.storagePathDrafts = updated
    }

    function requestStoragePathMove(id, path) {
        var candidate = String(path || "")
        if (storagePathApplyProcess.running) return
        if (candidate.trim().length === 0) {
            storagePathApplyError = true
            storagePathApplyMessage = "Укажи новый абсолютный путь к файлу."
            return
        }
        storagePathApplyMessage = ""
        storagePathApplyError = false
        storagePathEditId = String(id || "")
        storagePathEditValue = candidate
        storagePathApplyProcess.running = true
    }

    function copyStoragePath(path) {
        Quickshell.execDetached([Quickshell.shellDir + "/scripts/copy_text", String(path || "")])
    }

    visible: host && host.currentPageId === "general"
    width: parent ? parent.width : 0
    spacing: 10

    SettingsGroup {
                visible: host && host.currentPageId === "general" && host.currentPageSubTabIndex === 0
settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        padding: 8
        contentSpacing: 6

        Text {
                                visible: host.currentPageId === "general" && host.currentPageSubTabIndex === 0
                                text: settings.activeProfile ? "Активный профиль: " + settings.activeProfile : "Активный профиль: по умолчанию"
                                color: Config.textMuted
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.settingsUiSize(10)
                                wrapMode: Text.WordWrap
                                width: parent.width
                            }

                            Row {
                                visible: host.currentPageId === "general" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 30
                                spacing: 8

                                Text {
                                    width: 120
                                    height: 30
                                    text: "Имя профиля"
                                    color: Config.text
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(11)
                                    verticalAlignment: Text.AlignVCenter
                                }

                                SettingsTextField {
                                    id: profileNameField
                                    width: 180
                                    height: 30
                                    placeholderText: "Имя профиля"
                                    text: settings.activeProfile
                                    color: Config.text
                                    selectionColor: Config.accent
                                    selectedTextColor: Config.black
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(11)
                                    activeFocusOnTab: true
                                    background: Rectangle {
                                        color: "transparent"
                                        border.color: profileNameSavedFeedback.running || profileNameSavedFeedback.paused
                                            ? Config.accent
                                            : ((profileNameField.activeFocus || profileNameField.pointerHovered) ? Config.accent : Config.baseColor)
                                        border.width: (Config.inputBordersEnabled || profileNameField.activeFocus) ? 1 : 0
                                        radius: Config.scaledCornerRadius(Config.settingsUiSize(4))
                                    }

                                    SequentialAnimation {
                                        id: profileNameSavedFeedback
                                        PropertyAnimation {
                                            target: profileSavedMark
                                            property: "opacity"
                                            to: 1
                                            duration: Config.animationDuration(90, "appearance")
                                            easing.type: Config.easingType()
                                        }
                                        PauseAnimation { duration: Config.animationDuration(550, "appearance") }
                                        PropertyAnimation {
                                            target: profileSavedMark
                                            property: "opacity"
                                            to: 0
                                            duration: Config.animationDuration(260, "appearance")
                                            easing.type: Config.easingType()
                                        }
                                    }

                                    onAccepted: {
                                        if (host.profileController.saveProfile(text)) {
                                            profileNameField.text = settings.activeProfile
                                            profileNameSavedFeedback.restart()
                                        } else {
                                            var validationError = host.profileController.profileNameError(text)
                                            profileActionFeedback.showMessage(validationError.length > 0
                                                ? validationError : "Не удалось сохранить профиль", true)
                                        }
                                        host.clearSettingsFocus()
                                    }
                                }

                                Text {
                                    id: profileSavedMark
                                    width: 75
                                    height: 28
                                    text: "✓ сохранено"
                                    color: Config.accent
                                    opacity: 0
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(9)
                                    verticalAlignment: Text.AlignVCenter
                                    horizontalAlignment: Text.AlignLeft
                                }
                            }

                            Row {
                                visible: host.currentPageId === "general" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 30
                                spacing: 8

                                Text {
                                    width: 120
                                    height: 30
                                    text: "Активный профиль"
                                    color: Config.text
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(11)
                                    verticalAlignment: Text.AlignVCenter
                                }

                                SettingsComboBox {
                                    id: profileCombo
                                    width: 150
                                    height: 30
                                    model: host && host.profileController ? host.profileController.profileModel : []
                                    textRole: "name"
                                    valueRole: "name"
                                    displayText: currentIndex >= 0 ? currentText : "Профили не созданы"
                                    contentItem: Text {
                                        text: profileCombo.displayText
                                        color: Config.text
                                        font.family: Config.settingsFontFamily
                                        font.pixelSize: Config.settingsUiSize(11)
                                        verticalAlignment: Text.AlignVCenter
                                        leftPadding: 10
                                        elide: Text.ElideRight
                                    }
                                    background: Rectangle {
                                        color: "transparent"
                                        border.color: (profileCombo.activeFocus || profileCombo.pointerHovered) ? Config.accent : Config.baseColor
                                        border.width: (Config.inputBordersEnabled || profileCombo.activeFocus) ? 1 : 0
                                        radius: Config.scaledCornerRadius(Config.frameRadius)
                                    }
                                    currentIndex: -1
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(11)
                                    onItemChosen: root.pendingDeleteProfileName = ""
                                    onActivated: root.pendingDeleteProfileName = ""
                                }

                                SettingsButton {
                                    width: 30
                                    height: 30
                                    text: ""
                                    iconText: "\uf019"
                                    fontSize: 11
                                    enabled: profileCombo.currentIndex >= 0 && profileCombo.currentText.length > 0
                                    onClicked: {
                                        if (host.profileController.loadProfile(profileCombo.currentText))
                                            profileActionFeedback.showMessage("✓ профиль загружен")
                                    }
                                }

                                SettingsResetButton {
                                    width: 30
                                    height: 30
                                    label: ""
                                    iconText: "\uf1f8"
                                    tooltip: "Удалить выбранный профиль"
                                    emphasized: true
                                    emphasizedHoverOnly: true
                                    emphasizedColor: "#660000"
                                    emphasizedHoverColor: "#aa0000"
                                    enabled: profileCombo.currentIndex >= 0 && profileCombo.currentText.length > 0
                                    onClicked: {
                                        root.pendingDeleteProfileName = profileCombo.currentText
                                    }
                                }
                            }

                            Column {
                                visible: host.currentPageId === "general" && host.currentPageSubTabIndex === 0
                                    && root.pendingDeleteProfileName.length > 0
                                width: parent.width
                                spacing: 4

                                Text {
                                    width: parent.width
                                    text: "Удалить профиль «" + root.pendingDeleteProfileName + "»?"
                                    color: Config.textMuted
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(10)
                                    wrapMode: Text.WordWrap
                                }

                                Row {
                                    width: parent.width
                                    height: 28
                                    spacing: 8

                                    SettingsButton {
                                        width: 70
                                        height: 28
                                        text: "Удалить"
                                        fontSize: 10
                                        emphasized: true
                                        accentColor: "#aa0000"
                                        outlineColor: "#aa0000"
                                        textColor: "#ff9999"
                                        fillOnHover: true
                                        hoverBackgroundColor: "#aa0000"
                                        hoverTextColor: Config.black
                                        tooltip: "Подтвердить удаление профиля"
                                        onClicked: {
                                            var deletingName = root.pendingDeleteProfileName
                                            root.pendingDeleteProfileName = ""
                                            if (host.profileController.deleteProfile(deletingName))
                                                profileActionFeedback.showMessage("✓ профиль удалён")
                                            else
                                                profileActionFeedback.showMessage("Профиль уже недоступен", true)
                                        }
                                    }

                                    SettingsButton {
                                        width: 64
                                        height: 28
                                        text: "Отмена"
                                        fontSize: 10
                                        tooltip: "Отменить удаление профиля"
                                        onClicked: root.pendingDeleteProfileName = ""
                                    }
                                }
                            }

                            Item {
                                id: profileActionFeedback
                                visible: host.currentPageId === "general" && host.currentPageSubTabIndex === 0
                                width: parent.width
                                height: 22

                                property string message: ""
                                property bool isError: false

                                function showMessage(value, error) {
                                    message = value
                                    isError = !!error
                                    feedbackAnimation.restart()
                                }

                                Text {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: parent.message
                                    color: parent.isError ? "#ff9999" : Config.accent
                                    opacity: parent.message.length > 0 ? 1 : 0
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(9)
                                }

                                SequentialAnimation {
                                    id: feedbackAnimation
                                    PauseAnimation { duration: 900 }
                                    PropertyAction { target: profileActionFeedback; property: "message"; value: "" }
                                }
                            }


                            Row {
                                visible: host.currentPageId === "general" && host.currentPageSubTabIndex === 0 && host.profileController.canResetScope("all")
                                width: parent.width
                                height: 30
                                spacing: 8
                                Text {
                                    width: parent.width - 38
                                    text: "Сбросить все настройки"
                                    color: Config.textMuted
                                    font.family: Config.settingsFontFamily
                                    font.pixelSize: Config.settingsUiSize(10)
                                    verticalAlignment: Text.AlignVCenter
                                }
                                SettingsResetButton {
                                    enabled: host.profileController.hasActiveProfile
                                    actionAvailable: host.profileController.canResetScope("all")
                                    tooltip: "Сбросить все параметры"
                                    onClicked: settings.resetAllSettings()
                                }
                            }
    }

    SettingsDescription {
        descriptionConditionVisible: host && host.currentPageId === "general" && host.currentPageSubTabIndex === 1
        width: parent.width
        text: "Пути вычисляются автоматически. Перемещать можно settings.json, profiles.json, calendar-notes.json и calendar-marks.json. Файл переносится с проверкой JSON; старый вариант сохраняется как резервная копия. После смены расположения рекомендуется перезапустить Quickshell."
        color: Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(10)
        wrapMode: Text.WordWrap
    }

    Text {
        visible: host && host.currentPageId === "general" && host.currentPageSubTabIndex === 1 && !root.storagePathsLoaded
        width: parent.width
        text: "Определение путей хранения…"
        color: Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(10)
    }

    Text {
        visible: host && host.currentPageId === "general" && host.currentPageSubTabIndex === 1 && root.storagePathsError.length > 0
        width: parent.width
        text: root.storagePathsError
        color: Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(10)
        wrapMode: Text.WordWrap
    }

    Text {
        visible: host && host.currentPageId === "general" && host.currentPageSubTabIndex === 1 && root.storagePathApplyMessage.length > 0
        width: parent.width
        text: root.storagePathApplyMessage
        color: root.storagePathApplyError ? "#e06c75" : Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(10)
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: root.storagePathGroups

        delegate: SettingsGroup {
        settingsSearchSubTabIndex: 1
            id: storagePathsGroup
            required property var modelData
            property var groupEntryIds: modelData.entryIds

            visible: host && host.currentPageId === "general" && host.currentPageSubTabIndex === 1
            width: parent.width
            showFrame: true
            heading: modelData.title
            padding: 8
            contentSpacing: 8

            Repeater {
                model: root.storagePathEntries.filter(function(entry) {
                    return storagePathsGroup.groupEntryIds.indexOf(entry.id) >= 0
                })

                delegate: Column {
                    required property var modelData
                    width: parent.width
                    spacing: 3

                    Row {
                        width: parent.width
                        height: 28
                        spacing: 8

                        Text {
                            width: parent.width - copyButton.width - parent.spacing
                            height: parent.height
                            text: modelData.label
                            color: Config.text
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(11)
                            font.bold: true
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }

                        SettingsButton {
                            id: copyButton
                            width: 82
                            height: 26
                            text: "Копировать"
                            fontSize: 9
                            tooltip: "Копировать путь в буфер обмена"
                            onClicked: root.copyStoragePath(modelData.path)
                        }
                    }

                    TextArea {
                        width: parent.width
                        height: Math.max(20, contentHeight)
                        text: modelData.path
                        readOnly: true
                        selectByMouse: true
                        color: Config.textMuted
                        selectionColor: Config.baseColor
                        selectedTextColor: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(10)
                        wrapMode: TextArea.WrapAnywhere
                        padding: 0
                        background: null
                    }

                    Column {
                        visible: modelData.editable === true
                        width: parent.width
                        spacing: 4

                        Text {
                            width: parent.width
                            text: "Новое расположение (имя файла не меняется)"
                            color: Config.textMuted
                            font.family: Config.settingsFontFamily
                            font.pixelSize: Config.settingsUiSize(9)
                        }

                        Row {
                            width: parent.width
                            height: 30
                            spacing: 8

                            SettingsTextField {
                                id: storagePathTargetField
                                width: parent.width - relocatePathButton.width - parent.spacing
                                height: 30
                                settingsSearchId: "storage-path." + String(modelData.id)
                                settingsSearchLabel: "Новое расположение — " + String(modelData.label || modelData.id)
                                settingsSearchKeywords: "путь хранения каталог файл расположение"
                                text: root.storagePathDrafts[modelData.id] || ""
                                placeholderText: "Абсолютный путь к " + String(modelData.path || "").split("/").pop()
                                selectByMouse: true
                                font.family: Config.settingsFontFamily
                                font.pixelSize: Config.settingsUiSize(10)
                                enabled: !storagePathApplyProcess.running
                                onTextChanged: root.updateStoragePathDraft(modelData.id, text)
                                onAccepted: root.requestStoragePathMove(modelData.id, text)
                            }

                            SettingsButton {
                                id: relocatePathButton
                                width: 94
                                height: 28
                                text: "Перенести"
                                fontSize: 9
                                enabled: !storagePathApplyProcess.running
                                tooltip: "Проверить JSON, скопировать файл и переключить расположение"
                                onClicked: root.requestStoragePathMove(modelData.id, storagePathTargetField.text)
                            }
                        }
                    }

                    Text {
                        visible: String(modelData.description || "").length > 0
                        width: parent.width
                        text: String(modelData.description || "")
                        color: Config.textMuted
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(9)
                        wrapMode: Text.WordWrap
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Config.baseColor
                        opacity: 0.55
                    }
                }
            }
        }
    }


}
