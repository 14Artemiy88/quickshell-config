import QtQuick
import QtQuick.Layouts
import "../../.."
import "../primitives"
import "../../../js/hotkeys/HotkeyRegistry.js" as HotkeyRegistry
import "../../../js/hotkeys/KdeStatusParser.js" as KdeStatusParser

Column {
    id: root

    property var host: null
    property var settings: Settings
    property string recordingActionId: ""
    property string feedbackText: ""
    property bool feedbackError: false
    property var recordingObservedModifiers: []
    property bool recordingPrimaryKeyPressed: false

    width: parent ? parent.width : 0
    spacing: 8
    visible: host && host.currentPageId === "hotkeys"
    focus: recordingActionId.length > 0

    function currentSequence(actionId) {
        return HotkeyRegistry.sequenceFor(Config.hotkeyBindings, actionId)
    }

    function sequenceLabel(actionId) {
        var sequence = root.currentSequence(actionId)
        return sequence.length > 0 ? sequence : "Не назначено"
    }

    function subTabIndexForAction(actionId) {
        var action = HotkeyRegistry.actionById(actionId)
        var category = action ? String(action.category || "") : ""
        if (category === "Лаунчер") return 0
        if (category === "Окно настроек") return 1
        if (category === "Dashboard") return 2
        if (category === "Питание") return 3
        return -1
    }

    function hasOverride(actionId) {
        var bindings = Config.hotkeyBindings || ({})
        return Object.prototype.hasOwnProperty.call(bindings, String(actionId || ""))
    }

    function backendStatusForAction(actionId) {
        var statuses = root.host ? root.host.hotkeyActionBackendStates : null
        return statuses && statuses[String(actionId || "")]
            ? statuses[String(actionId || "")] : ({ state: "", message: "" })
    }

    function backendStatusColor(state) {
        var tone = KdeStatusParser.presentationTone(state)
        if (tone === "danger") return "#e58a8a"
        if (tone === "warning") return "#d6a34d"
        if (tone === "success") return Config.accent
        return Config.textMuted
    }

    function resetRecordingChord() {
        root.recordingObservedModifiers = []
        root.recordingPrimaryKeyPressed = false
    }

    function beginRecording(actionId) {
        root.recordingActionId = String(actionId || "")
        root.resetRecordingChord()
        root.feedbackText = "Нажми сочетание с основной клавишей (например Meta+Alt+Z) или одновременно удерживай два модификатора и отпусти один (Meta+Alt / Ctrl+Meta). Одиночный модификатор не назначается. Нажми эту же кнопку ещё раз, чтобы отменить запись."
        root.feedbackError = false
        Qt.callLater(function() { if (root.recordingActionId !== "") root.forceActiveFocus(Qt.OtherFocusReason) })
    }

    function toggleRecording(actionId) {
        var wanted = String(actionId || "")
        if (root.recordingActionId === wanted) {
            root.recordingActionId = ""
            root.resetRecordingChord()
            root.feedbackText = "Запись сочетания отменена."
            root.feedbackError = false
            return
        }
        root.beginRecording(wanted)
    }

    function applySequence(actionId, sequence) {
        var result = HotkeyRegistry.setBinding(Config.hotkeyBindings, actionId, sequence)
        if (!result.ok) {
            root.feedbackText = result.error
            root.feedbackError = true
            return false
        }
        Config.hotkeyBindings = result.bindings
        root.settings.save()
        root.recordingActionId = ""
        root.resetRecordingChord()
        root.feedbackText = sequence.length > 0 ? "Сочетание назначено: " + sequence : "Сочетание отключено."
        root.feedbackError = false
        return true
    }

    function resetAction(actionId) {
        Config.hotkeyBindings = HotkeyRegistry.resetBinding(Config.hotkeyBindings, actionId)
        root.settings.save()
        root.recordingActionId = ""
        root.resetRecordingChord()
        root.feedbackText = "Восстановлено сочетание по умолчанию."
        root.feedbackError = false
    }

    function handleCapturedKey(event) {
        if (root.recordingActionId.length === 0) return
        event.accepted = true
        if (event.isAutoRepeat) return

        var modifierName = HotkeyRegistry.modifierNameFromKeyEvent(event.key)
        if (modifierName.length > 0) {
            var observed = root.recordingObservedModifiers.slice()
            if (observed.indexOf(modifierName) < 0) observed.push(modifierName)
            root.recordingObservedModifiers = observed
            return
        }

        root.recordingPrimaryKeyPressed = true
        var sequence = HotkeyRegistry.sequenceFromKeyEvent(event.key, event.modifiers)
        if (sequence.length === 0) {
            root.feedbackText = "Не удалось распознать клавишу. Используй основную клавишу или два одновременно удерживаемых модификатора (Meta+Alt / Ctrl+Meta)."
            root.feedbackError = true
            return
        }
        root.applySequence(root.recordingActionId, sequence)
    }

    function handleCapturedKeyRelease(event) {
        if (root.recordingActionId.length === 0) return
        var modifierName = HotkeyRegistry.modifierNameFromKeyEvent(event.key)
        if (modifierName.length === 0) return
        event.accepted = true
        if (event.isAutoRepeat || root.recordingPrimaryKeyPressed) return

        var sequence = HotkeyRegistry.normalizeModifierSequence(root.recordingObservedModifiers)
        if (sequence.length > 0) {
            root.applySequence(root.recordingActionId, sequence)
            return
        }

        root.resetRecordingChord()
        root.feedbackText = "Для сочетания только из модификаторов удерживай минимум два одновременно, например Meta+Alt или Ctrl+Meta."
        root.feedbackError = true
    }

    Keys.onPressed: function(event) { root.handleCapturedKey(event) }
    Keys.onReleased: function(event) { root.handleCapturedKeyRelease(event) }
    onVisibleChanged: {
        if (!visible) {
            root.recordingActionId = ""
            root.resetRecordingChord()
        }
    }

    Connections {
        target: root.host
        function onCurrentPageSubTabIndexChanged() {
            if (root.recordingActionId.length > 0
                    && root.subTabIndexForAction(root.recordingActionId) !== root.host.currentPageSubTabIndex) {
                root.recordingActionId = ""
                root.resetRecordingChord()
                root.feedbackText = "Запись сочетания отменена при переключении подвкладки."
                root.feedbackError = false
            }
        }
    }

    // Launcher subtab: opening the Launcher has its own independent frame.
    SettingsGroup {
        width: root.width
        showFrame: true
        heading: "Открытие Лаунчера"
        padding: 10
        settingsSearchSubTabIndex: 0
        changeKeys: ({ nested: { hotkeyBindings: ["shell.toggleLauncher"] } })
        visible: root.host && root.host.currentPageSubTabIndex === 0
        contentSpacing: 5

        HotkeyActionRows {
            width: parent.width
            controller: root
            actionIds: ["shell.toggleLauncher"]
        }
    }

    SettingsGroup {
        width: root.width
        showFrame: true
        heading: "Переключение вкладок"
        padding: 10
        settingsSearchSubTabIndex: 0
        changeKeys: ({ nested: { hotkeyBindings: [
            "launcher.tab.1", "launcher.tab.2", "launcher.tab.3", "launcher.tab.4",
            "launcher.tab.5", "launcher.tab.6", "launcher.tab.7", "launcher.tab.8",
            "launcher.tab.9", "launcher.tab.0", "launcher.showApps"
        ] } })
        visible: root.host && root.host.currentPageSubTabIndex === 0
        contentSpacing: 5

        HotkeyActionRows {
            width: parent.width
            controller: root
            actionIds: [
                "launcher.tab.1", "launcher.tab.2", "launcher.tab.3", "launcher.tab.4",
                "launcher.tab.5", "launcher.tab.6", "launcher.tab.7", "launcher.tab.8",
                "launcher.tab.9", "launcher.tab.0", "launcher.showApps"
            ]
        }
        SettingsDescription {
            width: parent.width
            text: "Alt+1…0 переключают вкладки в текущем видимом порядке. Ctrl+0 возвращает к Apps."
        }
    }

    SettingsGroup {
        width: root.width
        showFrame: true
        heading: "Действия поиска"
        padding: 10
        settingsSearchSubTabIndex: 0
        changeKeys: ({ nested: { hotkeyBindings: ["launcher.emoji.toggleFavorite", "launcher.nix.openAddCommand"] } })
        visible: root.host && root.host.currentPageSubTabIndex === 0
        contentSpacing: 5

        HotkeyActionRows {
            width: parent.width
            controller: root
            actionIds: ["launcher.emoji.toggleFavorite", "launcher.nix.openAddCommand"]
        }
        SettingsDescription {
            width: parent.width
            text: "Работают в соответствующей вкладке Лаунчера, когда поле поиска находится в фокусе."
        }
    }

    // Settings-window subtab: keep opening and closing together, as before.
    SettingsGroup {
        width: root.width
        showFrame: true
        heading: "Управление окном"
        padding: 10
        settingsSearchSubTabIndex: 1
        changeKeys: ({ nested: { hotkeyBindings: ["shell.openSettings", "settings.close"] } })
        visible: root.host && root.host.currentPageSubTabIndex === 1
        contentSpacing: 5

        HotkeyActionRows {
            width: parent.width
            controller: root
            actionIds: ["shell.openSettings", "settings.close"]
        }
    }

    SettingsGroup {
        width: root.width
        showFrame: true
        heading: "Поиск и перемещение"
        padding: 10
        settingsSearchSubTabIndex: 1
        changeKeys: ({ nested: { hotkeyBindings: ["settings.search.next", "settings.search.previous", "settings.exitMoveMode"] } })
        visible: root.host && root.host.currentPageSubTabIndex === 1
        contentSpacing: 5

        HotkeyActionRows {
            width: parent.width
            controller: root
            actionIds: ["settings.search.next", "settings.search.previous", "settings.exitMoveMode"]
        }
        SettingsDescription {
            width: parent.width
            text: "F3 и Shift+F3 переходят между совпадениями, когда запрос поиска не пуст."
        }
    }

    // Dashboard subtab: show the panel separately from history navigation.
    SettingsGroup {
        width: root.width
        showFrame: true
        heading: "Открытие панели"
        padding: 10
        settingsSearchSubTabIndex: 2
        changeKeys: ({ nested: { hotkeyBindings: ["shell.openDashboard"] } })
        visible: root.host && root.host.currentPageSubTabIndex === 2
        contentSpacing: 5

        HotkeyActionRows {
            width: parent.width
            controller: root
            actionIds: ["shell.openDashboard"]
        }
    }

    SettingsGroup {
        width: root.width
        showFrame: true
        heading: "История и закрытие"
        padding: 10
        settingsSearchSubTabIndex: 2
        changeKeys: ({ nested: { hotkeyBindings: ["dashboard.openNotificationHistory", "dashboard.backOrClose"] } })
        visible: root.host && root.host.currentPageSubTabIndex === 2
        contentSpacing: 5

        HotkeyActionRows {
            width: parent.width
            controller: root
            actionIds: ["dashboard.openNotificationHistory", "dashboard.backOrClose"]
        }
        SettingsDescription {
            width: parent.width
            text: "Открытие истории доступно, когда модуль Уведомления включён и в истории есть записи. Назад возвращает к панели или закрывает её."
        }
    }

    SettingsGroup {
        width: root.width
        showFrame: true
        heading: "Редактирование карточек"
        padding: 10
        settingsSearchSubTabIndex: 2
        changeKeys: ({ nested: { hotkeyBindings: ["dashboard.toggleCardEditMode"] } })
        visible: root.host && root.host.currentPageSubTabIndex === 2
        contentSpacing: 5

        HotkeyActionRows {
            width: parent.width
            controller: root
            actionIds: ["dashboard.toggleCardEditMode"]
        }
        SettingsDescription {
            width: parent.width
            text: "Переключает режим изменения видимости, размера и порядка карточек, когда открыт основной экран Dashboard."
        }
    }

    SettingsGroup {
        width: root.width
        showFrame: true
        heading: "Не беспокоить"
        padding: 10
        settingsSearchSubTabIndex: 2
        changeKeys: ({ nested: { hotkeyBindings: ["shell.toggleDnd"] } })
        visible: root.host && root.host.currentPageSubTabIndex === 2
        contentSpacing: 5

        HotkeyActionRows {
            width: parent.width
            controller: root
            actionIds: ["shell.toggleDnd"]
        }
        SettingsDescription {
            width: parent.width
            text: "Глобальное переключение режима Не беспокоить. Действие доступно, когда модуль Уведомления включён."
        }
    }

    SettingsGroup {
        width: root.width
        showFrame: true
        heading: "Открытие и закрытие окна"
        padding: 10
        settingsSearchSubTabIndex: 3
        changeKeys: ({ nested: { hotkeyBindings: ["shell.togglePowerWindow", "powerWindow.close"] } })
        visible: root.host && root.host.currentPageSubTabIndex === 3
        contentSpacing: 5

        HotkeyActionRows {
            width: parent.width
            controller: root
            actionIds: ["shell.togglePowerWindow", "powerWindow.close"]
        }
        SettingsDescription {
            width: parent.width
            text: "Глобальное сочетание открывает отдельное окно питания поверх приложений. Параметры доступных действий и порядка кнопок находятся на отдельной странице «Окно питания». Esc закрывает окно, не выполняя системное действие."
        }
    }

    SettingsDescription {
        width: root.width
        text: "В KDE глобальные действия оболочки регистрируются как сочетания и работают поверх других приложений. Под каждым назначенным глобальным действием отображается фактический статус регистрации и локального fallback. Сочетания вкладок Лаунчера действуют, пока Лаунчер открыт. Для Meta+Space сначала освободи это сочетание в Параметры системы → Клавиатура → Комбинации клавиш (обычно KRunner/Plasma Search). Остальные контекстные сочетания работают внутри Quickshell."
    }

    Text {
        width: root.width
        visible: root.host && String(root.host.hotkeyBackendStatus || "").length > 0
        text: root.host ? root.host.hotkeyBackendStatus : ""
        color: root.host ? root.backendStatusColor(root.host.hotkeyBackendStatusState) : Config.textMuted
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(9)
        wrapMode: Text.WordWrap
    }

    Text {
        width: root.width
        visible: root.feedbackText.length > 0
        text: root.feedbackText
        color: root.feedbackError ? "#e58a8a" : Config.accent
        font.family: Config.settingsFontFamily
        font.pixelSize: Config.settingsUiSize(9)
        wrapMode: Text.WordWrap
    }
}
