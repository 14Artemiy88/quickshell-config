import QtQuick
import QtQuick.Controls
import "../../.."
import "../primitives"
import "../groups"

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
        width: parent.width
        showFrame: true
        hideWhenDescriptionsHidden: true
        settings: root.settings
        heading: "Сервер уведомлений"
        padding: 8
        contentSpacing: 6

        SettingsDescription {
            width: parent.width
            text: "Quickshell принимает внешние уведомления через org.freedesktop.Notifications. Это имя пользовательской D-Bus-шины может одновременно принадлежать только одному серверу. Quickshell занимает его при запуске и не вытесняет уже работающий сервер. Поэтому Dunst или KDE Plasma могут оказаться владельцем, если запустились раньше. Выключение модуля «Уведомления» скрывает карточки, но не освобождает D-Bus-имя; чтобы передать его другому серверу, необходимо полностью завершить Quickshell."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsDescription {
            width: parent.width
            text: "Чтобы использовать карточки Quickshell вместо уведомлений Plasma: откройте настройки системного лотка KDE → Элементы → Системные службы → Уведомления и установите Disabled. Затем выйдите из сеанса и войдите снова, чтобы Plasma не заняла имя раньше Quickshell. Также отключите автозапуск Dunst, если он установлен."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }

        SettingsDescription {
            width: parent.width
            text: "Проверьте владельца командой busctl --user status org.freedesktop.Notifications: поле Comm должно указывать quickshell. Уведомление Discover «Доступны обновления» — обычное внешнее уведомление, а не отдельный тип System OSD. Когда Quickshell владеет D-Bus-именем и Discover отправляет событие через этот интерфейс, оно отображается обычной карточкой и использует настройки раздела «Уведомления»."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(10)
            wrapMode: Text.WordWrap
        }
    }

    SettingsGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 0
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsDefaultTimeout", "notificationsCriticalTimeout", "notificationsShowTimeoutIndicator", "notificationsTimeoutIndicatorColor", "notificationsTimeoutIndicatorStyle", "notificationsTimeoutIndicatorDirection", "notificationsTimeoutBackgroundMode", "notificationsTimeoutBackgroundDirection"] })
        heading: "Тайм-ауты"
        padding: 8
        contentSpacing: 6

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
                model: ["Полоса", "Рамка", "Фон"]
                currentIndex: ["bar", "border", "background"].indexOf(Config.notificationsTimeoutIndicatorStyle)
                settingsSearchId: "notifications-timeout-indicator-style"
                settingsSearchLabel: "Вид индикатора оставшегося времени"
                settingsSearchKeywords: "уведомления таймер обратный отсчёт полоса рамка фон заливка заполнение периметр border outline background style"
                onItemChosen: index => {
                    Config.notificationsTimeoutIndicatorStyle = ["bar", "border", "background"][index] || "bar"
                    root.settings.save()
                }
            }
        }
        Connections {
            target: Config
            function onNotificationsTimeoutIndicatorStyleChanged() {
                notificationsTimeoutIndicatorStyleCombo.currentIndex = ["bar", "border", "background"].indexOf(Config.notificationsTimeoutIndicatorStyle)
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
        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            visible: Config.notificationsTimeoutIndicatorStyle === "background"
            label: "Вид фона"
            labelWidth: 220
            labelElide: Text.ElideRight
            SettingsComboBox {
                id: notificationsTimeoutBackgroundModeCombo
                width: 150
                height: 30
                model: ["Уменьшение", "Затухание"]
                currentIndex: Config.notificationsTimeoutBackgroundMode === "fade" ? 1 : 0
                settingsSearchId: "notifications-timeout-background-mode"
                settingsSearchLabel: "Режим фонового индикатора уведомлений"
                settingsSearchKeywords: "уведомления фон уменьшение заливка затухание прозрачность background shrink fade"
                onItemChosen: index => {
                    Config.notificationsTimeoutBackgroundMode = index === 1 ? "fade" : "shrink"
                    root.settings.save()
                }
            }
        }
        Connections {
            target: Config
            function onNotificationsTimeoutBackgroundModeChanged() {
                notificationsTimeoutBackgroundModeCombo.currentIndex = Config.notificationsTimeoutBackgroundMode === "fade" ? 1 : 0
            }
        }
        SettingsRow {
            width: parent.width
            height: 30
            spacing: 8
            visible: Config.notificationsTimeoutIndicatorStyle === "background"
                && Config.notificationsTimeoutBackgroundMode === "shrink"
            label: "Направление фона"
            labelWidth: 220
            labelElide: Text.ElideRight
            SettingsComboBox {
                id: notificationsTimeoutBackgroundDirectionCombo
                width: 190
                height: 30
                model: ["Слева направо", "Справа налево", "Сверху вниз", "Снизу вверх"]
                currentIndex: ["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(Config.notificationsTimeoutBackgroundDirection)
                settingsSearchId: "notifications-timeout-background-direction"
                settingsSearchLabel: "Направление фоновой заливки уведомлений"
                settingsSearchKeywords: "уведомления фон направление заливка слева справа сверху снизу"
                onItemChosen: index => {
                    Config.notificationsTimeoutBackgroundDirection = ["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"][index] || "left-to-right"
                    root.settings.save()
                }
            }
        }
        Connections {
            target: Config
            function onNotificationsTimeoutBackgroundDirectionChanged() {
                notificationsTimeoutBackgroundDirectionCombo.currentIndex = ["left-to-right", "right-to-left", "top-to-bottom", "bottom-to-top"].indexOf(Config.notificationsTimeoutBackgroundDirection)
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
            text: "Пустое значение использует основной цвет темы. Для рамки настраивается направление обхода. Для фона доступны уменьшение заливки в четырёх направлениях и плавное затухание."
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
        changeKeys: ({ keys: ["notificationsCloseIcon", "notificationsCloseIconSize", "notificationsCloseIconColor", "notificationsCloseIconX", "notificationsCloseIconY", "notificationsCloseIconEnabled"] })
        heading: "Иконка закрытия уведомления"
        settingsSearchSubTabIndex: 1
        padding: 8
        contentSpacing: 6

        Row {
            width: parent.width
            height: 22
            spacing: 4
            Text { width: 78; height: parent.height; text: "" }
            Text { width: 48; height: parent.height; text: "Glyph"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            Text { width: 46; height: parent.height; text: "Размер"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            Text { width: 104; height: parent.height; text: "Цвет"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            Text { width: 42; height: parent.height; text: "X"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            Text { width: 42; height: parent.height; text: "Y"; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            Text { width: 42; height: parent.height; text: "Вкл."; color: Config.textMuted; font.family: Config.settingsFontFamily; font.pixelSize: Config.settingsUiSize(10); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        }

        SettingsIconStyleEditor {
            width: parent.width
            sectionLabel: "Закрыть"
            iconProperty: "notificationsCloseIcon"
            sizeProperty: "notificationsCloseIconSize"
            colorProperty: "notificationsCloseIconColor"
            offsetXProperty: "notificationsCloseIconX"
            offsetYProperty: "notificationsCloseIconY"
            enabledProperty: "notificationsCloseIconEnabled"
            targetObject: Config
            settingsObject: root.settings
            labelWidth: 78
            iconWidth: 48
            sizeWidth: 46
            colorWidth: 104
            offsetWidth: 42
            enabledWidth: 42
            columnSpacing: 4
            sizeMinimum: 8
            sizeMaximum: 48
            offsetMinimum: -20
            offsetMaximum: 20
            colorFallback: Config.text
            colorAllowAlpha: false
            colorAllowTransparent: false
            iconFallback: "×"
            searchPrefix: "notifications-close-icon"
            searchKeywords: "уведомления закрыть скрыть крестик close dismiss notification card"
        }
        SettingsDescription {
            width: parent.width
            text: "Скрытие крестика убирает кнопку закрытия; отдельное уведомление по-прежнему можно закрыть правым щелчком."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }
    }

    SettingsTextGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 1
        width: parent.width
        settings: root.settings
        heading: "Оформление текста уведомлений"
        settingsSearchSubTabIndex: 1
        changeKeys: ({ keys: [
            "notificationsSummaryFont", "notificationsSummaryFontSize", "notificationsSummaryColor", "notificationsSummaryX", "notificationsSummaryY",
            "notificationsAppNameFont", "notificationsAppNameFontSize", "notificationsAppNameColor", "notificationsAppNameX", "notificationsAppNameY", "notificationsAppNameBold", "notificationsShowAppName",
            "notificationsBodyFont", "notificationsBodyFontSize", "notificationsBodyColor", "notificationsBodyX", "notificationsBodyY"
        ] })

        SettingsDescription {
            width: parent.width
            text: "Заголовок, название приложения и основной текст настраиваются отдельно. Пустой шрифт и цвет сохраняют исходное наследование. X/Y перемещают надписи, не меняя геометрию карточки. Те же стили используются в интегрированном отображении уведомлений OSD."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Заголовок"
            showColumnHeaders: true
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "notificationsSummaryFont"
            fontSizeProperty: "notificationsSummaryFontSize"
            colorProperty: "notificationsSummaryColor"
            offsetXProperty: "notificationsSummaryX"
            offsetYProperty: "notificationsSummaryY"
            colorFallback: Config.text
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 8
            fontSizeMaximum: 32
            offsetMinimum: -100
            offsetMaximum: 100
            searchPrefix: "notifications-summary-text"
            searchKeywords: "уведомления заголовок summary title положение x y шрифт размер цвет"
        }

        SettingsCheckBox {
            id: notificationsShowAppNameCheck
            width: parent.width
            height: 28
            text: "Показывать название приложения"
            settingsSearchId: "notifications-show-app-name"
            settingsSearchLabel: "Показывать или скрывать название приложения в карточке уведомления"
            settingsSearchKeywords: "уведомления приложение название имя источник заголовок app name hide show скрыть показать"
            checked: Config.notificationsShowAppName
            onToggled: { Config.notificationsShowAppName = checked; root.settings.save() }
            Connections {
                target: Config
                function onNotificationsShowAppNameChanged() {
                    notificationsShowAppNameCheck.checked = Config.notificationsShowAppName
                }
            }
        }
        SettingsDescription {
            width: parent.width
            text: "Скрывает подпись с названием приложения в карточках уведомлений и интегрированном OSD. Иконки, заголовок, текст сообщения, группировка и история продолжают работать."
            color: Config.textMuted
            font.family: Config.settingsFontFamily
            font.pixelSize: Config.settingsUiSize(9)
            wrapMode: Text.WordWrap
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Название приложения"
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "notificationsAppNameFont"
            fontSizeProperty: "notificationsAppNameFontSize"
            colorProperty: "notificationsAppNameColor"
            offsetXProperty: "notificationsAppNameX"
            offsetYProperty: "notificationsAppNameY"
            colorFallback: Config.text
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 8
            fontSizeMaximum: 24
            offsetMinimum: -100
            offsetMaximum: 100
            searchPrefix: "notifications-app-name-text"
            searchKeywords: "уведомления название приложения app name положение x y шрифт размер цвет"
        }

        SettingsCheckBox {
            width: parent.width
            height: 28
            text: "Полужирное название приложения"
            settingsSearchId: "notifications-app-name-bold"
            settingsSearchLabel: "Полужирное название приложения в уведомлении"
            settingsSearchKeywords: "уведомления приложение имя app name жирный bold начертание"
            checked: Config.notificationsAppNameBold
            onToggled: { Config.notificationsAppNameBold = checked; root.settings.save() }
        }

        SettingsTextStyleEditor {
            width: parent.width
            sectionLabel: "Основной текст"
            targetObject: Config
            settingsObject: root.settings
            fontFamilyProperty: "notificationsBodyFont"
            fontSizeProperty: "notificationsBodyFontSize"
            colorProperty: "notificationsBodyColor"
            offsetXProperty: "notificationsBodyX"
            offsetYProperty: "notificationsBodyY"
            colorFallback: Config.text
            fontPlaceholderText: "Системный шрифт"
            fontSizeMinimum: 8
            fontSizeMaximum: 32
            offsetMinimum: -100
            offsetMaximum: 100
            searchPrefix: "notifications-body-text"
            searchKeywords: "уведомления основной текст тело сообщения body положение x y шрифт размер цвет"
        }
    }

    SettingsGroup {
        visible: root.pageId === "notifications" && root.host && root.host.currentPageId === "notifications" && root.host.currentPageSubTabIndex === 1
        width: parent.width
        showFrame: true
        settings: root.settings
        changeKeys: ({ keys: ["notificationsLeadingVisualSize"] })
        heading: "Размер иконки / аватара"
        settingsSearchSubTabIndex: 1
        padding: 8
        contentSpacing: 6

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
