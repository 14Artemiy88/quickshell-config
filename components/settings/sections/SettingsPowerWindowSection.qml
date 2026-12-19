import QtQuick
import QtQuick.Layouts
import "../../.."
import "../primitives"
import "../../../js/power/PowerWindowActions.js" as PowerWindowActions

Column {
    id: root
    property var host: null
    property var settings: Settings
    readonly property var powerActionDefinitions: [
        { id: "lock", label: "Блокировка" },
        { id: "suspend", label: "Спящий режим" },
        { id: "reboot", label: "Перезагрузка" },
        { id: "poweroff", label: "Выключение" }
    ]

    width: parent ? parent.width : 0
    spacing: 8
    visible: host && host.currentPageId === "powerWindow"

    function powerActionEnabled(actionId) {
        return PowerWindowActions.normalizeEnabledActions(Config.powerWindowEnabledActions).indexOf(String(actionId)) >= 0
    }

    function powerActionEnableCount() {
        return PowerWindowActions.normalizeEnabledActions(Config.powerWindowEnabledActions).length
    }

    function setPowerActionEnabled(actionId, enabled) {
        var next = PowerWindowActions.setActionEnabled(Config.powerWindowEnabledActions, actionId, enabled)
        if (JSON.stringify(next) === JSON.stringify(PowerWindowActions.normalizeEnabledActions(Config.powerWindowEnabledActions)))
            return
        Config.powerWindowEnabledActions = next
        root.settings.save()
    }

    function powerActionOrderItems() {
        return PowerWindowActions.orderItems(Config.powerWindowEnabledActions)
    }

    function setPowerActionOrder(nextOrder) {
        var normalized = PowerWindowActions.normalizeActionOrder(nextOrder)
        if (JSON.stringify(normalized) === JSON.stringify(PowerWindowActions.normalizeActionOrder(Config.powerWindowActionOrder)))
            return
        Config.powerWindowActionOrder = normalized
        root.settings.save()
    }

    SettingsGroup {
        id: powerWindowBackdropGroup
        width: root.width
        showFrame: true
        heading: "Фон рабочего стола"
        padding: 10
        changeKeys: ({ keys: ["powerWindowBackdropEnabled"] })
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Затемнение всего экрана за окном питания. Не влияет на фон самой панели, её рамку или размытие."
        }

        SettingsCheckBox {
            width: parent.width
            height: 24
            text: "Показывать общий фон"
            checked: Config.powerWindowBackdropEnabled !== false
            settingsSearchable: true
            settingsSearchId: "power-window-backdrop-enabled"
            settingsSearchLabel: "Общий фон окна питания"
            settingsSearchKeywords: "окно питания затемнение рабочего стола фон экран backdrop overlay затемнять"
            onToggled: {
                Config.powerWindowBackdropEnabled = checked
                root.settings.save()
            }
        }
    }

    SettingsGroup {
        id: powerWindowActionsGroup
        width: root.width
        showFrame: true
        heading: "Кнопки окна питания"
        padding: 10
        changeKeys: ({ keys: ["powerWindowEnabledActions", "powerWindowActionOrder"] })
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Выбери, какие действия показывать в окне питания. Последнюю включённую кнопку отключить нельзя, чтобы окно всегда оставалось функциональным."
        }

        GridLayout {
            width: parent.width
            columns: 2
            rowSpacing: 4
            columnSpacing: 12

            Repeater {
                model: root.powerActionDefinitions

                delegate: SettingsCheckBox {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: modelData.label
                    checked: root.powerActionEnabled(modelData.id)
                    enabled: !checked || root.powerActionEnableCount() > 1
                    settingsSearchable: true
                    settingsSearchId: "power-action-" + modelData.id
                    settingsSearchLabel: modelData.label
                    settingsSearchKeywords: "питание кнопка действие видимость показать скрыть отключить выключить перезагрузка сон блокировка"
                    onToggled: root.setPowerActionEnabled(modelData.id, checked)
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Порядок отображения кнопок. Перетащи строки за значок справа."
        }

        SettingsSortOrder {
            width: parent.width
            items: root.powerActionOrderItems()
            orderIds: PowerWindowActions.normalizeActionOrder(Config.powerWindowActionOrder)
            dropIndicatorHost: powerWindowActionsGroup
            settingsSearchId: "power-action-order"
            settingsSearchLabel: "Порядок кнопок питания"
            settingsSearchKeywords: "сортировка порядок расположение перетаскивание кнопок питание"
            onReordered: function(nextOrderIds) { root.setPowerActionOrder(nextOrderIds) }
        }
    }

    SettingsGroup {
        id: powerWindowVisibilityAnimationGroup
        width: root.width
        showFrame: true
        heading: "Появление и исчезновение окна"
        padding: 10
        contentSpacing: 6
        changeKeys: ({ keys: [
            "animationPowerWindowVisibilityStyle",
            "animationPowerWindowVisibilityProfile",
            "animationPowerWindowVisibilityDuration"
        ] })

        SettingsDescription {
            width: parent.width
            text: "Настраивает движение всего окна питания при открытии и закрытии. Эти параметры независимы от анимации Dashboard и Launcher."
        }

        SettingsRow {
            width: parent.width
            height: 30
            label: "Направление"
            labelWidth: 210
            controlSpacing: 8

            SettingsComboBox {
                id: powerWindowVisibilityStyleBox
                width: 190
                height: 30
                property var values: ["auto", "none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
                model: ["Автоматически от края", "Без анимации", "Плавное затухание", "Слева", "Справа", "Сверху", "Снизу"]
                currentIndex: Math.max(0, values.indexOf(Config.animationPowerWindowVisibilityStyle))
                settingsSearchable: true
                settingsSearchId: "power-window-visibility-animation-direction"
                settingsSearchLabel: "Направление появления и исчезновения окна питания"
                settingsSearchKeywords: "окно питания выключение перезагрузка появление закрытие выезд сторона слева справа сверху снизу автоматически fade slide none"
                onItemChosen: function(index) {
                    if (index < 0 || index >= values.length) return
                    Config.animationPowerWindowVisibilityStyle = values[index]
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onAnimationPowerWindowVisibilityStyleChanged() {
                        powerWindowVisibilityStyleBox.currentIndex = Math.max(0,
                            powerWindowVisibilityStyleBox.values.indexOf(Config.animationPowerWindowVisibilityStyle))
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: Config.animationPowerWindowVisibilityStyle === "auto"
                ? "Автоматически выбирается ближайший горизонтальный край окна. Открытие и закрытие используют одно направление."
                : "Выбранное направление используется и при появлении, и при исчезновении окна питания."
            color: Config.textMuted
        }

        SettingsAnimationCurveControl {
            enabled: Config.animationPowerWindowVisibilityStyle !== "none"
            profile: Config.animationPowerWindowVisibilityProfile
            label: "Функция сглаживания"
            descriptionText: "Управляет ускорением и замедлением движения окна при открытии и закрытии."
            searchId: "power-window-visibility-animation-curve"
            searchLabel: "Кривая анимации окна питания"
            searchKeywords: "окно питания включение выключение движение скорость сглаживание bezier"
            onProfileEdited: function(value) {
                Config.animationPowerWindowVisibilityProfile = value
                root.settings.save()
            }
        }

        SettingsRow {
            width: parent.width
            height: 30
            label: "Длительность (мс)"
            labelWidth: 210
            enabled: Config.animationPowerWindowVisibilityStyle !== "none"

            SettingsNumberField {
                width: 100
                height: 30
                value: Config.animationPowerWindowVisibilityDuration
                minimum: 0
                maximum: 5000
                step: 50
                wheelStep: 50
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config
                targetProperty: "animationPowerWindowVisibilityDuration"
                settingsObject: root.settings
                saveOnEdit: true
                settingsSearchable: true
                settingsSearchId: "power-window-visibility-animation-duration"
                settingsSearchLabel: "Длительность анимации окна питания"
                settingsSearchKeywords: "скорость время продолжительность миллисекунды ms duration animation"
            }
        }
    }

}
