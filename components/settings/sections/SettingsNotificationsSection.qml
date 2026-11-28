import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"

Column {
    id: root

    property var host
    property var settings: Settings
    property string pageId: "notifications"

    visible: host && host.currentPageId === root.pageId
    width: parent ? parent.width : 0
    spacing: 10

    SettingsNotificationsDndSection {
        visible: root.pageId === "notificationsDnd" && root.host && root.host.currentPageId === root.pageId
        width: parent.width
        host: root.host
        settings: root.settings
        pageId: root.pageId
    }

    SettingsGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 0
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsDoNotDisturb"] })
        heading: "Режим Не беспокоить"
        settingsSearchSubTabIndex: 0
        padding: 8
        contentSpacing: 6

        SettingsCheckBox {
            id: notificationsDoNotDisturbCheck
            width: parent.width
            height: 28
            text: "Не беспокоить"
            checked: Config.notificationsDoNotDisturb
            settingsSearchId: "notifications-do-not-disturb"
            settingsSearchLabel: "Не беспокоить: скрывать всплывающие уведомления"
            settingsSearchKeywords: "уведомления режим тишина dnd do not disturb подавлять скрывать без звука"
            settingsSearchSubTabIndex: 0
            onToggled: {
                Config.notificationsDoNotDisturb = checked
                root.settings.save()
            }
            Connections {
                target: Config
                function onNotificationsDoNotDisturbChanged() {
                    notificationsDoNotDisturbCheck.checked = Config.notificationsDoNotDisturb
                }
            }
        }
        SettingsDescription {
            width: parent.width
            text: "Входящие уведомления продолжают приниматься, но всплывающие карточки не показываются. Последние уведомления доступны в истории Dashboard; история ограничена 200 записями и хранится только в оперативной памяти, без записи содержимого на диск."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
                visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 0
settingsSearchSubTabIndex: 0
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsDefaultTimeout", "notificationsCriticalTimeout", "notificationsShowTimeoutIndicator", "notificationsTimeoutIndicatorColor", "notificationsTimeoutIndicatorStyle", "notificationsTimeoutIndicatorDirection"] })
        heading: "Тайм-ауты"
        padding: 8
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Модуль управляет приёмом и показом карточек. В Quickshell 0.3.1 служба org.freedesktop.Notifications имеет процессный жизненный цикл: выключение модуля скрывает карточки и отклоняет новые уведомления, но не освобождает D-Bus-имя. Чтобы передать его другому серверу уведомлений, нужно завершить Quickshell."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsDescription {
            width: parent.width
            text: "Время указывается в секундах. Значение 0 отключает автоматическое закрытие. Явный тайм-аут, переданный приложением, имеет приоритет."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Обычные уведомления (с)"
            labelWidth: 220
            labelElide: Text.ElideRight

            SettingsNumberField {
                width: 100
                height: 30
                value: Math.round(Config.notificationsDefaultTimeout / 1000)
                settingsSearchId: "notifications-default-timeout"
                settingsSearchLabel: "Время показа обычных уведомлений"
                settingsSearchKeywords: "уведомления автоматическое закрытие длительность секунды таймер timeout"
                minimum: 0
                maximum: 120
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                onValueEdited: value => {
                    Config.notificationsDefaultTimeout = Math.round(value * 1000)
                    root.settings.save()
                }
            }
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Критические уведомления (с)"
            labelWidth: 220
            labelElide: Text.ElideRight

            SettingsNumberField {
                width: 100
                height: 30
                value: Math.round(Config.notificationsCriticalTimeout / 1000)
                settingsSearchId: "notifications-critical-timeout"
                settingsSearchLabel: "Время показа критических уведомлений"
                settingsSearchKeywords: "уведомления критические срочные автоматическое закрытие длительность секунды таймер timeout urgency"
                minimum: 0
                maximum: 120
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                onValueEdited: value => {
                    Config.notificationsCriticalTimeout = Math.round(value * 1000)
                    root.settings.save()
                }
            }
        }

        SettingsDescription {
            width: parent.width
            text: "По умолчанию критические уведомления не закрываются автоматически."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsCheckBox {
            id: notificationsShowTimeoutIndicatorCheck
            width: parent.width
            height: 28
            text: "Показывать время до закрытия"
            settingsSearchId: "notifications-timeout-indicator-visible"
            settingsSearchLabel: "Показывать индикатор оставшегося времени уведомления"
            settingsSearchKeywords: "уведомления таймер обратный отсчёт полоса рамка progress countdown"
            checked: Config.notificationsShowTimeoutIndicator
            onToggled: { Config.notificationsShowTimeoutIndicator = checked; root.settings.save() }
            Connections { target: Config; function onNotificationsShowTimeoutIndicatorChanged() { notificationsShowTimeoutIndicatorCheck.checked = Config.notificationsShowTimeoutIndicator } }
        }
        SettingsDescription {
            width: parent.width
            text: "Индикатор показывает оставшееся время до автоматического закрытия. При наведении на карточку отсчёт приостанавливается."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Вид индикатора"
            labelWidth: 220
            labelElide: Text.ElideRight
            SettingsComboBox {
                id: notificationsTimeoutIndicatorStyleCombo
                width: 140
                height: 30
                model: ["Полоса", "Рамка"]
                currentIndex: Config.notificationsTimeoutIndicatorStyle === "border" ? 1 : 0
                settingsSearchId: "notifications-timeout-indicator-style"
                settingsSearchLabel: "Вид индикатора оставшегося времени"
                settingsSearchKeywords: "уведомления таймер обратный отсчёт полоса рамка периметр border outline style"
                onItemChosen: index => {
                    Config.notificationsTimeoutIndicatorStyle = index === 1 ? "border" : "bar"
                    root.settings.save()
                }
            }
        }
        Connections {
            target: Config
            function onNotificationsTimeoutIndicatorStyleChanged() {
                notificationsTimeoutIndicatorStyleCombo.currentIndex = Config.notificationsTimeoutIndicatorStyle === "border" ? 1 : 0
            }
        }
        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            visible: Config.notificationsTimeoutIndicatorStyle === "border"
            label: "Направление рамки"
            labelWidth: 220
            labelElide: Text.ElideRight
            SettingsComboBox {
                id: notificationsTimeoutIndicatorDirectionCombo
                width: 180
                height: 30
                model: ["По часовой стрелке", "Против часовой стрелки"]
                currentIndex: Config.notificationsTimeoutIndicatorDirection === "counterclockwise" ? 1 : 0
                settingsSearchId: "notifications-timeout-indicator-direction"
                settingsSearchLabel: "Направление исчезновения рамки уведомления"
                settingsSearchKeywords: "уведомления таймер рамка направление по часовой против часовой clockwise counterclockwise reverse обратное периметр"
                onItemChosen: index => {
                    Config.notificationsTimeoutIndicatorDirection = index === 1 ? "counterclockwise" : "clockwise"
                    root.settings.save()
                }
            }
        }
        Connections {
            target: Config
            function onNotificationsTimeoutIndicatorDirectionChanged() {
                notificationsTimeoutIndicatorDirectionCombo.currentIndex = Config.notificationsTimeoutIndicatorDirection === "counterclockwise" ? 1 : 0
            }
        }
        SettingsColorField {
            width: parent.width
            label: "Цвет индикатора"
            value: String(Config.notificationsTimeoutIndicatorColor || Config.accent)
            targetObject: Config
            targetProperty: "notificationsTimeoutIndicatorColor"
            settingsObject: root.settings
            saveOnEdit: true
            allowAlpha: false
            allowTransparent: false
            labelWidth: 220
            fieldWidth: 120
            settingsSearchId: "notifications-timeout-indicator-color"
            settingsSearchLabel: "Цвет полосы или рамки оставшегося времени уведомления"
            settingsSearchKeywords: "уведомления countdown таймер цвет полоска рамка progress accent"
        }
        SettingsDescription {
            width: parent.width
            text: "Пустое значение использует основной цвет темы. Цвет применяется и к полосе, и к рамке. Для рамки можно выбрать направление обхода."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
                visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsCardSpacing", "notificationsImageHeight", "notificationsShowAppIcon", "notificationsShowBodyImages", "notificationsShowProgress"] })
        heading: "Интервалы и изображения"
        padding: 8
        contentSpacing: 6

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Расстояние между карточками"
            labelWidth: 220
            labelElide: Text.ElideRight

            SettingsNumberField {
                value: Config.notificationsCardSpacing
                settingsSearchId: "notifications-card-spacing"
                settingsSearchLabel: "Расстояние между карточками уведомлений"
                settingsSearchKeywords: "уведомления интервалы отступ промежуток расстояние карточки stack"
                minimum: 0
                maximum: 32
                step: 1
                wheelStep: 1
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                targetObject: Config
                targetProperty: "notificationsCardSpacing"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Максимальная высота превью"
            labelWidth: 220
            labelElide: Text.ElideRight

            SettingsNumberField {
                value: Config.notificationsImageHeight
                settingsSearchId: "notifications-image-height"
                settingsSearchLabel: "Максимальная высота изображения в уведомлении"
                settingsSearchKeywords: "уведомления изображение картинка фото превью высота body image"
                minimum: 0
                maximum: 320
                step: 8
                wheelStep: 8
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                targetObject: Config
                targetProperty: "notificationsImageHeight"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }
    }

    SettingsGroup {
                visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 1
settingsSearchSubTabIndex: 1
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsShowAppIcon", "notificationsShowAppIconBackground", "notificationsShowBodyImages", "notificationsShowProgress"] })
        heading: "Элементы карточки"
        padding: 8
        contentSpacing: 4

        SettingsCheckBox {
            id: notificationsShowAppIconCheck
            width: parent.width
            height: 28
            text: "Показывать иконку приложения"
            settingsSearchId: "notifications-show-app-icon"
            settingsSearchLabel: "Показывать иконку приложения в уведомлении"
            settingsSearchKeywords: "уведомления иконка значок приложение app icon leading visual"
            checked: Config.notificationsShowAppIcon
            onToggled: { Config.notificationsShowAppIcon = checked; root.settings.save() }
            Connections { target: Config; function onNotificationsShowAppIconChanged() { notificationsShowAppIconCheck.checked = Config.notificationsShowAppIcon } }
        }
        SettingsCheckBox {
            id: notificationsShowAppIconBackgroundCheck
            width: parent.width
            height: 28
            text: "Показывать фон под иконкой приложения"
            settingsSearchId: "notifications-show-app-icon-background"
            settingsSearchLabel: "Показывать фон под иконкой приложения в уведомлении"
            settingsSearchKeywords: "уведомления иконка значок фон подложка убрать отключить прозрачный прозрачность app icon background"
            checked: Config.notificationsShowAppIconBackground
            enabled: Config.notificationsShowAppIcon
            onToggled: { Config.notificationsShowAppIconBackground = checked; root.settings.save() }
            Connections { target: Config; function onNotificationsShowAppIconBackgroundChanged() { notificationsShowAppIconBackgroundCheck.checked = Config.notificationsShowAppIconBackground } }
        }
        SettingsCheckBox {
            id: notificationsShowBodyImagesCheck
            width: parent.width
            height: 28
            text: "Показывать изображения в сообщениях"
            settingsSearchId: "notifications-show-body-images"
            settingsSearchLabel: "Показывать изображения в тексте уведомления"
            settingsSearchKeywords: "уведомления изображения фотографии картинки вложения body image preview"
            checked: Config.notificationsShowBodyImages
            onToggled: { Config.notificationsShowBodyImages = checked; root.settings.save() }
            Connections { target: Config; function onNotificationsShowBodyImagesChanged() { notificationsShowBodyImagesCheck.checked = Config.notificationsShowBodyImages } }
        }
        SettingsCheckBox {
            id: notificationsShowProgressCheck
            width: parent.width
            height: 28
            text: "Показывать индикатор прогресса"
            settingsSearchId: "notifications-show-progress"
            settingsSearchLabel: "Показывать индикатор прогресса уведомления"
            settingsSearchKeywords: "уведомления progress bar прогресс загрузка процент progress hint"
            checked: Config.notificationsShowProgress
            onToggled: { Config.notificationsShowProgress = checked; root.settings.save() }
            Connections { target: Config; function onNotificationsShowProgressChanged() { notificationsShowProgressCheck.checked = Config.notificationsShowProgress } }
        }
    }
    SettingsGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 1
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsSummaryFont", "notificationsSummaryFontSize", "notificationsSummaryColor", "notificationsLeadingVisualSize"] })
        heading: "Заголовок и иконка"
        settingsSearchSubTabIndex: 1
        padding: 8
        contentSpacing: 6

        SettingsFontField {
            width: parent.width
            height: 30
            label: "Шрифт заголовка"
            settingsSearchId: "notifications-summary-font"
            settingsSearchLabel: "Шрифт заголовка уведомления"
            settingsSearchKeywords: "уведомления заголовок summary title typography семейство гарнитура font"
            value: Config.notificationsSummaryFont
            targetObject: Config
            targetProperty: "notificationsSummaryFont"
            settingsObject: root.settings
            saveOnEdit: true
            labelWidth: 220
            fieldWidth: 150
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Размер заголовка"
            labelWidth: 220
            labelElide: Text.ElideRight

            SettingsNumberField {
                width: 100
                height: 30
                value: Config.notificationsSummaryFontSize
                settingsSearchId: "notifications-summary-font-size"
                settingsSearchLabel: "Размер заголовка уведомления"
                settingsSearchKeywords: "уведомления заголовок summary title размер кегль px"
                minimum: 8
                maximum: 32
                step: 1
                wheelStep: 1
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config
                targetProperty: "notificationsSummaryFontSize"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }

        SettingsColorField {
            width: parent.width
            label: "Цвет заголовка"
            settingsSearchId: "notifications-summary-color"
            settingsSearchLabel: "Цвет заголовка уведомления"
            settingsSearchKeywords: "уведомления заголовок summary title цвет текста typography"
            value: String(Config.notificationsSummaryColor || Config.text)
            targetObject: Config
            targetProperty: "notificationsSummaryColor"
            settingsObject: root.settings
            saveOnEdit: true
            allowAlpha: true
            allowTransparent: false
            labelWidth: 220
            fieldWidth: 120
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Размер иконки / аватара"
            labelWidth: 220
            labelElide: Text.ElideRight

            SettingsNumberField {
                width: 100
                height: 30
                value: Config.notificationsLeadingVisualSize
                settingsSearchId: "notifications-leading-visual-size"
                settingsSearchLabel: "Размер иконки или аватара уведомления"
                settingsSearchKeywords: "уведомления иконка аватар изображение размер ведущий элемент leading visual"
                minimum: 24
                maximum: 72
                step: 2
                wheelStep: 2
                decimals: 0
                compact: true
                fieldWidth: 100
                fieldFontSize: 11
                inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config
                targetProperty: "notificationsLeadingVisualSize"
                settingsObject: root.settings
                saveOnEdit: true
            }
        }

        SettingsDescription {
            width: parent.width
            text: "Пустой шрифт использует системный. Размер иконки применяется одинаково к иконкам приложений, аватарам и ведущим изображениям."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 1
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsAppNameFont", "notificationsAppNameFontSize", "notificationsAppNameColor", "notificationsAppNameBold"] })
        heading: "Название приложения"
        settingsSearchSubTabIndex: 1
        padding: 8
        contentSpacing: 6

        SettingsFontField {
            width: parent.width
            height: 30
            label: "Шрифт названия"
            settingsSearchId: "notifications-app-name-font"
            settingsSearchLabel: "Шрифт названия приложения в уведомлении"
            settingsSearchKeywords: "уведомления приложение имя app name source label font шрифт"
            value: Config.notificationsAppNameFont
            targetObject: Config
            targetProperty: "notificationsAppNameFont"
            settingsObject: root.settings
            saveOnEdit: true
            labelWidth: 220
            fieldWidth: 150
        }
        SettingsRow {
            width: parent.width
            height: 30
            label: "Размер названия"
            labelWidth: 220
            labelElide: Text.ElideRight
            SettingsNumberField {
                width: 100; height: 30; value: Config.notificationsAppNameFontSize
                settingsSearchId: "notifications-app-name-font-size"
                settingsSearchLabel: "Размер названия приложения в уведомлении"
                settingsSearchKeywords: "уведомления приложение имя app name source размер кегль"
                minimum: 8; maximum: 24; step: 1; wheelStep: 1; decimals: 0
                compact: true; fieldWidth: 100; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config; targetProperty: "notificationsAppNameFontSize"
                settingsObject: root.settings; saveOnEdit: true
            }
        }
        SettingsColorField {
            width: parent.width
            label: "Цвет названия"
            settingsSearchId: "notifications-app-name-color"
            settingsSearchLabel: "Цвет названия приложения в уведомлении"
            settingsSearchKeywords: "уведомления приложение имя app name источник цвет текста"
            value: String(Config.notificationsAppNameColor || Config.text)
            targetObject: Config; targetProperty: "notificationsAppNameColor"
            settingsObject: root.settings; saveOnEdit: true
            allowAlpha: true; allowTransparent: false
            labelWidth: 220; fieldWidth: 120
        }
        SettingsCheckBox {
            width: parent.width; height: 28
            text: "Полужирное начертание"
            settingsSearchId: "notifications-app-name-bold"
            settingsSearchLabel: "Полужирное название приложения в уведомлении"
            settingsSearchKeywords: "уведомления приложение имя app name жирный bold начертание вес шрифта"
            checked: Config.notificationsAppNameBold
            onToggled: { Config.notificationsAppNameBold = checked; root.settings.save() }
        }
        SettingsDescription {
            width: parent.width
            text: "Пустой шрифт и цвет используют системное семейство и активный цвет текста."
            color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 1
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsLeadingVisualRadius"] })
        heading: "Скругление иконки / аватара"
        settingsSearchSubTabIndex: 1
        padding: 8
        contentSpacing: 6
        SettingsRow {
            width: parent.width; height: 30
            label: "Радиус скругления"; labelWidth: 220; labelElide: Text.ElideRight
            SettingsNumberField {
                width: 100; height: 30; value: Config.notificationsLeadingVisualRadius
                settingsSearchId: "notifications-leading-visual-radius"
                settingsSearchLabel: "Скругление углов иконки или аватара"
                settingsSearchKeywords: "уведомления иконка аватар радиус скругление corners border radius rounded"
                minimum: 0; maximum: 36; step: 1; wheelStep: 1; decimals: 0
                compact: true; fieldWidth: 100; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config; targetProperty: "notificationsLeadingVisualRadius"
                settingsObject: root.settings; saveOnEdit: true
            }
        }
        SettingsDescription { width: parent.width; text: "0 — квадратные углы; максимальный радиус автоматически ограничивается половиной размера изображения."; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(9); wrapMode: Text.WordWrap }
    }

    SettingsGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 1
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsCardPadding"] })
        heading: "Внутренние отступы карточки"
        settingsSearchSubTabIndex: 1
        padding: 8
        contentSpacing: 6
        SettingsRow {
            width: parent.width; height: 30
            label: "Отступ от краёв"; labelWidth: 220; labelElide: Text.ElideRight
            SettingsNumberField {
                width: 100; height: 30; value: Config.notificationsCardPadding
                settingsSearchId: "notifications-card-padding"
                settingsSearchLabel: "Внутренние отступы карточки уведомления"
                settingsSearchKeywords: "уведомления карточка padding внутренний отступ поля расстояние до краёв"
                minimum: 0; maximum: 32; step: 1; wheelStep: 1; decimals: 0
                compact: true; fieldWidth: 100; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config; targetProperty: "notificationsCardPadding"
                settingsObject: root.settings; saveOnEdit: true
            }
        }
    }

    SettingsGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 1
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsBodyFont", "notificationsBodyFontSize", "notificationsBodyColor"] })
        heading: "Основной текст уведомления"
        settingsSearchSubTabIndex: 1
        padding: 8
        contentSpacing: 6
        SettingsFontField {
            width: parent.width
            height: 30
            label: "Шрифт основного текста"
            value: Config.notificationsBodyFont
            targetObject: Config
            targetProperty: "notificationsBodyFont"
            settingsObject: root.settings
            saveOnEdit: true
            labelWidth: 220
            fieldWidth: 150
            placeholderText: "Системный шрифт"
            settingsSearchId: "notifications-body-font"
            settingsSearchLabel: "Шрифт основного текста уведомления"
            settingsSearchKeywords: "основной текст тело сообщения уведомления шрифт family body font"
        }
        SettingsRow {
            width: parent.width; height: 30
            label: "Размер текста"; labelWidth: 220; labelElide: Text.ElideRight
            SettingsNumberField {
                width: 100; height: 30; value: Config.notificationsBodyFontSize
                settingsSearchId: "notifications-body-font-size"
                settingsSearchLabel: "Размер основного текста уведомления"
                settingsSearchKeywords: "уведомления текст сообщения body размер кегль шрифт"
                minimum: 8; maximum: 32; step: 1; wheelStep: 1; decimals: 0
                compact: true; fieldWidth: 100; fieldFontSize: 11; inputMethodHints: Qt.ImhDigitsOnly
                targetObject: Config; targetProperty: "notificationsBodyFontSize"
                settingsObject: root.settings; saveOnEdit: true
            }
        }
        SettingsColorField {
            label: "Цвет текста"
            settingsSearchId: "notifications-body-color"
            settingsSearchLabel: "Цвет основного текста уведомления"
            settingsSearchKeywords: "уведомления текст сообщения body цвет шрифт typography"
            value: String(Config.notificationsBodyColor || Config.text)
            targetObject: Config; targetProperty: "notificationsBodyColor"
            settingsObject: root.settings; saveOnEdit: true
            allowAlpha: true; allowTransparent: false
            labelWidth: 220; fieldWidth: 120
        }
        SettingsDescription { width: parent.width; text: "Пустой цвет использует основной цвет активной темы."; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(9); wrapMode: Text.WordWrap }
    }

    SettingsGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 1
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsBackgroundColor"] })
        heading: "Фон уведомлений"
        settingsSearchSubTabIndex: 1
        padding: 8
        contentSpacing: 6

        SettingsColorField {
            width: parent.width
            label: "Цвет и прозрачность"
            settingsSearchId: "notifications-background-color"
            settingsSearchLabel: "Цвет и прозрачность фона уведомлений"
            settingsSearchKeywords: "уведомления карточка фон background прозрачность alpha цвет заливка"
            value: String(Config.notificationsBackgroundColor)
            targetObject: Config
            targetProperty: "notificationsBackgroundColor"
            settingsObject: root.settings
            saveOnEdit: true
            allowAlpha: true
            allowTransparent: true
            labelWidth: 220
            fieldWidth: 120
        }
    }

    SettingsGroup {
                visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 2
settingsSearchSubTabIndex: 2
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsVerticalAnchor"] })
        heading: "Расположение"
        padding: 8
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Уведомления можно привязать к верхнему или нижнему краю выбранного монитора. Горизонтальная координата X всегда отсчитывается слева."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            label: "Вертикальная привязка"
            labelWidth: 220
            labelElide: Text.ElideRight

            SettingsComboBox {
                id: notificationsVerticalAnchorCombo
                width: 140
                height: 30
                model: ["Сверху", "Снизу"]
                currentIndex: Config.notificationsVerticalAnchor === "bottom" ? 1 : 0
                settingsSearchId: "notifications-vertical-anchor"
                settingsSearchLabel: "Вертикальная привязка уведомлений к краю экрана"
                settingsSearchKeywords: "уведомления расположение экран монитор сверху снизу top bottom position anchor"
                onItemChosen: index => root.settings.setNotificationsVerticalAnchor(index === 1 ? "bottom" : "top")
            }
        }
    }

    SettingsAnimationGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 3
        width: parent.width
        settings: root.settings
        heading: "Переходы карточек уведомлений"
        detailsHeading: "Параметры переходов"
        settingsSearchSubTabIndex: 3
        profileSearchId: "notifications-animation-profile"
        profileSearchLabel: "Профиль анимации уведомлений"
        profileSearchKeywords: "анимация уведомления кривая плавность выразительность spatial effects expressive standard none"
        durationSearchId: "notifications-animation-duration"
        durationSearchLabel: "Длительность анимации уведомлений"
        durationSearchKeywords: "анимация уведомления переход миллисекунды скорость длительность duration motion"
        changeKeys: ({ keys: ["animationNotificationsMorphDuration", "animationNotificationsMorphProfile", "animationNotificationsVisibilityStyle"] })
        duration: Config.animationNotificationsMorphDuration
        durationLabel: "Длительность (мс)"
        minimumDuration: 0
        maximumDuration: 2000
        durationStep: 10
        profile: Config.animationNotificationsMorphProfile
        onDurationEdited: value => {
            Config.animationNotificationsMorphDuration = Math.max(0, Math.min(2000, Math.round(Number(value) || 0)))
            root.settings.save()
        }
        onProfileEdited: value => {
            Config.animationNotificationsMorphProfile = value
            root.settings.save()
        }

        SettingsGroup {
            width: parent.width
            showFrame: true
            heading: "Вид появления и исчезновения"
            changeKeys: ({ keys: ["animationNotificationsVisibilityStyle", "animationNotificationsVisibilityProfile"] })
            padding: 8
            contentSpacing: 6

            SettingsRow {
                label: "Направление движения"
                labelWidth: 210
                labelElide: Text.ElideRight
                width: parent.width
                height: 30
                spacing: 8

                

                SettingsComboBox {
                    id: notificationVisibilityStyleBox
                    width: 180
                    height: 30
                    property var values: ["none", "fade", "slideLeft", "slideRight", "slideUp", "slideDown"]
                    model: ["Нет", "Плавное затухание", "Слева", "Справа", "Сверху", "Снизу"]
                    currentIndex: Math.max(0, values.indexOf(Config.animationNotificationsVisibilityStyle))
                    settingsSearchId: "notifications-animation-visibility-style"
                    settingsSearchLabel: "Направление и стиль появления уведомлений"
                    settingsSearchKeywords: "уведомления анимация появление исчезновение направление нет fade slide слева справа сверху снизу"
                    onItemChosen: function(index) {
                        if (index >= 0 && index < values.length) {
                            Config.animationNotificationsVisibilityStyle = values[index]
                            root.settings.save()
                        }
                    }
                    Connections {
                        target: Config
                        function onAnimationNotificationsVisibilityStyleChanged() {
                            notificationVisibilityStyleBox.currentIndex = Math.max(0, notificationVisibilityStyleBox.values.indexOf(Config.animationNotificationsVisibilityStyle))
                        }
                    }
                    background: Rectangle {
                        color: "transparent"
                        border.color: (notificationVisibilityStyleBox.activeFocus || notificationVisibilityStyleBox.pointerHovered) ? Config.accent : Config.baseColor
                        border.width: (Config.inputBordersEnabled || notificationVisibilityStyleBox.activeFocus) ? 1 : 0
                        radius: Config.scaledCornerRadius(Config.settingsUiSize(4))
                    }
                    contentItem: Text {
                        text: notificationVisibilityStyleBox.currentText
                        color: Config.text
                        font.family: Config.settingsFontFamily
                        font.pixelSize: Config.settingsUiSize(11)
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: 8
                    }
                }
            }

            SettingsAnimationCurveControl {
                profile: Config.animationNotificationsVisibilityProfile
                searchId: "notifications-visibility-animation-curve"
                searchLabel: "CSS-кривая появления уведомлений"
                searchKeywords: "уведомления карточки появление исчезновение очередь bezier"
                onProfileEdited: function(value) {
                    Config.animationNotificationsVisibilityProfile = value
                    root.settings.save()
                }
            }

            SettingsDescription {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "Кривая сглаживания управляет ускорением и замедлением появления и исчезновения карточек. Перемещение остальных карточек в очереди настраивается отдельно."
                color: Config.textMuted
                font.family: Config.settingsFontFamily
                font.pixelSize: Config.settingsUiSize(10)
            }
        }
    }

}
