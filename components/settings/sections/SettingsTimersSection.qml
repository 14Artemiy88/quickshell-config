import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"
import "../groups"
import "../../primitives"
import "../../../js/timer/TimerMouseActions.js" as TimerMouseActions

Column {
    id: root
    property var host
    property var settings: Settings
    readonly property var timerMouseActionLabels: TimerMouseActions.actionLabels()
    spacing: 10

    function timerMouseActionIndex(value) {
        var index = TimerMouseActions.actionIndex(value)
        return index >= 0 ? index : 0
    }

    function setTimerMouseAction(propertyName, index) {
        if (["timerMouseLeftAction", "timerMouseMiddleAction", "timerMouseRightAction"].indexOf(String(propertyName)) < 0)
            return
        Config[propertyName] = TimerMouseActions.actionFromIndex(index)
        root.settings.save()
    }

    function timerMouseAdjustStepIndex(value) {
        return TimerMouseActions.adjustStepIndex(value)
    }

    function setTimerMouseAdjustStep(index) {
        Config.timerMouseAdjustStep = TimerMouseActions.adjustStepFromIndex(index)
        root.settings.save()
    }
    width: parent ? parent.width : 0

    function setTimerIconOrder(nextOrder) {
        if (nextOrder !== "timer-left" && nextOrder !== "alarm-left")
            return
        if (nextOrder === Config.timerIconOrder)
            return

        var oldTimerX = Number(Config.timerIconX)
        var oldAlarmX = Number(Config.timerAlarmIconX)
        if (!isFinite(oldTimerX) || !isFinite(oldAlarmX))
            return

        Config.timerIconX = Math.round(oldAlarmX)
        Config.timerAlarmIconX = Math.round(oldTimerX)
        Config.timerIconOrder = nextOrder
        root.settings.save()
    }

    function moveTimerIconOrder(iconId, delta) {
        var order = Config.timerIconOrder === "timer-left"
            ? ["timer", "alarm"]
            : ["alarm", "timer"]
        root.moveTimerIconOrderTo(iconId, order.indexOf(String(iconId)) + Number(delta))
    }

    function moveTimerIconOrderTo(iconId, destination) {
        var order = Config.timerIconOrder === "timer-left"
            ? ["timer", "alarm"]
            : ["alarm", "timer"]
        var index = order.indexOf(String(iconId))
        var target = Number(destination)
        if (index < 0 || !isFinite(target) || Math.floor(target) !== target
                || target < 0 || target >= order.length || target === index)
            return
        var item = order.splice(index, 1)[0]
        order.splice(target, 0, item)
        root.setTimerIconOrder(order[0] === "timer" ? "timer-left" : "alarm-left")
    }

    function timerOptionsActionIconOrderNormalized() {
        var allowed = ["comment", "duration", "refresh", "toggle_pause", "color"]
        var source = Config.timerOptionsActionIconOrder
        var result = []
        if (source instanceof Array) {
            for (var i = 0; i < source.length; ++i) {
                var id = String(source[i] || "")
                if (allowed.indexOf(id) >= 0 && result.indexOf(id) < 0)
                    result.push(id)
            }
        }
        for (var j = 0; j < allowed.length; ++j)
            if (result.indexOf(allowed[j]) < 0) result.push(allowed[j])
        return result
    }

    function timerOptionsActionIconPrefix(iconId) {
        switch (String(iconId)) {
        case "comment": return "timerOptionsComment"
        case "duration": return "timerOptionsDuration"
        case "refresh": return "timerOptionsRefresh"
        case "toggle_pause": return "timerOptionsPause"
        case "color": return "timerOptionsColor"
        default: return "timerOptionsComment"
        }
    }

    function timerOptionsActionIconLabel(iconId) {
        switch (String(iconId)) {
        case "comment": return "Комментарий"
        case "duration": return "Длительность"
        case "refresh": return "Перезапуск"
        case "toggle_pause": return "Пауза"
        case "color": return "Цвет"
        default: return String(iconId)
        }
    }

    function moveTimerOptionsActionIconOrder(iconId, delta) {
        var order = root.timerOptionsActionIconOrderNormalized()
        root.moveTimerOptionsActionIconOrderTo(iconId, order.indexOf(String(iconId)) + Number(delta))
    }

    function moveTimerOptionsActionIconOrderTo(iconId, destination) {
        var order = root.timerOptionsActionIconOrderNormalized()
        var index = order.indexOf(String(iconId))
        var target = Number(destination)
        if (index < 0 || !isFinite(target) || Math.floor(target) !== target
                || target < 0 || target >= order.length || target === index)
            return
        var item = order.splice(index, 1)[0]
        order.splice(target, 0, item)
        Config.timerOptionsActionIconOrder = order
        root.settings.save()
    }
    SettingsGroup {
                visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 0
settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["timerPresetDefaults"] })
        padding: 8
        contentSpacing: 6

        Text {
                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 0
                text: "Минуты кнопок таймера"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
            }

            Column {
                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 0
                width: parent.width
                spacing: 5

                Repeater {
                    model: (root.settings.timerPresetDefaults || []).length
                    delegate: SettingsRow {
                        id: timerPresetRow
                        width: parent.width
                        height: 30
                        spacing: 6
                        controlSpacing: 6
                        label: "Кнопка " + (index + 1)
                        labelWidth: 75
                        labelFontSize: 11
                        labelColor: Config.textMuted

                        SettingsNumberField {
                            id: timerPresetField
                            width: 100
                            height: 30
                            property int presetIndex: index
                            settingsSearchId: "timers.preset." + String(presetIndex + 1)
                            settingsSearchLabel: "Минуты кнопки таймера " + String(presetIndex + 1)
                            settingsSearchKeywords: "таймер кнопка пресет минуты длительность быстрый запуск"
                            value: Number(Settings.timerPresetDefaults[presetIndex] === undefined ? 5 : Settings.timerPresetDefaults[presetIndex])
                            minimum: 0
                            maximum: Infinity
                            step: 1
                            wheelStep: 1
                            compact: true
                            fieldWidth: 100
                            fieldFontSize: 11
                            inputMethodHints: Qt.ImhDigitsOnly
                            valueWriter: function(n) { Settings.setTimerPresetDefault(presetIndex, n) }
                        }

                        SettingsButton {
                            width: 70
                            height: 28
                            text: "Удалить"
                            fontSize: 10
                            radius: 4
                            fillOnHover: false
                            borderOnHover: true
                            backgroundColor: "transparent"
                            hoverBackgroundColor: Config.baseColor
                            textColor: Config.text
                            hoverTextColor: Config.text
                            onClicked: Settings.removeTimerPreset(index)
                        }
                    }
                }

                SettingsButton {
                    width: 151
                    height: 30
                    text: "+ Добавить кнопку"
                    fontSize: 10
                    radius: 4
                    fillOnHover: false
                    borderOnHover: true
                    backgroundColor: "transparent"
                    textColor: Config.text
                    onClicked: root.settings.addTimerPreset(5)
                }
            }
    }


    SettingsGroup {
        visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 0
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        settings: root.settings
        heading: "Действия мыши"
        changeKeys: ({ keys: ["timerMouseLeftAction", "timerMouseMiddleAction", "timerMouseRightAction", "timerMouseAdjustStep"] })
        padding: 8
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Назначь независимое действие каждой кнопке. «Ничего» отключает действие. Колесо мыши продолжает менять время по своему отдельному шагу."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsRow {
            label: "ЛКМ"
            labelWidth: 110
            width: parent.width
            height: 30
            SettingsComboBox {
                id: timerMouseLeftActionBox
                width: 185
                height: 30
                model: root.timerMouseActionLabels
                currentIndex: root.timerMouseActionIndex(Config.timerMouseLeftAction)
                settingsSearchId: "timers.mouse.left"
                settingsSearchLabel: "Действие ЛКМ таймера"
                settingsSearchKeywords: "таймер мышь левая кнопка лкм left click действие ничего опции пауза удалить цвет перезапуск добавить уменьшить время"
                settingsSearchSubTabIndex: 0
                onItemChosen: function(index) { root.setTimerMouseAction("timerMouseLeftAction", index) }
                Connections {
                    target: Config
                    function onTimerMouseLeftActionChanged() {
                        timerMouseLeftActionBox.currentIndex = root.timerMouseActionIndex(Config.timerMouseLeftAction)
                    }
                }
            }
        }

        SettingsRow {
            label: "СКМ"
            labelWidth: 110
            width: parent.width
            height: 30
            SettingsComboBox {
                id: timerMouseMiddleActionBox
                width: 185
                height: 30
                model: root.timerMouseActionLabels
                currentIndex: root.timerMouseActionIndex(Config.timerMouseMiddleAction)
                settingsSearchId: "timers.mouse.middle"
                settingsSearchLabel: "Действие СКМ таймера"
                settingsSearchKeywords: "таймер мышь средняя кнопка скм middle click действие ничего опции пауза удалить цвет перезапуск добавить уменьшить время"
                settingsSearchSubTabIndex: 0
                onItemChosen: function(index) { root.setTimerMouseAction("timerMouseMiddleAction", index) }
                Connections {
                    target: Config
                    function onTimerMouseMiddleActionChanged() {
                        timerMouseMiddleActionBox.currentIndex = root.timerMouseActionIndex(Config.timerMouseMiddleAction)
                    }
                }
            }
        }

        SettingsRow {
            label: "ПКМ"
            labelWidth: 110
            width: parent.width
            height: 30
            SettingsComboBox {
                id: timerMouseRightActionBox
                width: 185
                height: 30
                model: root.timerMouseActionLabels
                currentIndex: root.timerMouseActionIndex(Config.timerMouseRightAction)
                settingsSearchId: "timers.mouse.right"
                settingsSearchLabel: "Действие ПКМ таймера"
                settingsSearchKeywords: "таймер мышь правая кнопка пкм right click действие ничего опции пауза удалить цвет перезапуск добавить уменьшить время"
                settingsSearchSubTabIndex: 0
                onItemChosen: function(index) { root.setTimerMouseAction("timerMouseRightAction", index) }
                Connections {
                    target: Config
                    function onTimerMouseRightActionChanged() {
                        timerMouseRightActionBox.currentIndex = root.timerMouseActionIndex(Config.timerMouseRightAction)
                    }
                }
            }
        }

        SettingsRow {
            label: "Шаг изменения времени"
            labelWidth: 160
            width: parent.width
            height: 30
            visible: TimerMouseActions.usesAdjustStep(Config.timerMouseLeftAction, Config.timerMouseMiddleAction, Config.timerMouseRightAction)
            SettingsComboBox {
                id: timerMouseAdjustStepBox
                width: 135
                height: 30
                model: ["1 минута", "5 минут", "10 минут"]
                currentIndex: root.timerMouseAdjustStepIndex(Config.timerMouseAdjustStep)
                settingsSearchId: "timers.mouse.adjust-step"
                settingsSearchLabel: "Шаг добавления или уменьшения времени"
                settingsSearchKeywords: "таймер шаг увеличить уменьшить добавить вычесть время минута минут"
                settingsSearchSubTabIndex: 0
                onItemChosen: function(index) { root.setTimerMouseAdjustStep(index) }
                Connections {
                    target: Config
                    function onTimerMouseAdjustStepChanged() {
                        timerMouseAdjustStepBox.currentIndex = root.timerMouseAdjustStepIndex(Config.timerMouseAdjustStep)
                    }
                }
            }
        }
    }

    SettingsGroup {
                visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 0
settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        settings: root.settings
        heading: "Случайные цвета таймеров"
        changeKeys: ({ keys: ["timerRandomColorMode", "timerRandomColorMin", "timerRandomColorMax"] })
        padding: 8
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Действие «Случайный цвет» использует этот диапазон. Он также применяется для новых таймеров."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsRow {
            label: "Диапазон"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsComboBox {
                id: timerRandomColorModeBox
                width: 180
                height: 30
                model: ["Полный · чёрный–белый", "Только светлые", "Только тёмные", "Пользовательский"]
                currentIndex: ["full", "light", "dark", "custom"].indexOf(Config.timerRandomColorMode)
                onItemChosen: function(index) {
                    Config.timerRandomColorMode = ["full", "light", "dark", "custom"][index]
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onTimerRandomColorModeChanged() {
                        timerRandomColorModeBox.currentIndex = ["full", "light", "dark", "custom"].indexOf(Config.timerRandomColorMode)
                    }
                }
            }
        }

        MorphGeometry {
            id: timerRandomCustomColorsMorph
            width: parent.width
            enabled: Config.timerRandomColorMode === "custom"
            clip: true
            visible: root.host && root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 0
                && (Config.timerRandomColorMode === "custom" || normalizedProgress > 0.001)
            fromGeometry: Qt.rect(0, 0, parent.width, 0)
            toGeometry: Qt.rect(0, 0, parent.width, timerRandomCustomColorsContent.implicitHeight)
            progress: Config.timerRandomColorMode === "custom" ? 1 : 0
            animationDuration: Config.animationDuration(180, "appearance")
            animationEasing: Config.animationEasingType("ease-out", Config.timerRandomColorMode === "custom" ? "enter" : "exit")

            Column {
                id: timerRandomCustomColorsContent
                width: parent.width
                spacing: 6

                SettingsRow {
                    label: "От"
                    labelWidth: 210
                    width: parent.width
                    height: 30
                    SettingsColorField {
                        value: String(Config.timerRandomColorMin)
                        targetObject: Config
                        targetProperty: "timerRandomColorMin"
                        settingsObject: root.settings
                        saveOnEdit: true
                        allowAlpha: false
                        allowTransparent: false
                        compact: true
                        swatchSize: 24
                        fieldWidth: 120
                    }
                }

                SettingsRow {
                    label: "До"
                    labelWidth: 210
                    width: parent.width
                    height: 30
                    SettingsColorField {
                        value: String(Config.timerRandomColorMax)
                        targetObject: Config
                        targetProperty: "timerRandomColorMax"
                        settingsObject: root.settings
                        saveOnEdit: true
                        allowAlpha: false
                        allowTransparent: false
                        compact: true
                        swatchSize: 24
                        fieldWidth: 120
                    }
                }
            }
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        settings: root.settings
        heading: "Оповещение об окончании"
        changeKeys: ({ keys: ["timerFinishedNotificationMode"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            width: parent.width
            height: 30
            label: "Способ оповещения"
            labelWidth: 210
            SettingsComboBox {
                id: timerFinishedNotificationModeBox
                width: 250
                height: 30
                model: ["Всплывающее окно", "Системное уведомление", "Оба варианта"]
                currentIndex: ["popup", "system", "both"].indexOf(Config.timerFinishedNotificationMode)
                settingsSearchId: "timers.finished.notification-mode"
                settingsSearchLabel: "Способ оповещения об окончании таймера"
                settingsSearchKeywords: "таймер завершение окончание системное уведомление notify popup всплывающее окно"
                contentItem: Text {
                    text: parent.currentText
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(11)
                    verticalAlignment: Text.AlignVCenter
                    leftPadding: 8
                    elide: Text.ElideRight
                }
                onItemChosen: function(index) {
                    Config.timerFinishedNotificationMode = ["popup", "system", "both"][index] || "popup"
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onTimerFinishedNotificationModeChanged() {
                        timerFinishedNotificationModeBox.currentIndex = ["popup", "system", "both"].indexOf(Config.timerFinishedNotificationMode)
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Для системного режима должен быть включён модуль «Уведомления». Оповещение проходит через org.freedesktop.Notifications и использует его DND и историю. Новый режим применяется к следующим завершениям; уже показанные и ожидающие в очереди окна не меняются."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        settings: root.settings
        heading: "Оставшееся время в уведомлении"
        changeKeys: ({ keys: ["timerRemainingNotificationEnabled", "timerRemainingIndicatorStyle", "timerRemainingIndicatorColor", "timerRemainingIndicatorDirection", "timerRemainingBackgroundMode", "timerRemainingBackgroundDirection", "timerRemainingNotificationCompact"] })
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            id: timerRemainingNotificationEnabledCheck
            width: parent.width
            height: 30
            text: "Показывать оставшееся время в системном уведомлении"
            settingsSearchId: "timers-remaining-notification-visible"
            settingsSearchLabel: "Системное уведомление с оставшимся временем таймера"
            settingsSearchKeywords: "таймер уведомление системное оставшееся время countdown progress"
            settingsSearchSubTabIndex: 1
            checked: Config.timerRemainingNotificationEnabled
            onToggled: { Config.timerRemainingNotificationEnabled = checked; root.settings.save() }
            Connections {
                target: Config
                function onTimerRemainingNotificationEnabledChanged() {
                    timerRemainingNotificationEnabledCheck.checked = Config.timerRemainingNotificationEnabled
                }
            }
        }

        SettingsCheckBox {
            id: timerRemainingNotificationCompactCheck
            width: parent.width
            height: 30
            text: "Компактный вид уведомлений таймера"
            settingsSearchId: "timers-remaining-notification-compact"
            settingsSearchSubTabIndex: 1
            settingsSearchLabel: "Компактный вид системных уведомлений таймера"
            settingsSearchKeywords: "таймер уведомления компактный маленький размер отступы"
            checked: Config.timerRemainingNotificationCompact
            onToggled: { Config.timerRemainingNotificationCompact = checked; root.settings.save() }
            Connections {
                target: Config
                function onTimerRemainingNotificationCompactChanged() {
                    timerRemainingNotificationCompactCheck.checked = Config.timerRemainingNotificationCompact
                }
            }
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Вид индикатора"
            labelWidth: 210
            SettingsComboBox {
                id: timerRemainingNotificationStyleBox
                width: 150
                height: 30
                model: ["Полоса", "Рамка", "Фон"]
                currentIndex: ["bar", "border", "background"].indexOf(Config.timerRemainingIndicatorStyle)
                settingsSearchId: "timers-remaining-notification-style"
                settingsSearchSubTabIndex: 1
                settingsSearchLabel: "Вид индикатора оставшегося времени таймера"
                settingsSearchKeywords: "таймер уведомление полоса рамка фон progress border background"
                onItemChosen: function(index) {
                    Config.timerRemainingIndicatorStyle = ["bar", "border", "background"][index] || "bar"
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onTimerRemainingIndicatorStyleChanged() {
                        var styleIndex = ["bar", "border", "background"].indexOf(Config.timerRemainingIndicatorStyle)
                        if (timerRemainingNotificationStyleBox.currentIndex !== styleIndex)
                            timerRemainingNotificationStyleBox.currentIndex = styleIndex
                    }
                }
            }
        }

        SettingsRow {
            visible: Config.timerRemainingIndicatorStyle === "border"
            width: parent.width
            height: 30
            spacing: 8
            label: "Направление рамки"
            labelWidth: 210
            SettingsComboBox {
                width: 190
                height: 30
                model: ["По часовой стрелке", "Против часовой стрелки"]
                currentIndex: Config.timerRemainingIndicatorDirection === "counterclockwise" ? 1 : 0
                settingsSearchId: "timers-remaining-notification-direction"
                settingsSearchSubTabIndex: 1
                settingsSearchLabel: "Направление рамки таймера"
                onItemChosen: function(index) {
                    Config.timerRemainingIndicatorDirection = index === 1 ? "counterclockwise" : "clockwise"
                    root.settings.save()
                }
            }
        }

        SettingsRow {
            visible: Config.timerRemainingIndicatorStyle === "background"
            width: parent.width
            height: 30
            spacing: 8
            label: "Вид фона"
            labelWidth: 210
            SettingsComboBox {
                id: timerRemainingBackgroundModeBox
                width: 190
                height: 30
                model: ["Уменьшение", "Затухание"]
                currentIndex: Config.timerRemainingBackgroundMode === "fade" ? 1 : 0
                settingsSearchId: "timers-remaining-background-mode"
                settingsSearchSubTabIndex: 1
                settingsSearchLabel: "Способ изменения фонового индикатора таймера"
                settingsSearchKeywords: "таймер фон уменьшение заливка затухание прозрачность как OSD"
                onItemChosen: function(index) {
                    Config.timerRemainingBackgroundMode = index === 1 ? "fade" : "shrink"
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onTimerRemainingBackgroundModeChanged() {
                        timerRemainingBackgroundModeBox.currentIndex = Config.timerRemainingBackgroundMode === "fade" ? 1 : 0
                    }
                }
            }
        }

        SettingsRow {
            visible: Config.timerRemainingIndicatorStyle === "background" && Config.timerRemainingBackgroundMode === "shrink"
            width: parent.width
            height: 30
            spacing: 8
            label: "Направление фона"
            labelWidth: 210
            SettingsComboBox {
                id: timerRemainingBackgroundDirectionBox
                width: 190
                height: 30
                model: ["Слева направо", "Справа налево", "Сверху вниз", "Снизу вверх"]
                currentIndex: ["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(Config.timerRemainingBackgroundDirection)
                settingsSearchId: "timers-remaining-background-direction"
                settingsSearchSubTabIndex: 1
                settingsSearchLabel: "Направление уменьшения фонового индикатора таймера"
                settingsSearchKeywords: "таймер фон направление слева справа сверху снизу"
                onItemChosen: function(index) {
                    Config.timerRemainingBackgroundDirection = ["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"][index] || "left-to-right"
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onTimerRemainingBackgroundDirectionChanged() {
                        timerRemainingBackgroundDirectionBox.currentIndex = ["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(Config.timerRemainingBackgroundDirection)
                    }
                }
            }
        }

        SettingsColorField {
            width: parent.width
            label: "Цвет индикатора"
            value: String(Config.timerRemainingIndicatorColor || Config.accent)
            allowAlpha: false
            allowTransparent: false
            labelWidth: 210
            fieldWidth: 120
            settingsSearchId: "timers-remaining-notification-color"
            settingsSearchSubTabIndex: 1
            settingsSearchLabel: "Цвет индикатора оставшегося времени таймера"
            settingsSearchKeywords: "таймер уведомление цвет акцент полоска рамка"
            onValueEdited: value => { Config.timerRemainingIndicatorColor = value; root.settings.save() }
        }

        SettingsDescription {
            width: parent.width
            text: "Для каждого активного таймера создаётся отдельное системное уведомление со своим индикатором и временем. При завершении или удалении таймера его уведомление закрывается. Не зависит от включения виджета «Уведомления»."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
                visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["timerFinishedBackgroundColor", "timerFinishedBackgroundUsesTimerColor", "timerFinishedBorderUsesTimerColor", "timerFinishedImageEnabled", "timerFinishedImageMargin", "timerFinishedImagePath", "timerFinishedImageWidth", "timerFinishedTitleAlignment", "timerFinishedTitleColor", "timerFinishedTitleTextColor", "timerFinishedTitleTextX", "timerFinishedTitleTextY", "timerFinishedTitleFont", "timerFinishedTitleFontSize", "timerFinishedTitleUsesTimerColor"] })
        padding: 8
        contentSpacing: 6

            Text {
                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 1
                text: "Оформление и показ"
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
            }


            Row {
                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 1
                width: parent.width
                height: 30
                spacing: 8
                SettingsCheckBox {
                    width: 210
                    height: 30
                    text: "Показывать изображение"
                    checked: Config.timerFinishedImageEnabled
                    onToggled: { Config.timerFinishedImageEnabled = checked; root.settings.save() }
                }
            }

            SettingsRow {
                label: "Путь к изображению"
                labelWidth: 210
                labelElide: Text.ElideRight

                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 1
                width: parent.width
                height: 30
                spacing: 8
                SettingsTextField {
                    id: timerFinishedImagePathField
                    width: 250
                    height: 30
                    enabled: Config.timerFinishedImageEnabled
                    opacity: enabled ? 1 : 0.55
                    text: Config.timerFinishedImagePath
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(10)
                    activeFocusOnTab: true
                    background: Rectangle { color: "transparent"; border.color: (timerFinishedImagePathField.activeFocus || timerFinishedImagePathField.pointerHovered) ? Config.accent : Config.baseColor; border.width: (Config.inputBordersEnabled || timerFinishedImagePathField.activeFocus) ? 1 : 0; radius: Config.scaledCornerRadius(Config.settingsUiSize(4)) }
                    onEditingFinished: { Config.timerFinishedImagePath = text.trim(); root.settings.save() }
                    Connections { target: Config; function onTimerFinishedImagePathChanged() { timerFinishedImagePathField.text = Config.timerFinishedImagePath } }
                }
            }

        MorphGeometry {
            id: timerFinishedImageOptionsMorph
            width: parent.width
            enabled: Config.timerFinishedImageEnabled
            clip: true
            visible: Config.timerFinishedImageEnabled || normalizedProgress > 0.001
            fromGeometry: Qt.rect(0, 0, parent.width, 0)
            toGeometry: Qt.rect(0, 0, parent.width, timerFinishedImageOptionsContent.implicitHeight)
            progress: Config.timerFinishedImageEnabled ? 1 : 0
            animationDuration: Config.animationDuration(180, "appearance")
            animationEasing: Config.animationEasingType("ease-out", Config.timerFinishedImageEnabled ? "enter" : "exit")

            Column {
                id: timerFinishedImageOptionsContent
                width: parent.width
                spacing: 6

            SettingsRow {
                label: "Ширина изображения"
                labelWidth: 210

                width: parent.width
                height: 30
                spacing: 8
                SettingsNumberField {
            id: timerFinishedImageWidthField
            width: 100
            height: 30
            value: Config.timerFinishedImageWidth
            minimum: 50
            maximum: 1200
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 100
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "timerFinishedImageWidth"
            settingsObject: root.settings
            saveOnEdit: true
        }
            }

            SettingsRow {
                label: "Отступ изображения"
                labelWidth: 210
                labelElide: Text.ElideRight

                width: parent.width
                height: 30
                spacing: 8
                SettingsNumberField {
                    id: timerFinishedImageMarginField
                    width: 100
                    height: 30
                    value: Config.timerFinishedImageMargin
                    minimum: 0
                    maximum: 100
                    step: 1
                    wheelStep: 1
                    compact: true
                    fieldWidth: 100
                    fieldFontSize: 11
                    inputMethodHints: Qt.ImhDigitsOnly
                    valueWriter: function(n) {
                        Config.timerFinishedImageMargin = n
                    }
                    settingsObject: root.settings
                    saveOnEdit: true
                }
            }

            SettingsRow {
                label: "Цвет заголовка"
                labelWidth: 210
                labelElide: Text.ElideRight

                width: parent.width
                height: 30
                spacing: 8
                SettingsComboBox {
                    id: timerFinishedTitleColorModeBox
                    width: 250
                    height: 30
                    model: ["Свой цвет", "Цвет таймера"]
                    currentIndex: String(Config.timerFinishedTitleTextColor || "").trim().length > 0 ? 0 : 1
                    settingsSearchId: "timer-finished-title-color-mode"
                    settingsSearchLabel: "Цвет заголовка"
                    settingsSearchKeywords: "таймер завершение заголовок цвет свой цвет таймера finished title color"
                    settingsSearchSubTabIndex: 1
                    contentItem: Text { text: parent.currentText; color: Config.text; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(11); verticalAlignment: Text.AlignVCenter; leftPadding: 8; elide: Text.ElideRight }
                    onItemChosen: function(index) {
                        if (index === 0) {
                            if (String(Config.timerFinishedTitleTextColor || "").trim().length === 0) {
                                var customTitleColor = String(Config.timerFinishedTitleColor || Config.text || "#ffffff")
                                Config.timerFinishedTitleTextColor = customTitleColor
                            }
                            Config.timerFinishedTitleUsesTimerColor = false
                            Config.timerFinishedTitleColor = String(Config.timerFinishedTitleTextColor || Config.timerFinishedTitleColor)
                        } else {
                            Config.timerFinishedTitleUsesTimerColor = true
                            Config.timerFinishedTitleTextColor = ""
                        }
                        root.settings.save()
                    }
                    Connections {
                        target: Config
                        function onTimerFinishedTitleTextColorChanged() {
                            timerFinishedTitleColorModeBox.currentIndex = String(Config.timerFinishedTitleTextColor || "").trim().length > 0 ? 0 : 1
                        }
                    }
                }
            }

            SettingsTextGroup {
                width: parent.width
                settings: root.settings
                heading: "Оформление текста заголовка"
                changeKeys: ({ keys: ["timerFinishedTitleFont", "timerFinishedTitleFontSize", "timerFinishedTitleTextColor", "timerFinishedTitleTextX", "timerFinishedTitleTextY", "timerFinishedTitleUsesTimerColor", "timerFinishedTitleColor"] })

                SettingsTextStyleEditor {
                    width: parent.width
                    targetObject: Config
                    settingsObject: root.settings
                    sectionLabel: "Заголовок"
                    fontFamilyProperty: "timerFinishedTitleFont"
                    fontSizeProperty: "timerFinishedTitleFontSize"
                    colorProperty: "timerFinishedTitleTextColor"
                    offsetXProperty: "timerFinishedTitleTextX"
                    offsetYProperty: "timerFinishedTitleTextY"
                    colorFallback: Config.text
                    fontSizeMinimum: 8
                    fontSizeMaximum: 72
                    colorAllowAlpha: true
                    colorValueEditedHandler: function(value) {
                        Config.timerFinishedTitleUsesTimerColor = false
                        Config.timerFinishedTitleColor = String(value)
                    }
                    searchPrefix: "timer-finished-title-text"
                    searchKeywords: "таймер завершение заголовок надпись finished title"
                    showColumnHeaders: true
                }
            }

            SettingsRow {
                label: "Расположение заголовка"
                labelWidth: 210
                labelElide: Text.ElideRight

                width: parent.width; height: 30; spacing: 8
                SettingsComboBox {
                    id: timerFinishedTitleAlignmentBox
                    width: 250; height: 30
                    model: ["Слева", "По центру", "Справа"]
                    currentIndex: Config.timerFinishedTitleAlignment
                    contentItem: Text { text: parent.currentText; color: Config.text; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(11); verticalAlignment: Text.AlignVCenter; leftPadding: 8; elide: Text.ElideRight }
                    onItemChosen: function(index) { Config.timerFinishedTitleAlignment = index; root.settings.save() }
                    Connections { target: Config; function onTimerFinishedTitleAlignmentChanged() { timerFinishedTitleAlignmentBox.currentIndex = Config.timerFinishedTitleAlignment } }
                }
            }

            }
        }

            SettingsRow {
                label: "Цвет рамки окна"
                labelWidth: 210

                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 1
                width: parent.width
                height: 30
                spacing: 8
                SettingsComboBox {
                    id: timerFinishedBorderColorBox
                    width: 250
                    height: 30
                    model: ["Цвет таймера", "Общие рамки"]
                    currentIndex: Config.timerFinishedBorderUsesTimerColor ? 0 : 1
                    contentItem: Text { text: parent.currentText; color: Config.text; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(11); verticalAlignment: Text.AlignVCenter; leftPadding: 8; elide: Text.ElideRight }
                    onItemChosen: function(index) { Config.timerFinishedBorderUsesTimerColor = index === 0; root.settings.save() }
                    Connections { target: Config; function onTimerFinishedBorderUsesTimerColorChanged() { timerFinishedBorderColorBox.currentIndex = Config.timerFinishedBorderUsesTimerColor ? 0 : 1 } }
                }
            }

            SettingsRow {
                label: "Фон окна"
                labelWidth: 210

                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 1
                width: parent.width
                height: 30
                spacing: 8
                SettingsComboBox {
                    id: timerFinishedBackgroundModeBox
                    width: 250
                    height: 30
                    model: ["Свой цвет", "Цвет таймера"]
                    currentIndex: Config.timerFinishedBackgroundUsesTimerColor ? 1 : 0
                    contentItem: Text { text: parent.currentText; color: Config.text; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(11); verticalAlignment: Text.AlignVCenter; leftPadding: 8; elide: Text.ElideRight }
                    onItemChosen: function(index) { Config.timerFinishedBackgroundUsesTimerColor = index === 1; root.settings.save() }
                    Connections { target: Config; function onTimerFinishedBackgroundUsesTimerColorChanged() { timerFinishedBackgroundModeBox.currentIndex = Config.timerFinishedBackgroundUsesTimerColor ? 1 : 0 } }
                }
            }

            MorphGeometry {
                id: timerFinishedBackgroundColorMorph
                width: parent.width
                enabled: !Config.timerFinishedBackgroundUsesTimerColor
                clip: true
                visible: !Config.timerFinishedBackgroundUsesTimerColor || normalizedProgress > 0.001
                fromGeometry: Qt.rect(0, 0, parent.width, 0)
                toGeometry: Qt.rect(0, 0, parent.width, 30)
                progress: !Config.timerFinishedBackgroundUsesTimerColor ? 1 : 0
                animationDuration: Config.animationDuration(180, "appearance")
                animationEasing: Config.animationEasingType("ease-out", !Config.timerFinishedBackgroundUsesTimerColor ? "enter" : "exit")

                SettingsRow {
                label: "Свой цвет фона"
                labelWidth: 210

                    width: parent.width
                    height: 30
                    spacing: 8
                    SettingsColorField {
                        id: timerFinishedBackgroundColorField
                        width: 140
                        height: 30
                        value: Config.timerFinishedBackgroundColor
                        targetObject: Config
                        targetProperty: "timerFinishedBackgroundColor"
                        settingsObject: root.settings
                        saveOnEdit: true
                        allowAlpha: true
                        allowTransparent: true
                        compact: true
                        fieldWidth: 108
                        swatchSize: 24
                    }
                }
            }
    }

    SettingsGroup {
        id: timerIconOrderSettingsGroup
                visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 2
settingsSearchSubTabIndex: 2
        width: parent.width
        showFrame: true
        heading: "Иконки таймера и будильника"
        changeKeys: ({ keys: ["timerAlarmIcon", "timerAlarmIconEnabled", "timerAlarmIconSize", "timerAlarmIconX", "timerAlarmIconY", "timerAlarmIconColor", "timerIcon", "timerIconEnabled", "timerIconSize", "timerIconX", "timerIconY", "timerIconColor"] })
        padding: 8
        contentSpacing: 6

            Column {
                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 2
                width: parent.width
                spacing: 4

                Row {
                    width: parent.width
                    height: 18
                    spacing: 6
                    Item { width: 110; height: 18 }
                    Text { width: 58; text: "Иконка"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                    Text { width: 58; text: "Размер"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                    Text { width: 104; text: "Цвет"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                    Text { width: 58; text: "X"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                    Text { width: 58; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                    Text { width: 30; text: "Вкл."; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
                    Item { width: 26; height: 18 }
                }

                Repeater {
                    id: timerIconOrderRepeater
                    model: Config.timerIconOrder === "timer-left" ? ["timer", "alarm"] : ["alarm", "timer"]
                    delegate: Row {
                        id: timerIconOrderRow
                        Behavior on y { NumberAnimation { duration: Config.animationDuration(190, "appearance"); easing.type: Easing.OutCubic } }
                        property Item reorderTargetItem: timerIconOrderRow
                        width: parent.width
                        height: 30
                        spacing: 6

                        SettingsIconStyleEditor {
                            width: parent.width - 32
                            sectionLabel: modelData === "alarm" ? "Будильник" : "Таймер"
                            iconProperty: modelData === "timer" ? "timerIcon" : "timerAlarmIcon"
                            sizeProperty: modelData === "timer" ? "timerIconSize" : "timerAlarmIconSize"
                            colorProperty: modelData === "timer" ? "timerIconColor" : "timerAlarmIconColor"
                            offsetXProperty: modelData === "timer" ? "timerIconX" : "timerAlarmIconX"
                            offsetYProperty: modelData === "timer" ? "timerIconY" : "timerAlarmIconY"
                            enabledProperty: modelData === "timer" ? "timerIconEnabled" : "timerAlarmIconEnabled"
                            iconFallback: modelData === "timer" ? "󰁫" : "󰀠"
                            targetObject: Config
                            settingsObject: root.settings
                            labelWidth: 110
                            enabledWidth: 30
                            iconWidth: 58
                            sizeWidth: 58
                            offsetWidth: 58
                            colorFallback: Config.text
                            sizeMinimum: 8
                            sizeMaximum: 64
                            offsetMinimum: -100
                            offsetMaximum: 100
                            searchPrefix: "timers.icon." + String(modelData)
                            searchKeywords: "таймер будильник иконка символ glyph размер цвет положение"
                        }
                        DragReorderHandle {
                            width: 26
                            height: 26
                            listRepeater: timerIconOrderRepeater
                            dropIndicatorHost: timerIconOrderSettingsGroup
                            itemIndex: index
                            accessibleLabel: modelData === "alarm" ? "будильник" : "таймер"
                            onReorderRequested: function(fromIndex, toIndex) {
                                root.moveTimerIconOrderTo(modelData, toIndex)
                            }
                        }
                    }
                }
            }
    }

    SettingsTextGroup {
        visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 3
        settingsSearchSubTabIndex: 3
        width: parent.width
        settings: root.settings
        heading: "Оформление текста таймеров"
        changeKeys: ({ keys: ["timerElapsedFont", "timerElapsedFontSize", "timerElapsedColor", "timerElapsedX", "timerElapsedY", "timerCommentFont", "timerCommentFontSize", "timerCommentColor", "timerCommentX", "timerCommentY"] })

        SettingsTextStyleEditor {
            width: parent.width
            targetObject: Config
            settingsObject: root.settings
            sectionLabel: "Отсчёт"
            fontFamilyProperty: "timerElapsedFont"
            fontSizeProperty: "timerElapsedFontSize"
            colorProperty: "timerElapsedColor"
            offsetXProperty: "timerElapsedX"
            offsetYProperty: "timerElapsedY"
            colorFallback: Config.text
            fontSizeMinimum: 8
            fontSizeMaximum: 60
            searchPrefix: "timer-elapsed-text"
            searchKeywords: "таймер время отсчёт countdown"
            showColumnHeaders: true
        }
        SettingsTextStyleEditor {
            width: parent.width
            targetObject: Config
            settingsObject: root.settings
            sectionLabel: "Комментарий"
            fontFamilyProperty: "timerCommentFont"
            fontSizeProperty: "timerCommentFontSize"
            colorProperty: "timerCommentColor"
            offsetXProperty: "timerCommentX"
            offsetYProperty: "timerCommentY"
            colorFallback: Config.text
            fontPlaceholderText: "Pixel LCD7"
            fontSizeMinimum: 6
            fontSizeMaximum: 48
            searchPrefix: "timer-comment-text"
            searchKeywords: "таймер комментарий подпись timer comment"
        }
    }

    SettingsGroup {
                visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 3
settingsSearchSubTabIndex: 3
        width: parent.width
        showFrame: true
        changeKeys: ({ keys: ["timerCommentAlignFurthest", "timerCommentGap", "timerCommentMaxLength", "timerCommentWidth", "timerMinHeight", "timerRowRightMargin", "timerRowSpacing", "timerRowTopMargin", "timerWheelStep"] })
        padding: 8
        contentSpacing: 6

            SettingsRow {
                label: "Минимальная высота блока таймеров"
                labelWidth: 210
                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 3
                width: parent.width
                height: 30
                SettingsNumberField {
                    compact: true
                    fieldWidth: 100
                    value: Config.timerMinHeight
                    minimum: 30
                    maximum: 1000
                    step: 1
                    onValueEdited: function(value) {
                        Config.timerMinHeight = value
                        root.settings.save()
                    }
                }
            }
            SettingsRow {
                label: "Шаг колеса таймера"
                labelWidth: 210
                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 3
                width: parent.width
                height: 30
                SettingsNumberField {
                    compact: true
                    fieldWidth: 100
                    value: Config.timerWheelStep
                    minimum: 1
                    maximum: 60
                    step: 1
                    onValueEdited: function(value) {
                        Config.timerWheelStep = value
                        root.settings.save()
                    }
                }
            }
            SettingsRow {
            label: "Комментарий"
            labelWidth: 210
                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 3
                width: parent.width
                height: 30
                spacing: 8
            controlSpacing: 8
                                SettingsNumberField {
            id: timerCommentWidthField
            width: 58
            height: 30
            value: Config.timerCommentWidth
            minimum: 40
            maximum: 300
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 58
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "timerCommentWidth"
            settingsObject: root.settings
            saveOnEdit: true
        }
                SettingsNumberField {
            id: timerCommentMaxLengthField
            width: 58
            height: 30
            value: Config.timerCommentMaxLength
            minimum: 1
            maximum: 30
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 58
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "timerCommentMaxLength"
            settingsObject: root.settings
            saveOnEdit: true
        }
                SettingsNumberField {
            id: timerCommentGapField
            width: 58
            height: 30
            value: Config.timerCommentGap
            minimum: 0
            maximum: 40
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 58
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "timerCommentGap"
            settingsObject: root.settings
            saveOnEdit: true
        }
            }
            Row {
                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 3
                width: parent.width
                height: 30
                SettingsCheckBox {
                    width: parent.width
                    height: 30
                    text: "Выравнивать комментарии по самому длинному таймеру"
                    checked: Config.timerCommentAlignFurthest
                    onToggled: { Config.timerCommentAlignFurthest = checked; root.settings.save() }
                }
            }
            Row {
                visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 3
                width: parent.width
                height: 24
                spacing: 8
                Item { width: 210; height: 24 }
                Text { width: 58; text: "Между"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                Text { width: 58; text: "Сверху"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                Text { width: 58; text: "Справа"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            }
                    SettingsRow {
            label: "Таймеры"
            labelWidth: 210
                        visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 3
                        width: parent.width
                        height: 30
                        spacing: 8
            controlSpacing: 8
                                                SettingsNumberField {
            id: timerRowSpacingField
            width: 58
            height: 30
            value: Config.timerRowSpacing
            minimum: 0
            maximum: 50
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 58
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "timerRowSpacing"
            settingsObject: root.settings
            saveOnEdit: true
        }
                        SettingsNumberField {
            id: timerRowTopField
            width: 58
            height: 30
            value: Config.timerRowTopMargin
            minimum: 0
            maximum: 50
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 58
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "timerRowTopMargin"
            settingsObject: root.settings
            saveOnEdit: true
        }
                        SettingsNumberField {
            id: timerRowRightField
            width: 58
            height: 30
            value: Config.timerRowRightMargin
            minimum: 0
            maximum: 50
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 58
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "timerRowRightMargin"
            settingsObject: root.settings
            saveOnEdit: true
        }
                    }
    }
    SettingsAnimationGroup {
        visible: root.host && root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 4
        settings: root.settings
        heading: "Внутренние переходы таймера"
        changeKeys: ({ keys: ["animationTimerMorphDuration", "animationTimerMorphProfile"] })
        duration: Config.animationTimerMorphDuration
        durationLabel: "Добавление/удаление строк (мс)"
        profile: Config.animationTimerMorphProfile

        onDurationEdited: function(value) {
            Config.animationTimerMorphDuration = value
            root.settings.save()
        }
        onProfileEdited: function(value) {
            // Legacy compatibility flag is no longer exposed in the UI.
            // Keep it enabled so the selected profile is the sole control.
            Config.animationTimerMorphEnabled = true
            Config.animationTimerMorphProfile = value
            root.settings.save()
        }

        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: "Профиль управляет появлением и удалением строк, морфингом иконок таймера/будильника и показом кнопок пресетов. Длительность выше относится к строкам; интервалы и стиль кнопок настраиваются ниже. Окно опций имеет отдельные параметры."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
        }
    }

    SettingsGroup {
                visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 4
settingsSearchSubTabIndex: 4
        width: parent.width
        showFrame: true
        heading: "Анимация кнопок таймера"
        changeKeys: ({ keys: ["animationTimerVisibilityStyle", "animationTimerVisibilityProfile", "timerButtonFadeDuration", "timerButtonIconFadeDuration", "timerButtonSlideDuration"] })
        padding: 8
        contentSpacing: 6


        SettingsRow {
            label: "Стиль появления кнопок"
            labelWidth: 210
            visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 4
            width: parent.width
            height: 30
            spacing: 8
                        SettingsComboBox {
                id: timerWidgetVisibilityBox
                width: 180
                height: 30
                property var values: ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
                model: ["Нет", "Плавное затухание", "Слева", "Справа", "Сверху", "Снизу"]
                currentIndex: Math.max(0, values.indexOf(Config.animationTimerVisibilityStyle))
                onItemChosen: function(index) { Config.animationTimerVisibilityStyle = values[index]; root.settings.save() }
                Connections {
                    target: Config
                    function onAnimationTimerVisibilityStyleChanged() { timerWidgetVisibilityBox.currentIndex = Math.max(0, timerWidgetVisibilityBox.values.indexOf(Config.animationTimerVisibilityStyle)) }
                }
                background: Rectangle { color: "transparent"; border.color: (timerWidgetVisibilityBox.activeFocus || timerWidgetVisibilityBox.pointerHovered) ? Config.accent : Config.baseColor; border.width: (Config.inputBordersEnabled || timerWidgetVisibilityBox.activeFocus) ? 1 : 0; radius: Config.scaledCornerRadius(Config.settingsUiSize(4)) }
                contentItem: Text { text: timerWidgetVisibilityBox.currentText; color: Config.text; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(11); verticalAlignment: Text.AlignVCenter; leftPadding: 8 }
            }
        }

                    SettingsAnimationCurveControl {
            profile: Config.animationTimerVisibilityProfile
            searchId: "timer-visibility-animation-curve"
            searchLabel: "CSS-кривая появления кнопок таймера"
            searchKeywords: "таймер пресеты будильник кнопки появление закрытие bezier"
            onProfileEdited: function(value) {
                Config.animationTimerVisibilityProfile = value
                root.settings.save()
            }
        }

        SettingsRow {
            label: "Затухание кнопок (мс)"
            labelWidth: 210
            width: parent.width
            height: visible ? 30 : 0
            spacing: 8
                        visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 4
                                                SettingsNumberField {
            id: timerFadeField
            width: 100
            height: 30
            value: Config.timerButtonFadeDuration
            minimum: 0
            maximum: 5000
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 100
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "timerButtonFadeDuration"
            settingsObject: root.settings
            saveOnEdit: true
        }
                    }
                    SettingsRow {
            label: "Сдвиг кнопок (мс)"
            labelWidth: 210
            width: parent.width
            height: visible ? 30 : 0
            spacing: 8
                        visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 4
                                                SettingsNumberField {
            id: timerSlideField
            width: 100
            height: 30
            value: Config.timerButtonSlideDuration
            minimum: 0
            maximum: 5000
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 100
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "timerButtonSlideDuration"
            settingsObject: root.settings
            saveOnEdit: true
        }
                    }
                    SettingsRow {
            label: "Появление/исчезновение иконок (мс)"
            labelWidth: 210
            labelElide: Text.ElideRight
            width: parent.width
            height: visible ? 30 : 0
            spacing: 8
                        visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 4
                                                SettingsNumberField {
            id: timerIconFadeField
            width: 100
            height: 30
            value: Config.timerButtonIconFadeDuration
            minimum: 0
            maximum: 5000
            step: 1
            wheelStep: 1
            decimals: 0
            compact: true
            fieldWidth: 100
            fieldFontSize: 11
            inputMethodHints: Qt.ImhDigitsOnly
            targetObject: Config
            targetProperty: "timerButtonIconFadeDuration"
            settingsObject: root.settings
            saveOnEdit: true
        }
                    }
    }

    SettingsGroup {
                visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 5
settingsSearchSubTabIndex: 5
        width: parent.width
        showFrame: true
        heading: "Анимация окна опций"
        changeKeys: ({ keys: ["animationTimerOptionsDuration", "animationTimerOptionsVisibilityStyle", "animationTimerOptionsVisibilityProfile"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            label: "Стиль"
            labelWidth: 210
            visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 5
            width: parent.width
            height: 30
            spacing: 8
                        SettingsComboBox {
                id: animationTimerVisibilityBox
                width: 180
                height: 30
                property var values: ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
                model: ["Нет", "Плавное затухание", "Слева", "Справа", "Сверху", "Снизу"]
                currentIndex: Math.max(0, values.indexOf(Config.animationTimerOptionsVisibilityStyle))
                onItemChosen: function(index) { Config.animationTimerOptionsVisibilityStyle = values[index]; settings.save() }
                Connections {
                    target: Config
                    function onAnimationTimerOptionsVisibilityStyleChanged() { animationTimerVisibilityBox.currentIndex = Math.max(0, animationTimerVisibilityBox.values.indexOf(Config.animationTimerOptionsVisibilityStyle)) }
                }
                background: Rectangle { color: "transparent"; border.color: (animationTimerVisibilityBox.activeFocus || animationTimerVisibilityBox.pointerHovered) ? Config.accent : Config.baseColor; border.width: (Config.inputBordersEnabled || animationTimerVisibilityBox.activeFocus) ? 1 : 0; radius: Config.scaledCornerRadius(Config.settingsUiSize(4)) }
                contentItem: Text { text: animationTimerVisibilityBox.currentText; color: Config.text; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(11); verticalAlignment: Text.AlignVCenter; leftPadding: 8 }
            }
        }

        SettingsAnimationCurveControl {
            profile: Config.animationTimerOptionsVisibilityProfile
            searchId: "timer-options-visibility-animation-curve"
            searchLabel: "CSS-кривая появления окна опций таймера"
            searchKeywords: "таймер опции всплывающее окно popup появление закрытие bezier"
            onProfileEdited: function(value) {
                Config.animationTimerOptionsVisibilityProfile = value
                settings.save()
            }
        }

        SettingsRow {
            label: "Анимация окна опций (мс)"
            labelWidth: 210
            visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 5
            width: parent.width
            height: 30
            spacing: 8
                        SettingsNumberField {
                id: timerAnimationOptionsDurationField
                width: 100; height: 30
                value: Config.animationTimerOptionsDuration
                minimum: 0; maximum: 5000; step: 50; wheelStep: 50; decimals: 0; compact: true
                fieldWidth: 100; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config; targetProperty: "animationTimerOptionsDuration"; settingsObject: root.settings; saveOnEdit: true
            }
        }
    }



    SettingsGroup {
        id: timerOptionsActionIconSettingsGroup
                visible: host && host.currentPageId === "timers" && host.currentPageSubTabIndex === 5
settingsSearchSubTabIndex: 5
        width: parent.width
        showFrame: true
        heading: "Иконки окна опций"
        changeKeys: ({ prefixes: ["timerOptionsCommentIcon", "timerOptionsDurationIcon", "timerOptionsRefreshIcon", "timerOptionsPauseIcon", "timerOptionsColorIcon"], keys: ["timerOptionsActionIconOrder"] })
        padding: 8
        contentSpacing: 6

        Row {
            visible: root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 5
            width: parent.width
            height: 18
            spacing: 6
            Item { width: 110; height: 18 }
            Text { width: 58; text: "Иконка"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "Размер"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 104; text: "Цвет"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "X"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 58; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Text { width: 30; text: "Вкл."; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter }
            Item { width: 26; height: 18 }
        }

        Repeater {
            id: timerOptionsActionIconsRepeater
            model: root.timerOptionsActionIconOrderNormalized()
            delegate: Row {
                id: timerOptionsActionIconRow
                Behavior on y { NumberAnimation { duration: Config.animationDuration(190, "appearance"); easing.type: Easing.OutCubic } }
                property Item reorderTargetItem: timerOptionsActionIconRow
                width: parent.width
                height: 30
                spacing: 6
                property string keyPrefix: root.timerOptionsActionIconPrefix(modelData)

                SettingsIconStyleEditor {
                    width: parent.width - 32
                    sectionLabel: root.timerOptionsActionIconLabel(modelData)
                    iconProperty: timerOptionsActionIconRow.keyPrefix + "Icon"
                    sizeProperty: timerOptionsActionIconRow.keyPrefix + "IconSize"
                    colorProperty: timerOptionsActionIconRow.keyPrefix + "IconColor"
                    offsetXProperty: timerOptionsActionIconRow.keyPrefix + "IconX"
                    offsetYProperty: timerOptionsActionIconRow.keyPrefix + "IconY"
                    enabledProperty: timerOptionsActionIconRow.keyPrefix + "IconEnabled"
                    colorFallback: Config.text
                    targetObject: Config
                    settingsObject: root.settings
                    labelWidth: 110
                    enabledWidth: 30
                    iconWidth: 58
                    sizeWidth: 58
                    offsetWidth: 58
                    sizeMinimum: 8
                    sizeMaximum: 40
                    searchPrefix: "timers.options-icon." + String(modelData)
                    searchKeywords: "таймер параметры действие значок иконка glyph size размер цвет положение"
                }

                DragReorderHandle {
                    width: 26
                    height: 26
                    listRepeater: timerOptionsActionIconsRepeater
                    dropIndicatorHost: timerOptionsActionIconSettingsGroup
                    itemIndex: index
                    accessibleLabel: root.timerOptionsActionIconLabel(modelData)
                    onReorderRequested: function(fromIndex, toIndex) {
                        root.moveTimerOptionsActionIconOrderTo(modelData, toIndex)
                    }
                }
            }
        }
    }


    SettingsTimerScheduleSection {
        width: parent.width
        host: root.host
        settings: root.settings
        visible: root.host && root.host.currentPageId === "timers" && root.host.currentPageSubTabIndex === 6
    }

}
