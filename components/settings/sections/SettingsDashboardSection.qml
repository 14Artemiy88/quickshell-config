import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"
import "../groups"
import "../../primitives"
import "../../../js/dashboard/DashboardCards.js" as DashboardCards

Column {
    id: root

    property var host
    property var settings: Settings

    visible: host && host.currentPageId === "dashboard"
    width: parent ? parent.width : 0
    spacing: 10

    function cardEnabled(id) {
        return DashboardCards.contains(Config.dashboardVisibleCards, id)
    }

    function cardOrderIndex(id) {
        return DashboardCards.indexOf(Config.dashboardCardOrder, id)
    }

    function setCardEnabled(id, enabled) {
        Config.dashboardVisibleCards = DashboardCards.setEnabled(Config.dashboardVisibleCards, id, enabled)
        root.settings.save()
    }

    function setColumnsMode(mode) {
        var normalized = DashboardCards.normalizeColumnsMode(mode)
        if (Config.dashboardColumnsMode === normalized) return
        Config.dashboardColumnsMode = normalized
        root.settings.save()
    }

    function moveCard(id, direction) {
        var nextOrder = DashboardCards.move(Config.dashboardCardOrder, id, direction)
        var currentOrder = DashboardCards.normalizeOrder(Config.dashboardCardOrder)
        if (JSON.stringify(nextOrder) === JSON.stringify(currentOrder)) return
        Config.dashboardCardOrder = nextOrder
        root.settings.save()
    }

    function moveCardToIndex(id, destination) {
        var nextOrder = DashboardCards.normalizeOrder(Config.dashboardCardOrder)
        var index = nextOrder.indexOf(String(id))
        var target = Number(destination)
        if (index < 0 || !isFinite(target) || Math.floor(target) !== target
                || target < 0 || target >= nextOrder.length || target === index)
            return
        var item = nextOrder.splice(index, 1)[0]
        nextOrder.splice(target, 0, item)
        Config.dashboardCardOrder = nextOrder
        root.settings.save()
    }

    function setCardSize(id, mode) {
        var nextSizes = DashboardCards.setCardSize(Config.dashboardCardSizes, id, mode)
        if (JSON.stringify(nextSizes) === JSON.stringify(DashboardCards.normalizeCardSizes(Config.dashboardCardSizes))) return
        Config.dashboardCardSizes = nextSizes
        root.settings.save()
    }

    SettingsTextGroup {
        id: dashboardTextSettingsGroup
        objectName: "settings-search-page:dashboard"
        visible: host && host.currentPageId === "dashboard"
        width: parent.width
        heading: "Оформление текста Dashboard"
        changeKeys: ({ keys: [
            "dashboardHeaderFont",
            "dashboardHeaderFontSize",
            "dashboardHeaderColor",
            "dashboardHeaderX",
            "dashboardHeaderY",
            "dashboardCardTitleFont",
            "dashboardCardTitleFontSize",
            "dashboardCardTitleColor",
            "dashboardCardTitleX",
            "dashboardCardTitleY",
            "dashboardTodayTimeFont",
            "dashboardTodayTimeFontSize",
            "dashboardTodayTimeColor",
            "dashboardTodayTimeX",
            "dashboardTodayTimeY",
            "dashboardTodayDateFont",
            "dashboardTodayDateFontSize",
            "dashboardTodayDateColor",
            "dashboardTodayDateX",
            "dashboardTodayDateY",
            "dashboardCardPrimaryFont",
            "dashboardCardPrimaryFontSize",
            "dashboardCardPrimaryColor",
            "dashboardCardPrimaryX",
            "dashboardCardPrimaryY",
            "dashboardCardSecondaryFont",
            "dashboardCardSecondaryFontSize",
            "dashboardCardSecondaryColor",
            "dashboardCardSecondaryX",
            "dashboardCardSecondaryY",
            "dashboardCardMicroFont",
            "dashboardCardMicroFontSize",
            "dashboardCardMicroColor",
            "dashboardCardMicroX",
            "dashboardCardMicroY",
            "dashboardCardDetailFont",
            "dashboardCardDetailFontSize",
            "dashboardCardDetailColor",
            "dashboardCardDetailX",
            "dashboardCardDetailY",
            "dashboardCardMetricFont",
            "dashboardCardMetricFontSize",
            "dashboardCardMetricColor",
            "dashboardCardMetricX",
            "dashboardCardMetricY",
        ] })

        SettingsDescription {
            width: parent.width
            text: "Настраиваются заголовок панели, заголовки карточек, время и дата в карточке «Сегодня», основной и дополнительный текст, микроподписи, поясняющие детали и крупные значения метрик. Футер сохраняет отдельное оформление. Пустой шрифт и цвет наследуют исходную тему и исходный для элемента шрифт. X/Y перемещают только текст, не меняя геометрию карточек."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Заголовок панели"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "dashboardHeaderFont"
            fontSizeProperty: "dashboardHeaderFontSize"
            colorProperty: "dashboardHeaderColor"
            colorFallback: Config.text
            offsetXProperty: "dashboardHeaderX"
            offsetYProperty: "dashboardHeaderY"
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6
            fontSizeMaximum: 48
            offsetMinimum: -100
            offsetMaximum: 100
            fieldFontSize: 11
            searchPrefix: "dashboardheader-text"
            searchKeywords: "dashboard карточка текст заголовок панели положение x y шрифт размер цвет"
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Заголовок карточки"
            
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "dashboardCardTitleFont"
            fontSizeProperty: "dashboardCardTitleFontSize"
            colorProperty: "dashboardCardTitleColor"
            colorFallback: Config.text
            offsetXProperty: "dashboardCardTitleX"
            offsetYProperty: "dashboardCardTitleY"
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6
            fontSizeMaximum: 32
            offsetMinimum: -100
            offsetMaximum: 100
            fieldFontSize: 11
            searchPrefix: "dashboardcardtitle-text"
            searchKeywords: "dashboard карточка текст заголовок карточки положение x y шрифт размер цвет"
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Время"
            
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "dashboardTodayTimeFont"
            fontSizeProperty: "dashboardTodayTimeFontSize"
            colorProperty: "dashboardTodayTimeColor"
            colorFallback: Config.text
            offsetXProperty: "dashboardTodayTimeX"
            offsetYProperty: "dashboardTodayTimeY"
            fontPlaceholderText: "Общий LED-шрифт"
            fontSizeMinimum: 10
            fontSizeMaximum: 72
            offsetMinimum: -100
            offsetMaximum: 100
            fieldFontSize: 11
            searchPrefix: "dashboardtodaytime-text"
            searchKeywords: "dashboard карточка текст время положение x y шрифт размер цвет"
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Дата"
            
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "dashboardTodayDateFont"
            fontSizeProperty: "dashboardTodayDateFontSize"
            colorProperty: "dashboardTodayDateColor"
            colorFallback: Config.textMuted
            offsetXProperty: "dashboardTodayDateX"
            offsetYProperty: "dashboardTodayDateY"
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6
            fontSizeMaximum: 36
            offsetMinimum: -100
            offsetMaximum: 100
            fieldFontSize: 11
            searchPrefix: "dashboardtodaydate-text"
            searchKeywords: "dashboard карточка текст дата положение x y шрифт размер цвет"
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Основной текст карточки"
            
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "dashboardCardPrimaryFont"
            fontSizeProperty: "dashboardCardPrimaryFontSize"
            colorProperty: "dashboardCardPrimaryColor"
            colorFallback: Config.text
            offsetXProperty: "dashboardCardPrimaryX"
            offsetYProperty: "dashboardCardPrimaryY"
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6
            fontSizeMaximum: 48
            offsetMinimum: -100
            offsetMaximum: 100
            fieldFontSize: 11
            searchPrefix: "dashboardcardprimary-text"
            searchKeywords: "dashboard карточка текст основной текст положение x y шрифт размер цвет"
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Дополнительный текст карточки"
            
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "dashboardCardSecondaryFont"
            fontSizeProperty: "dashboardCardSecondaryFontSize"
            colorProperty: "dashboardCardSecondaryColor"
            colorFallback: Config.textMuted
            offsetXProperty: "dashboardCardSecondaryX"
            offsetYProperty: "dashboardCardSecondaryY"
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6
            fontSizeMaximum: 36
            offsetMinimum: -100
            offsetMaximum: 100
            fieldFontSize: 11
            searchPrefix: "dashboardcardsecondary-text"
            searchKeywords: "dashboard карточка текст дополнительный текст положение x y шрифт размер цвет"
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Микроподписи карточек"
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "dashboardCardMicroFont"
            fontSizeProperty: "dashboardCardMicroFontSize"
            colorProperty: "dashboardCardMicroColor"
            colorFallback: Config.textMuted
            offsetXProperty: "dashboardCardMicroX"
            offsetYProperty: "dashboardCardMicroY"
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 5
            fontSizeMaximum: 24
            offsetMinimum: -100
            offsetMaximum: 100
            fieldFontSize: 11
            searchPrefix: "dashboardcardmicro-text"
            searchKeywords: "dashboard карточка микроподписи метки CPU RAM загрузка отдача положение x y шрифт размер цвет"
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Поясняющий текст карточек"
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "dashboardCardDetailFont"
            fontSizeProperty: "dashboardCardDetailFontSize"
            colorProperty: "dashboardCardDetailColor"
            colorFallback: Config.textMuted
            offsetXProperty: "dashboardCardDetailX"
            offsetYProperty: "dashboardCardDetailY"
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6
            fontSizeMaximum: 36
            offsetMinimum: -100
            offsetMaximum: 100
            fieldFontSize: 11
            searchPrefix: "dashboardcarddetail-text"
            searchKeywords: "dashboard карточка детали пояснения дополнительная информация загрузка память сеть погода положение x y шрифт размер цвет"
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Крупные значения метрик"
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "dashboardCardMetricFont"
            fontSizeProperty: "dashboardCardMetricFontSize"
            colorProperty: "dashboardCardMetricColor"
            colorFallback: Config.text
            offsetXProperty: "dashboardCardMetricX"
            offsetYProperty: "dashboardCardMetricY"
            fontPlaceholderText: "Исходный шрифт элемента"
            fontSizeMinimum: 5
            fontSizeMaximum: 48
            offsetMinimum: -100
            offsetMaximum: 100
            fieldFontSize: 11
            searchPrefix: "dashboardcardmetric-text"
            searchKeywords: "dashboard крупные значения метрики CPU RAM загрузка проценты сеть скорость передачи температура погода положение x y шрифт размер цвет"
        }

    }

    SettingsGroup {
        id: dashboardAnimationSettingsGroup
        width: parent.width
        showFrame: true
        settings: root.settings
        heading: "Появление Dashboard"
        changeKeys: ({ keys: ["animationDashboardVisibilityStyle", "animationDashboardVisibilityProfile", "animationDashboardVisibilityDuration"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Направление"
            labelWidth: 190

            SettingsComboBox {
                id: dashboardAnimationStyleCombo
                width: 190
                height: 30
                property var values: ["auto", "none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
                model: ["Автоматически от края", "Без анимации", "Плавное затухание", "Слева", "Справа", "Сверху", "Снизу"]
                currentIndex: Math.max(0, values.indexOf(Config.animationDashboardVisibilityStyle))
                settingsSearchable: true
                settingsSearchId: "dashboard-visibility-animation-direction"
                settingsSearchLabel: "Направление появления и исчезновения Dashboard"
                settingsSearchKeywords: "анимация появления закрытия выезд выезжать сторона слева справа сверху снизу автоматически ближайший край dashboard animation direction slide fade none"
                onItemChosen: function(index) {
                    if (index < 0 || index >= values.length) return
                    Config.animationDashboardVisibilityStyle = values[index]
                    root.settings.save()
                }
                Connections {
                    target: Config
                    function onAnimationDashboardVisibilityStyleChanged() {
                        dashboardAnimationStyleCombo.currentIndex = Math.max(0, dashboardAnimationStyleCombo.values.indexOf(Config.animationDashboardVisibilityStyle))
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            wrapMode: Text.WordWrap
            text: Config.animationDashboardVisibilityStyle === "auto"
                ? "Автоматический режим выбирает ближайший горизонтальный край монитора: Dashboard справа появляется справа, а Dashboard слева — слева. При закрытии он уходит в ту же сторону."
                : "Выбранное направление используется и при появлении, и при исчезновении Dashboard."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
        }

        SettingsAnimationCurveControl {
            profile: Config.animationDashboardVisibilityProfile
            searchId: "dashboard-visibility-animation-curve"
            searchLabel: "CSS-кривая появления Dashboard"
            searchKeywords: "dashboard панель drawer появление закрытие пружина bezier"
            onProfileEdited: function(value) {
                Config.animationDashboardVisibilityProfile = value
                root.settings.save()
            }
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Длительность (мс)"
            labelWidth: 190

            SettingsNumberField {
                width: 100
                height: 30
                value: Config.animationDashboardVisibilityDuration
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
                targetProperty: "animationDashboardVisibilityDuration"
                settingsObject: root.settings
                saveOnEdit: true
                settingsSearchable: true
                settingsSearchId: "dashboard-visibility-animation-duration"
                settingsSearchLabel: "Длительность анимации Dashboard"
                settingsSearchKeywords: "время скорость продолжительность миллисекунды ms duration animation dashboard"
            }
        }
    }

    SettingsGroup {
        id: dashboardCardsSettingsGroup
        width: parent.width
        showFrame: true
        heading: "Карточки Dashboard"
        changeKeys: ({ keys: ["dashboardVisibleCards", "dashboardCardOrder", "dashboardColumnsMode", "dashboardCardSizes"] })
        padding: 8
        contentSpacing: 7

        SettingsRow {
            width: parent.width
            height: 32
            spacing: 8
            label: "Количество колонок"
            labelWidth: 190

            SettingsComboBox {
                id: dashboardColumnsModeCombo
                width: 170
                height: 30
                model: ["Автоматически", "1 колонка", "2 колонки"]
                currentIndex: DashboardCards.COLUMN_MODES.indexOf(DashboardCards.normalizeColumnsMode(Config.dashboardColumnsMode))
                settingsSearchable: true
                settingsSearchId: "dashboard-columns-mode"
                settingsSearchLabel: "Количество колонок Dashboard"
                settingsSearchKeywords: "расположение карточек сетка одна две автоматически layout columns grid one two auto"
                onItemChosen: index => root.setColumnsMode(DashboardCards.COLUMN_MODES[index])

                Connections {
                    target: Config
                    function onDashboardColumnsModeChanged() {
                        dashboardColumnsModeCombo.currentIndex = DashboardCards.COLUMN_MODES.indexOf(DashboardCards.normalizeColumnsMode(Config.dashboardColumnsMode))
                    }
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Выбирай карточки независимо от включения соответствующих модулей. Настрой количество колонок, порядок и размер каждой карточки отдельно. Расширенный размер показывает дополнительные данные модуля, а компактный сохраняет короткую сводку. В двухколоночном режиме карточки размещаются в независимых вертикальных колонках, сбалансированных по общей высоте: расширенная карточка не оставляет пустую полосу под соседней. В режиме «Автоматически» две колонки включаются при ширине области карточек от 500 px. Режим «2 колонки» допускает ширину от 470 px (не менее 230 px на карточку с учётом промежутка); ниже этого порога используется одна колонка, чтобы содержимое не сжималось."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        Repeater {
            id: dashboardSettingsCardsRepeater
            model: DashboardCards.orderedVisible(Config.dashboardCardOrder, null)

            delegate: Column {
                id: cardSettings
                Behavior on y { NumberAnimation { duration: Config.animationDuration(190, "appearance"); easing.type: Easing.OutCubic } }
                property Item reorderTargetItem: cardSettings
                required property var modelData
                required property int index
                property string cardId: modelData.id
                width: parent.width
                height: implicitHeight
                spacing: 2

                Row {
                    id: cardRow
                    width: parent.width
                    height: 30
                    spacing: 4

                    SettingsCheckBox {
                        width: Math.max(80, parent.width - 30)
                        height: 30
                        text: cardSettings.modelData.settingsLabel
                        checked: root.cardEnabled(cardSettings.cardId)
                        settingsSearchable: true
                        settingsSearchId: "dashboard-card-" + cardSettings.cardId
                        settingsSearchLabel: "Карточка " + cardSettings.modelData.settingsLabel
                        settingsSearchKeywords: cardSettings.modelData.keywords
                        onToggled: root.setCardEnabled(cardSettings.cardId, checked)
                    }

                    DragReorderHandle {
                        width: 26
                        height: 26
                        listRepeater: dashboardSettingsCardsRepeater
                        dropIndicatorHost: dashboardCardsSettingsGroup
                        itemIndex: cardSettings.index
                        accessibleLabel: cardSettings.modelData.settingsLabel
                        onReorderRequested: function(fromIndex, toIndex) {
                            root.moveCardToIndex(cardSettings.cardId, toIndex)
                        }
                    }
                }

                SettingsRow {
                    width: parent.width
                    height: 28
                    spacing: 8
                    label: "Размер карточки · " + cardSettings.modelData.label
                    labelWidth: 190

                    SettingsComboBox {
                        id: cardSizeCombo
                        width: 142
                        height: 28
                        model: ["Компактный", "Расширенный"]
                        currentIndex: DashboardCards.cardSizeModeIndex(Config.dashboardCardSizes, cardSettings.cardId)
                        settingsSearchable: true
                        settingsSearchId: "dashboard-card-size-" + cardSettings.cardId
                        settingsSearchLabel: "Размер карточки " + cardSettings.modelData.settingsLabel
                        settingsSearchKeywords: "размер карточки compact expanded compactный расширенный height tall small large " + cardSettings.modelData.keywords
                        onItemChosen: index => root.setCardSize(cardSettings.cardId, DashboardCards.CARD_SIZE_MODES[index])

                        Connections {
                            target: Config
                            function onDashboardCardSizesChanged() {
                                cardSizeCombo.currentIndex = DashboardCards.cardSizeModeIndex(Config.dashboardCardSizes, cardSettings.cardId)
                            }
                        }
                    }
                }
            }
        }
    }
}
