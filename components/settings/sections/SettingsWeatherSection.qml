import "../../.."
import QtQuick
import "../primitives"
import "../groups"
import "../../primitives"

Column {
    id: weatherSection

    property var host
    property var settings: Settings
    // One runtime wind arrow selects among nine separately editable Glyph/font variants.
    // Size, color, X/Y and visibility are shared by all nine compass directions.
    property bool windDirectionSettingsExpanded: false
    readonly property var windDirectionIconVariants: [
        { key: "calm", label: "Без направления (0)", iconProperty: "weatherWindCalmIcon", fontProperty: "weatherWindCalmFont" },
        { key: "n", label: "Север (1)", iconProperty: "weatherWindNIcon", fontProperty: "weatherWindNFont" },
        { key: "ne", label: "Северо-восток (2)", iconProperty: "weatherWindNEIcon", fontProperty: "weatherWindNEFont" },
        { key: "e", label: "Восток (3)", iconProperty: "weatherWindEIcon", fontProperty: "weatherWindEFont" },
        { key: "se", label: "Юго-восток (4)", iconProperty: "weatherWindSEIcon", fontProperty: "weatherWindSEFont" },
        { key: "s", label: "Юг (5)", iconProperty: "weatherWindSIcon", fontProperty: "weatherWindSFont" },
        { key: "sw", label: "Юго-запад (6)", iconProperty: "weatherWindSWIcon", fontProperty: "weatherWindSWFont" },
        { key: "w", label: "Запад (7)", iconProperty: "weatherWindWIcon", fontProperty: "weatherWindWFont" },
        { key: "nw", label: "Северо-запад (8)", iconProperty: "weatherWindNWIcon", fontProperty: "weatherWindNWFont" }
    ]

    visible: host && host.currentPageId === "weather"
    width: parent ? parent.width : 0
    spacing: 10

    SettingsMouseActionsGroup {
        host: root.host
        settings: root.settings
        pageId: "weather"
        subTabIndex: 0
        configPrefix: "weather"
        heading: "Действия мыши"
        actionIds: ["none", "manual_refresh"]
        actionLabels: ["Ничего", "Обновить погоду"]
        defaultActions: ["none", "none", "manual_refresh"]
    }

    SettingsGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Источник данных"
        changeKeys: ({ keys: ["weatherProvider"] })
        padding: 8
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Gismeteo использует настроенный токен. Open-Meteo работает напрямую по координатам. Автоматически сначала запрашивает Gismeteo, а при ошибке переключается на Open-Meteo."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Провайдер"
            labelWidth: 210
            SettingsComboBox {
                id: weatherProviderCombo
                width: 180
                height: 30
                model: ["Gismeteo", "Open-Meteo", "Автоматически"]
                currentIndex: ["gismeteo", "openmeteo", "auto"].indexOf(Config.weatherProvider)
                settingsSearchId: "weather-provider"
                settingsSearchLabel: "Источник данных о погоде"
                settingsSearchKeywords: "погода источник провайдер gismeteo open-meteo автоматически резервный api weather provider source fallback"
                onItemChosen: index => {
                    Config.weatherProvider = ["gismeteo", "openmeteo", "auto"][index] || "gismeteo"
                    settings.save()
                }
                Connections {
                    target: Config
                    function onWeatherProviderChanged() {
                        weatherProviderCombo.currentIndex = ["gismeteo", "openmeteo", "auto"].indexOf(Config.weatherProvider)
                    }
                }
            }
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
            && (Config.weatherProvider === "openmeteo" || Config.weatherProvider === "auto")
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Координаты Open-Meteo"
        changeKeys: ({ keys: ["weatherFallbackLatitude", "weatherFallbackLongitude"] })
        padding: 8
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Укажите координаты места, для которого нужна погода. Они используются только в режимах Open-Meteo и Автоматически; идентификатор города Gismeteo не содержит надёжных координат."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Широта"
            labelWidth: 210
            SettingsNumberField {
                width: 100
                height: 30
                value: Config.weatherFallbackLatitude
                minimum: -90
                maximum: 90
                step: 0.01
                wheelStep: 0.01
                decimals: 5
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhFormattedNumbersOnly
                targetObject: Config
                targetProperty: "weatherFallbackLatitude"
                settingsObject: weatherSection.settings
                saveOnEdit: true
            }
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Долгота"
            labelWidth: 210
            SettingsNumberField {
                width: 100
                height: 30
                value: Config.weatherFallbackLongitude
                minimum: -180
                maximum: 180
                step: 0.01
                wheelStep: 0.01
                decimals: 5
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhFormattedNumbersOnly
                targetObject: Config
                targetProperty: "weatherFallbackLongitude"
                settingsObject: weatherSection.settings
                saveOnEdit: true
            }
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Цвет погодных иконок"
        changeKeys: ({ keys: ["weatherIconColor"] })
        padding: 8
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "По умолчанию все погодные иконки используют акцентный цвет темы. Можно задать единый собственный цвет для текущей погоды, почасового и дневного прогноза и Dashboard."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Следовать цвету темы"
            checked: String(Config.weatherIconColor || "").trim() === ""
            onToggled: {
                Config.weatherIconColor = checked ? "" : Config.accent
                settings.save()
            }
            Connections {
                target: Config
                function onWeatherIconColorChanged() {
                    weatherIconThemeCheckBox.checked = String(Config.weatherIconColor || "").trim() === ""
                }
            }
            id: weatherIconThemeCheckBox
        }

        SettingsColorField {
            visible: String(Config.weatherIconColor || "").trim() !== ""
            width: parent.width
            label: "Пользовательский цвет"
            value: Config.weatherIconColor || Config.accent
            targetObject: Config
            targetProperty: "weatherIconColor"
            settingsObject: settings
            saveOnEdit: true
            allowAlpha: false
            allowTransparent: false
            labelWidth: 210
            fieldWidth: 120
            settingsSearchId: "weather-icon-color"
            settingsSearchLabel: "Цвет погодных иконок"
            settingsSearchKeywords: "погода иконки цвет акцент tint weather icon color svg gismeteo open-meteo"
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
            && Config.weatherProvider !== "openmeteo"
        settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Токен Gismeteo"
        padding: 8
        contentSpacing: 6

        SettingsTextField {
            visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
            id: token
            width: parent.width
            height: 34
            text: settings.weatherToken
            color: Config.text
            selectionColor: Config.accent
            selectedTextColor: Config.black
            placeholderText: "Введите токен Gismeteo"
            placeholderTextColor: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(12)
            activeFocusOnTab: true
            background: Rectangle {
                color: "transparent"
                border.color: (token.activeFocus || token.pointerHovered) ? Config.accent : Config.baseColor
                border.width: (Config.inputBordersEnabled || token.activeFocus) ? 1 : 0
                radius: Config.scaledCornerRadius(Config.radius)
            }
            onEditingFinished: {
                settings.weatherToken = text
                settings.save()
            }
        }
    }

    SettingsGroup {
                visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        heading: "Время обновлений"
        changeKeys: ({ keys: ["weatherDailyIntervalMinutes", "weatherHourlyIntervalMinutes", "weatherManualRefreshCooldownSeconds", "weatherNowIntervalMinutes", "weatherRetryDelayMinutes"] })
        padding: 8
        contentSpacing: 6

                        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
    width: parent.width
    height: 30
    spacing: 8
    label: "Погода сейчас (мин)"
    labelWidth: 210
                                SettingsNumberField { id: weatherNowIntervalField; width: 100; height: 30; value: Config.weatherNowIntervalMinutes; minimum: 1; maximum: 1440; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherNowIntervalMinutes"; settingsObject: settings; saveOnEdit: true }
}
                        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
    width: parent.width
    height: 30
    spacing: 8
    label: "Погода по часам (мин)"
    labelWidth: 210
                                SettingsNumberField { id: weatherHourlyIntervalField; width: 100; height: 30; value: Config.weatherHourlyIntervalMinutes; minimum: 1; maximum: 1440; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherHourlyIntervalMinutes"; settingsObject: settings; saveOnEdit: true }
}
                        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
    width: parent.width
    height: 30
    spacing: 8
    label: "Погода по дням (мин)"
    labelWidth: 210
                                SettingsNumberField { id: weatherDailyIntervalField; width: 100; height: 30; value: Config.weatherDailyIntervalMinutes; minimum: 1; maximum: 1440; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherDailyIntervalMinutes"; settingsObject: settings; saveOnEdit: true }
}
                        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
    width: parent.width
    height: 30
    spacing: 8
    label: "Повтор после ошибки (мин)"
    labelWidth: 210
        labelElide: Text.ElideRight
                                SettingsNumberField { id: weatherRetryDelayField; width: 100; height: 30; value: Config.weatherRetryDelayMinutes; minimum: 1; maximum: 1440; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherRetryDelayMinutes"; settingsObject: settings; saveOnEdit: true }
}
                        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 0
    width: parent.width
    height: 30
    spacing: 8
    label: "Пауза между ручными обновлениями (с)"
    labelWidth: 210
        labelElide: Text.ElideRight
                                SettingsNumberField { id: weatherManualCooldownField; width: 100; height: 30; value: Config.weatherManualRefreshCooldownSeconds; minimum: 5; maximum: 3600; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherManualRefreshCooldownSeconds"; settingsObject: settings; saveOnEdit: true }
}
    }
    // One wind arrow changes glyph by direction, but shares one consistent style.
    SettingsGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Стрелка ветра"
        changeKeys: ({ keys: [
            "weatherArrowSize", "weatherArrowColor", "weatherArrowOffsetX", "weatherArrowYOffset", "weatherArrowEnabled",
            "weatherWindCalmIcon", "weatherWindCalmFont", "weatherWindNIcon", "weatherWindNFont",
            "weatherWindNEIcon", "weatherWindNEFont", "weatherWindEIcon", "weatherWindEFont",
            "weatherWindSEIcon", "weatherWindSEFont", "weatherWindSIcon", "weatherWindSFont",
            "weatherWindSWIcon", "weatherWindSWFont", "weatherWindWIcon", "weatherWindWFont",
            "weatherWindNWIcon", "weatherWindNWFont"
        ] })
        padding: 8
        contentSpacing: 6

        Rectangle {
            id: windDirectionSettingsHeader
            visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
            width: parent.width
            height: 34
            radius: Config.scaledCornerRadius(Config.settingsUiSize(Config.radius))
            color: "transparent"
            border.color: windDirectionSettingsMouse.containsMouse ? Config.accent : Config.baseColor
            border.width: Config.cardBordersEnabled ? 1 : 0

            Row {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8
                Text {
                    width: 24
                    height: parent.height
                    text: weatherSection.windDirectionSettingsExpanded ? "▾" : "▸"
                    color: windDirectionSettingsMouse.containsMouse ? Config.accent : Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(17)
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, parent.width - 32)
                    text: "Иконки направлений ветра"
                    color: Config.text
                    font.family: Config.settingsFontFamily
                    font.pixelSize: Config.settingsUiSize(11)
                    elide: Text.ElideRight
                }
            }
            MouseArea {
                id: windDirectionSettingsMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: weatherSection.windDirectionSettingsExpanded = !weatherSection.windDirectionSettingsExpanded
            }
        }

        MorphGeometry {
            id: windDirectionRowsMorph
            width: parent.width
            enabled: weatherSection.windDirectionSettingsExpanded
            clip: true
            visible: weatherSection.windDirectionSettingsExpanded || normalizedProgress > 0.001
            fromGeometry: Qt.rect(0, 0, parent.width, 0)
            toGeometry: Qt.rect(0, 0, parent.width, windDirectionStyleEditor.implicitHeight)
            progress: weatherSection.windDirectionSettingsExpanded ? 1 : 0
            animationDuration: Config.animationDuration(180, "appearance")
            animationEasing: Config.animationEasingType("ease-out", weatherSection.windDirectionSettingsExpanded ? "enter" : "exit")

            SettingsIconStyleEditor {
                id: windDirectionStyleEditor
                width: parent.width
                sectionLabel: "Общий стиль"
                targetObject: Config
                settingsObject: weatherSection.settings
                iconVariants: weatherSection.windDirectionIconVariants
                iconVariantLabelWidth: 130
                iconVariantFontWidth: 194
                iconWidth: 54
                sizeProperty: "weatherArrowSize"
                colorProperty: "weatherArrowColor"
                colorFallback: Config.text
                offsetXProperty: "weatherArrowOffsetX"
                offsetYProperty: "weatherArrowYOffset"
                enabledProperty: "weatherArrowEnabled"
                labelWidth: 78
                sizeWidth: 54
                colorWidth: 104
                offsetWidth: 50
                enabledWidth: 48
                columnSpacing: 4
                sizeMinimum: 8
                sizeMaximum: 64
                offsetMinimum: -40
                offsetMaximum: 2
                colorLabel: "Цвет"
                colorLabelWidth: 42
                colorSearchLabel: "Общий цвет всех направлений стрелки ветра"
                searchPrefix: "weather-wind-arrow"
                searchKeywords: "погода weather ветер wind направление стрелка arrow glyph иконка значок compass"
            }
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Шрифт по умолчанию"
        changeKeys: ({ keys: ["weatherFont"] })
        padding: 8
        contentSpacing: 6
        SettingsDescription {
            width: parent.width
            text: "Используется как общий шрифт для текстов текущей погоды, если у конкретной строки не задано собственное семейство. Пустое поле наследует LED-шрифт."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }
        SettingsRow {
            width: parent.width
            height: 34
            spacing: 8
            label: "Семейство шрифта"
            labelWidth: 210
            SettingsFontField {
                width: parent.width
                height: 30
                compact: true
                fieldWidth: 160
                fieldFontSize: 11
                value: Config.weatherFont
                placeholderText: "Общий LED-шрифт"
                resetTooltip: "Использовать общий LED-шрифт"
                targetObject: Config
                targetProperty: "weatherFont"
                settingsObject: weatherSection.settings
                saveOnEdit: true
                settingsSearchId: "weather-font"
                settingsSearchLabel: "Шрифт по умолчанию для погоды"
                settingsSearchKeywords: "погода общий шрифт font weather typography led fallback"
            }
        }
    }

    SettingsTextGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        heading: "Текст текущей погоды"
        changeKeys: ({ keys: [
            "weatherNowTemperatureFont", "weatherTempFontSize", "weatherNowTemperatureColor", "weatherTempOffsetX", "weatherTempOffsetY",
            "weatherNowComfortFont", "weatherComfortFontSize", "weatherNowComfortColor", "weatherComfortOffsetX", "weatherComfortOffsetY",
            "weatherNowWindSpeedFont", "weatherWindSpeedFontSize", "weatherNowWindSpeedColor", "weatherWindSpeedX", "weatherWindSpeedY",
            "weatherNowWindUnitFont", "weatherWindUnitFontSize", "weatherNowWindUnitColor", "weatherWindUnitX", "weatherWindUnitY",
            "weatherNowPressureFont", "weatherPressureFontSize", "weatherNowPressureColor", "weatherPressureX", "weatherNowPressureTextY",
            "weatherNowPressureUnitFont", "weatherPressureUnitFontSize", "weatherNowPressureUnitColor", "weatherPressureUnitX", "weatherPressureUnitY",
            "weatherNowDescriptionFont", "weatherDescriptionFontSize", "weatherNowDescriptionColor", "weatherDescriptionX", "weatherDescriptionY"
        ] })
        padding: 8
        contentSpacing: 3
        SettingsDescription {
            width: parent.width
            text: "Пустой шрифт наследует общий шрифт погоды, затем LED-шрифт. Пустой цвет сохраняет исходный динамический цвет роли. X/Y задают координаты надписи в текущей раскладке; базовое положение блоков настраивается отдельно."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Температура"
            showColumnHeaders: true
            targetObject: Config; settingsObject: weatherSection.settings
            fontFamilyProperty: "weatherNowTemperatureFont"; fontSizeProperty: "weatherTempFontSize"
            colorProperty: "weatherNowTemperatureColor"; offsetXProperty: "weatherTempOffsetX"; offsetYProperty: "weatherTempOffsetY"
            colorFallback: Config.currentWeather; fontPlaceholderText: "Шрифт погоды"
            fontSizeMinimum: 12; fontSizeMaximum: 96; offsetXMinimum: -100; offsetXMaximum: 100; offsetYMinimum: -100; offsetYMaximum: 100
            searchPrefix: "weather-now-temperature"; searchKeywords: "weather текущая температура air temp"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Ощущается"
            targetObject: Config; settingsObject: weatherSection.settings
            fontFamilyProperty: "weatherNowComfortFont"; fontSizeProperty: "weatherComfortFontSize"
            colorProperty: "weatherNowComfortColor"; offsetXProperty: "weatherComfortOffsetX"; offsetYProperty: "weatherComfortOffsetY"
            colorFallback: Config.textMuted; fontPlaceholderText: "Шрифт погоды"
            fontSizeMinimum: 8; fontSizeMaximum: 72; offsetXMinimum: -100; offsetXMaximum: 100; offsetYMinimum: -100; offsetYMaximum: 100
            searchPrefix: "weather-now-comfort"; searchKeywords: "weather ощущается комфорт температура"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Скорость ветра"
            targetObject: Config; settingsObject: weatherSection.settings
            fontFamilyProperty: "weatherNowWindSpeedFont"; fontSizeProperty: "weatherWindSpeedFontSize"
            colorProperty: "weatherNowWindSpeedColor"; offsetXProperty: "weatherWindSpeedX"; offsetYProperty: "weatherWindSpeedY"
            colorFallback: Config.text; fontPlaceholderText: "Шрифт погоды"
            fontSizeMinimum: 8; fontSizeMaximum: 64; offsetXMinimum: 0; offsetXMaximum: 250; offsetYMinimum: -20; offsetYMaximum: 80
            searchPrefix: "weather-now-wind-speed"; searchKeywords: "weather скорость ветра wind speed"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Единица ветра"
            targetObject: Config; settingsObject: weatherSection.settings
            fontFamilyProperty: "weatherNowWindUnitFont"; fontSizeProperty: "weatherWindUnitFontSize"
            colorProperty: "weatherNowWindUnitColor"; offsetXProperty: "weatherWindUnitX"; offsetYProperty: "weatherWindUnitY"
            colorFallback: Config.text; fontPlaceholderText: "Шрифт погоды"
            fontSizeMinimum: 6; fontSizeMaximum: 48; offsetXMinimum: 0; offsetXMaximum: 300; offsetYMinimum: -20; offsetYMaximum: 80
            searchPrefix: "weather-now-wind-unit"; searchKeywords: "weather единица ветра м/с"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Давление"
            targetObject: Config; settingsObject: weatherSection.settings
            fontFamilyProperty: "weatherNowPressureFont"; fontSizeProperty: "weatherPressureFontSize"
            colorProperty: "weatherNowPressureColor"; offsetXProperty: "weatherPressureX"; offsetYProperty: "weatherNowPressureTextY"
            colorFallback: Config.text; fontPlaceholderText: "Шрифт погоды"
            fontSizeMinimum: 8; fontSizeMaximum: 48; offsetXMinimum: -100; offsetXMaximum: 300; offsetYMinimum: -100; offsetYMaximum: 100
            searchPrefix: "weather-now-pressure"; searchKeywords: "weather давление pressure mmhg"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Единица давления"
            targetObject: Config; settingsObject: weatherSection.settings
            fontFamilyProperty: "weatherNowPressureUnitFont"; fontSizeProperty: "weatherPressureUnitFontSize"
            colorProperty: "weatherNowPressureUnitColor"; offsetXProperty: "weatherPressureUnitX"; offsetYProperty: "weatherPressureUnitY"
            colorFallback: Config.text; fontPlaceholderText: "Шрифт погоды"
            fontSizeMinimum: 6; fontSizeMaximum: 30; offsetXMinimum: 0; offsetXMaximum: 300; offsetYMinimum: -20; offsetYMaximum: 80
            searchPrefix: "weather-now-pressure-unit"; searchKeywords: "weather единица давления mm pt ct"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Описание"
            targetObject: Config; settingsObject: weatherSection.settings
            fontFamilyProperty: "weatherNowDescriptionFont"; fontSizeProperty: "weatherDescriptionFontSize"
            colorProperty: "weatherNowDescriptionColor"; offsetXProperty: "weatherDescriptionX"; offsetYProperty: "weatherDescriptionY"
            colorFallback: Config.text; fontPlaceholderText: "Шрифт погоды"
            fontSizeMinimum: 6; fontSizeMaximum: 48; offsetXMinimum: -300; offsetXMaximum: 300; offsetYMinimum: 0; offsetYMaximum: 120
            searchPrefix: "weather-now-description"; searchKeywords: "weather описание description condition"
        }
    }

    SettingsTextGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        heading: "Текст состояния погоды"
        changeKeys: ({ keys: [
            "weatherPlaceholderMessageFont", "weatherPlaceholderMessageFontSize", "weatherPlaceholderMessageColor", "weatherPlaceholderMessageX", "weatherPlaceholderMessageY",
            "weatherPlaceholderButtonFont", "weatherPlaceholderButtonFontSize", "weatherPlaceholderButtonColor", "weatherPlaceholderButtonX", "weatherPlaceholderButtonY"
        ] })
        padding: 8
        contentSpacing: 3
        SettingsDescription {
            width: parent.width
            text: "Настройки применяются к сообщению о недоступной погоде и подписи кнопки обновления/настройки. Пустой цвет сохраняет текущую семантическую окраску."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Сообщение"
            showColumnHeaders: true
            targetObject: Config; settingsObject: weatherSection.settings
            fontFamilyProperty: "weatherPlaceholderMessageFont"; fontSizeProperty: "weatherPlaceholderMessageFontSize"
            colorProperty: "weatherPlaceholderMessageColor"; offsetXProperty: "weatherPlaceholderMessageX"; offsetYProperty: "weatherPlaceholderMessageY"
            colorFallback: Config.textMuted; fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 32; offsetXMinimum: -100; offsetXMaximum: 100; offsetYMinimum: -100; offsetYMaximum: 100
            searchPrefix: "weather-placeholder-message"; searchKeywords: "weather погода заглушка сообщение недоступна ошибка состояние"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Кнопка"
            targetObject: Config; settingsObject: weatherSection.settings
            fontFamilyProperty: "weatherPlaceholderButtonFont"; fontSizeProperty: "weatherPlaceholderButtonFontSize"
            colorProperty: "weatherPlaceholderButtonColor"; offsetXProperty: "weatherPlaceholderButtonX"; offsetYProperty: "weatherPlaceholderButtonY"
            colorFallback: Config.text; fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 32; offsetXMinimum: -100; offsetXMaximum: 100; offsetYMinimum: -100; offsetYMaximum: 100
            searchPrefix: "weather-placeholder-button"; searchKeywords: "weather погода обновить настроить кнопка действие подпись"
        }
    }

    SettingsGroup {
                visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Ширина блоков"
        changeKeys: ({ keys: ["weatherTempColumnWidth", "weatherMiddleBlockWidth", "weatherWindColumnWidth"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
    width: parent.width
    height: 30
    spacing: 8
    label: "Левый · температура"
    labelWidth: 210
                SettingsNumberField { id: weatherLeftBlockWidthField; width: 100; height: 30; value: Config.weatherTempColumnWidth; minimum: 40; maximum: 200; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherTempColumnWidth"; settingsObject: settings; saveOnEdit: true }
}
        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
    width: parent.width
    height: 30
    spacing: 8
    label: "Средний · иконка"
    labelWidth: 210
                SettingsNumberField { id: weatherMiddleBlockWidthField; width: 100; height: 30; value: Config.weatherMiddleBlockWidth; minimum: 16; maximum: 180; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherMiddleBlockWidth"; settingsObject: settings; saveOnEdit: true }
}
        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
    width: parent.width
    height: 30
    spacing: 8
    label: "Правый · ветер"
    labelWidth: 210
                SettingsNumberField { id: weatherRightBlockWidthField; width: 100; height: 30; value: Config.weatherWindColumnWidth; minimum: 60; maximum: 300; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherWindColumnWidth"; settingsObject: settings; saveOnEdit: true }
}
    }

    SettingsGroup {
                visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Выравнивание блоков"
        changeKeys: ({ keys: ["weatherLeftBlockAlignment", "weatherMiddleBlockAlignment", "weatherRightBlockAlignment"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
    width: parent.width
    height: 30
    spacing: 8
    label: "Левый · температура"
    labelWidth: 210
                SettingsComboBox {
                    id: weatherLeftAlignmentCombo; width: 150; height: 30
                    model: ["Слева", "По центру", "Справа"]
                    currentIndex: ["left", "center", "right"].indexOf(Config.weatherLeftBlockAlignment) >= 0 ? ["left", "center", "right"].indexOf(Config.weatherLeftBlockAlignment) : 1
                    onItemChosen: index => { Config.weatherLeftBlockAlignment = ["left", "center", "right"][index]; settings.save() }
                    Connections { target: Config; function onWeatherLeftBlockAlignmentChanged() { weatherLeftAlignmentCombo.currentIndex = ["left", "center", "right"].indexOf(Config.weatherLeftBlockAlignment) >= 0 ? ["left", "center", "right"].indexOf(Config.weatherLeftBlockAlignment) : 1 } }
                }
}
        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
    width: parent.width
    height: 30
    spacing: 8
    label: "Средний · иконка"
    labelWidth: 210
                SettingsComboBox {
                    id: weatherMiddleAlignmentCombo; width: 150; height: 30
                    model: ["Слева", "По центру", "Справа"]
                    currentIndex: ["left", "center", "right"].indexOf(Config.weatherMiddleBlockAlignment) >= 0 ? ["left", "center", "right"].indexOf(Config.weatherMiddleBlockAlignment) : 1
                    onItemChosen: index => { Config.weatherMiddleBlockAlignment = ["left", "center", "right"][index]; settings.save() }
                    Connections { target: Config; function onWeatherMiddleBlockAlignmentChanged() { weatherMiddleAlignmentCombo.currentIndex = ["left", "center", "right"].indexOf(Config.weatherMiddleBlockAlignment) >= 0 ? ["left", "center", "right"].indexOf(Config.weatherMiddleBlockAlignment) : 1 } }
                }
}
        SettingsRow {
    visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
    width: parent.width
    height: 30
    spacing: 8
    label: "Правый · ветер"
    labelWidth: 210
                SettingsComboBox {
                    id: weatherRightAlignmentCombo; width: 150; height: 30
                    model: ["Слева", "По центру", "Справа"]
                    currentIndex: ["left", "center", "right"].indexOf(Config.weatherRightBlockAlignment) >= 0 ? ["left", "center", "right"].indexOf(Config.weatherRightBlockAlignment) : 2
                    onItemChosen: index => { Config.weatherRightBlockAlignment = ["left", "center", "right"][index]; settings.save() }
                    Connections { target: Config; function onWeatherRightBlockAlignmentChanged() { weatherRightAlignmentCombo.currentIndex = ["left", "center", "right"].indexOf(Config.weatherRightBlockAlignment) >= 0 ? ["left", "center", "right"].indexOf(Config.weatherRightBlockAlignment) : 2 } }
                }
}
    }

    SettingsGroup {
                visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Иконка текущей погоды"
        changeKeys: ({ keys: ["weatherIconSize", "weatherIconX", "weatherIconY", "weatherIconPlacement"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            label: "Расположение"
            labelWidth: 210
            visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
            width: parent.width
            height: 30
            spacing: 8

            SettingsComboBox {
                id: weatherIconPlacementCombo; width: 150; height: 30
                model: ["Слева", "По центру", "Скрыть"]
                currentIndex: ["left", "center", "off"].indexOf(Config.weatherIconPlacement) >= 0 ? ["left", "center", "off"].indexOf(Config.weatherIconPlacement) : 1
                onItemChosen: index => { Config.weatherIconPlacement = ["left", "center", "off"][index]; settings.save() }
                Connections { target: Config; function onWeatherIconPlacementChanged() { weatherIconPlacementCombo.currentIndex = ["left", "center", "off"].indexOf(Config.weatherIconPlacement) >= 0 ? ["left", "center", "off"].indexOf(Config.weatherIconPlacement) : 1 } }
            }
        }
        Row { visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1; width: parent.width; height: 24; spacing: 8
            Item { width: 210; height: 24 }
            Text { width: 70; text: "X"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            Text { width: 70; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            Text { width: 70; text: "Размер"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        }
        SettingsRow {
            label: "Иконка"
            labelWidth: 210
            controlSpacing: 8
            visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
            width: parent.width
            height: 30
            spacing: 8

            SettingsNumberField { id: weatherIconXField; width: 70; height: 30; value: Config.weatherIconX; minimum: 0; maximum: 500; step: 1; wheelStep: 1; compact: true; fieldWidth: 70; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherIconX"; settingsObject: settings; saveOnEdit: true }
            SettingsNumberField { id: weatherIconYField; width: 70; height: 30; value: Config.weatherIconY; minimum: -100; maximum: 100; step: 1; wheelStep: 1; compact: true; fieldWidth: 70; fieldFontSize: 11; inputMethodHints: Qt.ImhFormattedNumbersOnly; targetObject: Config; targetProperty: "weatherIconY"; settingsObject: settings; saveOnEdit: true }
            SettingsNumberField { id: weatherIconSizeField; width: 70; height: 30; value: Config.weatherIconSize; minimum: 16; maximum: 128; step: 1; wheelStep: 1; compact: true; fieldWidth: 70; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherIconSize"; settingsObject: settings; saveOnEdit: true }
        }
    }



    SettingsGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Ширина описания"
        changeKeys: ({ keys: ["weatherDescriptionWidth"] })
        padding: 8
        contentSpacing: 6
        SettingsRow {
            label: "Описание"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField { id: weatherDescriptionWidthField; width: 70; height: 30; value: Config.weatherDescriptionWidth; minimum: 20; maximum: 400; step: 1; wheelStep: 1; compact: true; fieldWidth: 70; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherDescriptionWidth"; settingsObject: settings; saveOnEdit: true }
        }
    }

    SettingsGroup {
                visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Температура комфорта"
        changeKeys: ({ keys: ["weatherShowComfort", "weatherComfortHeight", "weatherComfortOutlineColor", "weatherComfortOutlineWidth"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            label: "Показывать"
            labelWidth: 210

            visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
            width: parent.width
            height: 30
            spacing: 8

            SettingsCheckBox {
                id: weatherShowComfortCheckBox
                width: 24; height: 30; indicatorOnly: true; checked: Config.weatherShowComfort
                onToggled: { Config.weatherShowComfort = checked; settings.save() }
                Connections { target: Config; function onWeatherShowComfortChanged() { weatherShowComfortCheckBox.checked = Config.weatherShowComfort } }
            }
        }
        MorphGeometry {
            id: weatherComfortOptionsMorph
            width: parent.width
            enabled: Config.weatherShowComfort
            clip: true
            visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
                && (Config.weatherShowComfort || normalizedProgress > 0.001)
            fromGeometry: Qt.rect(0, 0, parent.width, 0)
            toGeometry: Qt.rect(0, 0, parent.width, weatherComfortOptionsContent.implicitHeight)
            progress: Config.weatherShowComfort ? 1 : 0
            animationDuration: Config.animationDuration(180, "appearance")
            animationEasing: Config.animationEasingType("ease-out", Config.weatherShowComfort ? "enter" : "exit")

            Column {
                id: weatherComfortOptionsContent
                width: parent.width
                spacing: 6

            SettingsColorField { visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1; width: parent.width; label: "Цвет обводки"; value: String(Config.weatherComfortOutlineColor); targetObject: Config; targetProperty: "weatherComfortOutlineColor"; settingsObject: settings; saveOnEdit: true; allowAlpha: false; allowTransparent: false; labelWidth: 210; fieldWidth: 120 }
            SettingsRow {
            label: "Толщина обводки"
            labelWidth: 210
            visible: host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
            width: parent.width
            height: 30
            spacing: 8

                SettingsNumberField { id: weatherComfortOutlineWidthField; width: 100; height: 30; value: Config.weatherComfortOutlineWidth; minimum: 0; maximum: 4; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherComfortOutlineWidth"; settingsObject: settings; saveOnEdit: true }
            }


            }
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 1
        settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        heading: "Базовая геометрия блоков"
        changeKeys: ({ keys: ["weatherTempX", "weatherComfortY", "weatherWindColumnX", "weatherWindColumnY", "weatherPressureY", "weatherPressureValueWidth"] })
        padding: 8
        contentSpacing: 6
        SettingsDescription {
            width: parent.width
            text: "Эти поля задают базовое положение и размеры блоков. Точные координаты отдельных надписей находятся в таблице текста."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }
        SettingsRow {
            label: "Блок температуры · X"
            labelWidth: 210
            width: parent.width; height: 30; spacing: 8
            SettingsNumberField { width: 100; height: 30; value: Config.weatherTempX; minimum: 0; maximum: 200; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherTempX"; settingsObject: settings; saveOnEdit: true }
        }
        SettingsRow {
            label: "Блок комфорта · Y"
            labelWidth: 210
            width: parent.width; height: 30; spacing: 8
            SettingsNumberField { width: 100; height: 30; value: Config.weatherComfortY; minimum: -20; maximum: 100; step: 1; wheelStep: 1; compact: true; fieldWidth: 100; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherComfortY"; settingsObject: settings; saveOnEdit: true }
        }
        SettingsRow {
            label: "Колонка ветра · X/Y"
            labelWidth: 210
            width: parent.width; height: 30; spacing: 8
            SettingsNumberField { width: 70; height: 30; value: Config.weatherWindColumnX; minimum: 0; maximum: 500; step: 1; wheelStep: 1; compact: true; fieldWidth: 70; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherWindColumnX"; settingsObject: settings; saveOnEdit: true }
            SettingsNumberField { width: 70; height: 30; value: Config.weatherWindColumnY; minimum: -100; maximum: 100; step: 1; wheelStep: 1; compact: true; fieldWidth: 70; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherWindColumnY"; settingsObject: settings; saveOnEdit: true }
        }
        SettingsRow {
            label: "Блок давления · Y / ширина"
            labelWidth: 210
            width: parent.width; height: 30; spacing: 8
            SettingsNumberField { width: 70; height: 30; value: Config.weatherPressureY; minimum: 0; maximum: 100; step: 1; wheelStep: 1; compact: true; fieldWidth: 70; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherPressureY"; settingsObject: settings; saveOnEdit: true }
            SettingsNumberField { width: 70; height: 30; value: Config.weatherPressureValueWidth; minimum: 20; maximum: 180; step: 1; wheelStep: 1; compact: true; fieldWidth: 70; fieldFontSize: 11; targetObject: Config; targetProperty: "weatherPressureValueWidth"; settingsObject: settings; saveOnEdit: true }
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2
        width: parent.width
        showFrame: true
        heading: "Почасовой блок"
        changeKeys: ({ keys: ["weatherHourlyCount", "weatherHourlyTopPadding", "weatherHourlyIconWidth", "weatherHourlyIconY"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            label: "Количество часов"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField { width: 58; height: 30; value: Config.weatherHourlyCount; minimum: 1; maximum: 12; step: 1; wheelStep: 1; compact: true; fieldWidth: 58; fieldFontSize: 10; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherHourlyCount"; settingsObject: settings; saveOnEdit: true }
        }
        SettingsRow {
            label: "Верхний отступ"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField { width: 58; height: 30; value: Config.weatherHourlyTopPadding; minimum: 0; maximum: 40; step: 1; wheelStep: 1; compact: true; fieldWidth: 58; fieldFontSize: 10; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherHourlyTopPadding"; settingsObject: settings; saveOnEdit: true }
        }
        SettingsRow {
            label: "Иконка · Y / сторона"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField { width: 58; height: 30; value: Config.weatherHourlyIconY; minimum: 0; maximum: 120; step: 1; wheelStep: 1; compact: true; fieldWidth: 58; fieldFontSize: 10; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherHourlyIconY"; settingsObject: settings; saveOnEdit: true }
            SettingsNumberField { width: 58; height: 30; value: Config.weatherHourlyIconWidth; minimum: 16; maximum: 90; step: 1; wheelStep: 1; compact: true; fieldWidth: 58; fieldFontSize: 10; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherHourlyIconWidth"; settingsObject: settings; saveOnEdit: true }
        }
    }

    SettingsTextGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 2
        settingsSearchSubTabIndex: 2
        width: parent.width
        heading: "Текст почасового прогноза"
        changeKeys: ({ keys: ["weatherHourlyDayFont", "weatherHourlyDayFontSize", "weatherHourlyDayColor", "weatherHourlyDayX", "weatherHourlyDayY", "weatherHourlyTempFont", "weatherHourlyTempFontSize", "weatherHourlyTempColor", "weatherHourlyTempX", "weatherHourlyTempY"] })
        padding: 8
        contentSpacing: 3
        SettingsDescription {
            width: parent.width
            text: "Пустой шрифт использует системный шрифт. Пустой цвет сохраняет исходную окраску текста по умолчанию. Размеры адаптируются к ширине ячейки прогноза."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Время"
            showColumnHeaders: true
            targetObject: Config; settingsObject: settings
            fontFamilyProperty: "weatherHourlyDayFont"; fontSizeProperty: "weatherHourlyDayFontSize"
            colorProperty: "weatherHourlyDayColor"; offsetXProperty: "weatherHourlyDayX"; offsetYProperty: "weatherHourlyDayY"
            colorFallback: Config.tempZero; fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 32; offsetXMinimum: -100; offsetXMaximum: 100; offsetYMinimum: 0; offsetYMaximum: 120
            searchPrefix: "weather-hourly-time"; searchKeywords: "weather hourly forecast time hour время почасовой прогноз"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Температура"
            targetObject: Config; settingsObject: settings
            fontFamilyProperty: "weatherHourlyTempFont"; fontSizeProperty: "weatherHourlyTempFontSize"
            colorProperty: "weatherHourlyTempColor"; offsetXProperty: "weatherHourlyTempX"; offsetYProperty: "weatherHourlyTempY"
            colorFallback: Config.tempZero; fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 32; offsetXMinimum: -100; offsetXMaximum: 100; offsetYMinimum: 0; offsetYMaximum: 150
            searchPrefix: "weather-hourly-temperature"; searchKeywords: "weather hourly forecast temperature температура почасовой прогноз"
        }
    }

    SettingsGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 3
        settingsSearchSubTabIndex: 3
        width: parent.width
        showFrame: true
        heading: "Дневной прогноз"
        changeKeys: ({ keys: ["weatherDailyCount", "weatherDailyTopPadding", "weatherDailyIconWidth", "weatherDailyIconY"] })
        padding: 8
        contentSpacing: 6

        SettingsRow {
            label: "Количество дней"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField { width: 58; height: 30; value: Config.weatherDailyCount; minimum: 1; maximum: 4; step: 1; wheelStep: 1; compact: true; fieldWidth: 58; fieldFontSize: 10; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherDailyCount"; settingsObject: settings; saveOnEdit: true }
        }
        SettingsRow {
            label: "Верхний отступ"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField { width: 58; height: 30; value: Config.weatherDailyTopPadding; minimum: 0; maximum: 40; step: 1; wheelStep: 1; compact: true; fieldWidth: 58; fieldFontSize: 10; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherDailyTopPadding"; settingsObject: settings; saveOnEdit: true }
        }
        SettingsRow {
            label: "Иконка · Y / сторона"
            labelWidth: 210
            width: parent.width
            height: 30
            spacing: 8
            SettingsNumberField { width: 58; height: 30; value: Config.weatherDailyIconY; minimum: 0; maximum: 120; step: 1; wheelStep: 1; compact: true; fieldWidth: 58; fieldFontSize: 10; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherDailyIconY"; settingsObject: settings; saveOnEdit: true }
            SettingsNumberField { width: 58; height: 30; value: Config.weatherDailyIconWidth; minimum: 16; maximum: 90; step: 1; wheelStep: 1; compact: true; fieldWidth: 58; fieldFontSize: 10; inputMethodHints: Qt.ImhDigitsOnly; targetObject: Config; targetProperty: "weatherDailyIconWidth"; settingsObject: settings; saveOnEdit: true }
        }
    }

    SettingsTextGroup {
        visible: host && host.currentPageId === "weather" && host.currentPageSubTabIndex === 3
        settingsSearchSubTabIndex: 3
        width: parent.width
        heading: "Текст дневного прогноза"
        changeKeys: ({ keys: ["weatherDailyDayFont", "weatherDailyDayFontSize", "weatherDailyDayColor", "weatherDailyDayX", "weatherDailyDayY", "weatherDailyHighTempFont", "weatherDailyHighTempFontSize", "weatherDailyHighTempColor", "weatherDailyHighTempX", "weatherDailyHighTempY", "weatherDailyLowTempFont", "weatherDailyLowTempFontSize", "weatherDailyLowTempColor", "weatherDailyLowTempX", "weatherDailyLowTempY"] })
        padding: 8
        contentSpacing: 3
        SettingsDescription {
            width: parent.width
            text: "Пустой шрифт использует системный шрифт. Пустой цвет сохраняет динамическую температурную окраску; координаты X/Y смещают соответствующую надпись. Размеры адаптируются к ширине ячейки."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "День"
            showColumnHeaders: true
            targetObject: Config; settingsObject: settings
            fontFamilyProperty: "weatherDailyDayFont"; fontSizeProperty: "weatherDailyDayFontSize"
            colorProperty: "weatherDailyDayColor"; offsetXProperty: "weatherDailyDayX"; offsetYProperty: "weatherDailyDayY"
            colorFallback: Config.tempZero; fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 32; offsetXMinimum: -100; offsetXMaximum: 100; offsetYMinimum: 0; offsetYMaximum: 120
            searchPrefix: "weather-daily-day"; searchKeywords: "weather daily forecast date day день дата дневной прогноз"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Дневная температура"
            targetObject: Config; settingsObject: settings
            fontFamilyProperty: "weatherDailyHighTempFont"; fontSizeProperty: "weatherDailyHighTempFontSize"
            colorProperty: "weatherDailyHighTempColor"; offsetXProperty: "weatherDailyHighTempX"; offsetYProperty: "weatherDailyHighTempY"
            colorFallback: Config.tempZero; fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 32; offsetXMinimum: -100; offsetXMaximum: 100; offsetYMinimum: 0; offsetYMaximum: 150
            searchPrefix: "weather-daily-high-temperature"; searchKeywords: "weather daily forecast high maximum temperature дневная температура максимум"
        }
        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Ночная температура"
            targetObject: Config; settingsObject: settings
            fontFamilyProperty: "weatherDailyLowTempFont"; fontSizeProperty: "weatherDailyLowTempFontSize"
            colorProperty: "weatherDailyLowTempColor"; offsetXProperty: "weatherDailyLowTempX"; offsetYProperty: "weatherDailyLowTempY"
            colorFallback: Config.tempZero; fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 6; fontSizeMaximum: 32; offsetXMinimum: -100; offsetXMaximum: 100; offsetYMinimum: 0; offsetYMaximum: 180
            searchPrefix: "weather-daily-low-temperature"; searchKeywords: "weather daily forecast low minimum temperature ночная температура минимум"
        }
    }

}
